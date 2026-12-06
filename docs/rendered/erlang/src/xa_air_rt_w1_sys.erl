% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_rt_w1s_delim_code/1, xa_air_rt_w1s_delim_bytes_rev/2, xa_air_rt_w1s_data/0, xa_air_rt_w1s_hof_routines/0, xa_air_rt_w1s_gc_arena_routines/0, xa_air_rt_w1s_os_io_routines/0, xa_air_rt_w1s_unix_routines/0, xa_air_rt_w1s_lisp_io_routines/0, xa_air_rt_w1s_cli_routines/0, xa_air_rt_w1s_proc_routines/0, xa_air_rt_w1s_entropy_routines/0, xa_air_rt_w1s_routines/0]).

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
    al_cons([data, "rt_d_w1s_pl_delim", "raw", xa_air_rt_w1s_delim_bytes_rev(255, nil)], [
    [data, "rt_d_w1s_arena_depth", "string", "with-arena nesting depth exceeded"],
    [data, "rt_d_w1s_ap_pre", "string", "Arity mismatch: apply of "],
    [
        data,
        "rt_d_w1s_ap_post",
        "string",
        " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n"
    ],
    [data, "rt_d_w1s_io", "string", "File I/O error\n"],
    [data, "rt_d_w1s_sb_mmap", "string", "mmap-file not allowed in sandbox"],
    [data, "rt_d_w1s_mmf_notreg", "string", "mmap-file: not a regular file\n"],
    [data, "rt_d_w1s_rf_toolarge", "string", "read-file: input exceeds 67108864-byte limit"],
    [data, "rt_d_w1s_sb_mem", "string", "Sandbox memory limit exceeded"],
    [data, "rt_d_w1s_sexec_pre", "string", "sys-exec: cannot execute '"],
    [data, "rt_d_w1s_pspawn_pre", "string", "proc-spawn: cannot execute '"],
    [data, "rt_d_w1s_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"],
    [data, "rt_d_w1s_proc_handle", "string", "proc: invalid or closed handle\n"],
    [data, "rt_d_w1s_proc_full", "string", "proc-spawn: process table full\n"],
    [
        data,
        "rt_d_w1s_sexec_post",
        "string",
        "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)"
    ],
    [data, "rt_d_w1s_sexec_post2", "string", "'"],
    [data, "rt_d_w1s_usrbin", "string", "/usr/bin/"],
    [data, "rt_d_w1s_bin", "string", "/bin/"],
    [data, "rt_d_w1s_usrlocbin", "string", "/usr/local/bin/"],
    [data, "rt_d_w1s_quote", "string", "quote"],
    [data, "rt_d_w1s_qq", "string", "quasiquote"],
    [data, "rt_d_w1s_unq", "string", "unquote"],
    [data, "rt_d_w1s_unqs", "string", "unquote-splicing"],
    [data, "rt_d_w1s_dot", "string", "."],
    [data, "rt_d_w1s_veclit", "string", "__xa_vec_lit"],
    [data, "rt_d_w1s_pl_ubar", "string", "Unterminated |symbol|"],
    [data, "rt_d_w1s_pl_ustr", "string", "Unterminated string literal"],
    [data, "rt_d_w1s_pl_unexp", "string", "Unexpected ')'"],
    [data, "rt_d_w1s_pl_dang", "string", "Dangling quote before ')'"],
    [data, "rt_d_w1s_pl_uncl", "string", "Unclosed '(' or '#(' or dangling quote"],
    [data, "rt_d_w1s_pl_vdot", "string", "Dotted pair syntax not allowed inside vector literal"],
    [data, "rt_d_w1s_cli_args", "string", "invalid --args: expected exactly one proper list"],
    [data, "rt_d_w1s_fp_sp8", "string", "        "],
    [data, "rt_d_w1s_fp_nl", "string", "\n"],
    [data, "rt_d_w1s_fp_nl2", "string", "\n\n"],
    [data, "rt_d_w1s_fp_defun_p", "string", "defun "],
    [data, "rt_d_w1s_fp_let_p", "string", "let ("],
    [data, "rt_d_w1s_fp_if_p", "string", "if "],
    [data, "rt_d_w1s_fp_while_p", "string", "while "],
    [data, "rt_d_w1s_fp_empty_p", "string", "()"],
    [data, "rt_d_w1s_defun_k", "string", "defun"],
    [data, "rt_d_w1s_let_k", "string", "let"],
    [data, "rt_d_w1s_if_k", "string", "if"],
    [data, "rt_d_w1s_list_k", "string", "list"],
    [data, "rt_d_w1s_catch_k", "string", "catch-return"],
    [data, "rt_d_w1s_while_k", "string", "while"],
    [data, "rt_d_w1s_progn_k", "string", "progn"],
    [data, "rt_d_w1s_and_k", "string", "and"],
    [data, "rt_d_w1s_or_k", "string", "or"],
    [data, "rt_d_w1s_turn_h1", "string", "===TURN "],
    [data, "rt_d_w1s_turn_h2", "string", "===\n"],
    [data, "rt_d_w1s_turn_e1", "string", "\n===END_TURN "],
    [data, "rt_d_w1s_ok_pfx", "string", "OK "],
    [data, "rt_d_w1s_bad_call", "string", "Unknown exported function"],
    [data, "rt_d_w1s_dmn_pfx", "string", "xa-daemon-prefix"],
    [data, "rt_d_w1s_dmn_comp", "string", "xa-daemon-compile"],
    [data, "rt_d_w1s_vcf_err", "string", "error: "],
    [data, "rt_d_w1s_vcf_unk", "string", "unknown option '"],
    [
        data,
        "rt_d_w1s_vcf_unk2",
        "string",
        "'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n"
    ],
    [data, "rt_d_w1s_vcf_miss", "string", "missing value for '"],
    [data, "rt_d_w1s_vcf_miss2", "string", "'\n"],
    [data, "rt_d_w1s_vcf_inv", "string", "invalid value '"],
    [data, "rt_d_w1s_vcf_inv2", "string", "' for '"],
    [
        data,
        "rt_d_w1s_vcf_invgc",
        "string",
        "': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n"
    ],
    [data, "rt_d_w1s_vcf_invb", "string", "': expected a decimal integer from 0 to 4294967295\n"],
    [
        data,
        "rt_d_w1s_vcf_invs",
        "string",
        "': expected a decimal integer from 0 to 1099511627776 (sizes below 65536 use the 65536-byte minimum)\n"
    ],
    [
        data,
        "rt_d_w1s_vcf_invint",
        "string",
        "': expected an optional sign followed by decimal digits (e.g. -42)\n"
    ],
    [data, "rt_d_w1s_fl_dd", "string", "--"],
    [data, "rt_d_w1s_fl_gcsz", "string", "--gc-size"],
    [data, "rt_d_w1s_fl_gcth", "string", "--gc-thresh"],
    [data, "rt_d_w1s_fl_s", "string", "-s"],
    [data, "rt_d_w1s_fl_bench", "string", "--bench"],
    [data, "rt_d_w1s_fl_intarg", "string", "--int-arg"],
    [data, "rt_d_w1s_fl_call", "string", "--call"],
    [data, "rt_d_w1s_fl_arg", "string", "--arg"],
    [data, "rt_d_w1s_fl_args", "string", "--args"],
    [data, "rt_d_w1s_fl_filearg", "string", "--file-arg"],
    [data, "rt_d_w1s_fl_filearg2", "string", "--file-arg2"],
    [data, "rt_d_w1s_fl_alnfile", "string", "--aln-file-arg"],
    [data, "rt_d_w1s_fl_alnman", "string", "--aln-manifest"],
    [data, "rt_d_w1s_fl_out", "string", "--out"],
    [data, "rt_d_w1s_fl_outelf", "string", "--out-elf"],
    [data, "rt_d_w1s_fl_outhex", "string", "--out-elf-hex"],
    [data, "rt_d_w1s_fl_jitaln", "string", "--jit-aln"],
    [data, "rt_d_w1s_fl_rinit", "string", "--repl-init"],
    [data, "rt_d_w1s_fl_rstep", "string", "--repl-step"],
    [data, "rt_d_w1s_fl_rreply", "string", "--repl-reply"],
    [data, "rt_d_w1s_fl_tsep", "string", "--turn-sep"],
    [data, "rt_d_w1s_fl_sfile", "string", "--script-file"],
    [data, "rt_d_w1s_fl_raw", "string", "--raw"],
    [data, "rt_d_w1s_fl_fmtp", "string", "--format-program"],
    [data, "rt_d_w1s_fl_gcst", "string", "--gc-stats"],
    [data, "rt_d_w1s_fl_prof", "string", "--profile"],
    [data, "rt_d_w1s_fl_profj", "string", "--profile-json"],
    [data, "rt_d_w1s_fl_sbw", "string", "--sandbox-worker"],
    [data, "rt_d_w1s_fl_compd", "string", "--compile-daemon"],
    [data, "rt_d_w1s_fl_notc", "string", "--no-typecheck"],
    [data, "rt_d_w1s_fl_strict", "string", "--strict-types"],
    [data, "rt_d_w1s_env_syncexit", "string", "ALIEN_SYNC_EXIT="],
    [data, "rt_d_w1s_env_noprefault", "string", "ALIEN_NO_PREFAULT="]
]).

%% Returns Wave 1 System closure allocation, funcall/apply (with >1030-arg streaming fast paths),
%% list helpers (c*r, member, assoc), and FBIP in-place reverse/vec-set routines.
xa_air_rt_w1s_hof_routines() ->
    [
        [
            routine,
            "rt_alloc_clo",
            [[fn_ptr, i64], [arity, i64], [nenv, i64], [self_val, val]],
            '->',
            [val],
            [
                'if',
                ['or', ['<', nenv, 0], ['>', nenv, 67108864]],
                [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [totb, i64, ['+', 40, ['*', nenv, 8]]],
                    [p, i64, [call, "rt_alloc", totb]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 32]],
                [store, i64, pp, 8, fn_ptr],
                [store, i64, pp, 16, arity],
                [store, i64, pp, 24, nenv],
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
            '->',
            [val],
            [attrs, noguard],
            ['if', ['<', argc, 1], [tailcall, "rt_w1s_err_arity_val"]],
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
            '->',
            [val],
            [attrs, noguard],
            ['if', ['<', argc, 2], [tailcall, "rt_w1s_err_arity_val"]],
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
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[cw, i64, ['val->i64', clo]]],
                ['if', ['!=', ['and', cw, 7], 4], [progn, ['call-void', "rt_err_notfn"], [ret, 0]]],
                [
                    'let',
                    [[entry, i64, [load, i64, ['i64->ptr', ['-', cw, 4]], 8]]],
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
            [[clo, val], [tail, val], [npfx, i64], [prefix, i64], [tick_p, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[cw, i64, ['val->i64', clo]]],
                [
                    'if',
                    ['and', ['!=', ['tc-load', sandbox], 2], ['==', ['and', cw, 7], 4], ['u<=', npfx, 16]],
                    [
                        'let',
                        [[arity, i64, [load, i64, ['i64->ptr', ['-', cw, 4]], 16]]],
                        [
                            'if',
                            ['and', ['>=', arity, 0], ['<=', arity, 16], ['<=', npfx, arity]],
                            [
                                'let*',
                                [
                                    [buf_i, i64, ['+', ['tc-load', base], 69800]],
                                    [buf, ptr, ['i64->ptr', buf_i]],
                                    [i, i64, 0],
                                    [cur, i64, ['val->i64', tail]]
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
                                    [storex, i64, buf, i, 8, 0, [load, i64, ['i64->ptr', cur], 7]],
                                    ['set!', cur, [load, i64, ['i64->ptr', cur], 15]],
                                    ['set!', i, ['+', i, 1]]
                                ],
                                ['if', ['and', ['==', cur, 7], ['==', i, arity]], [tailcall, "rt_call_clo", clo, arity, buf_i]]
                            ]
                        ]
                    ]
                ]
            ],
            [tailcall, "rt_w1s_apply_slow", clo, tail, npfx, prefix, tick_p]
        ],
        [
            routine,
            "rt_w1s_apply_slow",
            [[clo, val], [tail, val], [npfx, i64], [prefix, i64], [tick_p, i64]],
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
                ['if', ['u>', cnt, 1030], ['set!', kind, [call, "rt_w1s_large_apply_kind", clo]]],
                [
                    'if',
                    ['and', ['not', do_tick], ['u<=', cnt, 1030]],
                    [
                        'let',
                        [[c, i64, ['val->i64', cur]]],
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
                    ['if', ['==', cnt, 1031], ['set!', kind, [call, "rt_w1s_large_apply_kind", clo]]],
                    ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                ],
                [
                    'if',
                    ['!=', ['val->i64', cur], 7],
                    [progn, ['call-void', "rt_err_expects", [data, "rt_d_ef_aplist"], ['val->i64', cur]], [ret, [nil]]]
                ],
                ['if', ['u>', cnt, 33554432], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                [
                    'let',
                    [[cw, i64, ['val->i64', clo]]],
                    [
                        'if',
                        ['and', ['==', ['and', cw, 7], 4], ['<=', cnt, 16]],
                        [
                            'let',
                            [[arity, i64, [load, i64, ['i64->ptr', ['-', cw, 4]], 16]]],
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
                        [totb, i64, ['+', 16, ['*', cnt, 8]]],
                        [p, i64, [call, "rt_alloc", totb]],
                        [pp, ptr, ['i64->ptr', p]],
                        [vec, val, ['i64->val', ['or', p, 5]]],
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [i, i64, 0]
                    ],
                    [store, i64, pp, 0, ['or', [shl, totb, 8], 104]],
                    [store, i64, pp, 8, cnt],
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
                                [storex, i64, dst, i, 8, 0, [load, i64, ['i64->ptr', c], 7]],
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
                    ['if', ['==', kind, 1], [tailcall, "rt_variadic_add", vec, cnt, 0]],
                    ['if', ['==', kind, 2], [tailcall, "rt_variadic_mul", vec, cnt, 0]],
                    ['if', ['==', kind, 3], [tailcall, "rt_variadic_list", vec, cnt, 0]],
                    ['if', ['==', kind, 4], [ret, vec]],
                    ['if', ['==', kind, 5], [tailcall, "rt_variadic_append", vec, cnt, 0]],
                    ['if', ['==', kind, 6], [tailcall, "rt_variadic_string_append", vec, cnt, 0]],
                    [tailcall, "rt_call_clo_vec", clo, vec]
                ]
            ]
        ],
        [
            routine,
            "rt_apply_tp",
            [[argc, i64], [argv, ptr]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_b_apply", argc, argv]
        ],
        [
            routine,
            "rt_b_caar",
            [[p, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['if', ['!=', ['and', w, 7], 1], [tailcall, "rt_b_car", p]],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 8]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['if', ['!=', ['and', w2, 7], 1], [tailcall, "rt_b_car", inner]],
                    [ret, [load, val, ['i64->ptr', ['-', w2, 1]], 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_cadr",
            [[p, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['if', ['!=', ['and', w, 7], 1], [tailcall, "rt_b_cdr", p]],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 16]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['if', ['!=', ['and', w2, 7], 1], [tailcall, "rt_b_car", inner]],
                    [ret, [load, val, ['i64->ptr', ['-', w2, 1]], 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_cdar",
            [[p, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['if', ['!=', ['and', w, 7], 1], [tailcall, "rt_b_car", p]],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 8]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['if', ['!=', ['and', w2, 7], 1], [tailcall, "rt_b_cdr", inner]],
                    [ret, [load, val, ['i64->ptr', ['-', w2, 1]], 16]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_cddr",
            [[p, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', p]]],
                ['if', ['==', w, 7], [ret, [nil]]],
                ['if', ['!=', ['and', w, 7], 1], [tailcall, "rt_b_cdr", p]],
                [
                    'let*',
                    [[inner, val, [load, val, ['i64->ptr', ['-', w, 1]], 16]], [w2, i64, ['val->i64', inner]]],
                    ['if', ['==', w2, 7], [ret, [nil]]],
                    ['if', ['!=', ['and', w2, 7], 1], [tailcall, "rt_b_cdr", inner]],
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
                        ['if', ['!=', [call, "rt_w1d_key_eq", x, hd], 0], [ret, cur]]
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
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[xw, i64, ['val->i64', x]], [tg, i64, ['and', xw, 7]]],
                [
                    'if',
                    [
                        'or',
                        ['==', ['tc-load', sandbox], 2],
                        ['and', ['!=', tg, 3], ['and', ['!=', tg, 0], ['!=', tg, 7]]]
                    ],
                    [tailcall, "rt_w1s_member_slow", x, lst]
                ],
                [
                    'let',
                    [[cur, i64, ['val->i64', lst]]],
                    [
                        while,
                        ['==', ['and', ['-', cur, 1], 7], 0],
                        ['if', ['==', ['val->i64', [load, val, ['i64->ptr', cur], 7]], xw], [ret, ['i64->val', cur]]],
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
                                ['if', ['!=', [call, "rt_w1d_key_eq", key, ek], 0], [ret, entry]]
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
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[kw, i64, ['val->i64', key]], [tg, i64, ['and', kw, 7]]],
                [
                    'if',
                    [
                        'or',
                        ['==', ['tc-load', sandbox], 2],
                        ['and', ['!=', tg, 3], ['and', ['!=', tg, 0], ['!=', tg, 7]]]
                    ],
                    [tailcall, "rt_w1s_assoc_slow", key, alist]
                ],
                [
                    'let',
                    [[cur, i64, ['val->i64', alist]]],
                    [
                        while,
                        ['==', ['and', ['-', cur, 1], 7], 0],
                        [
                            'let',
                            [[ew, i64, ['val->i64', [load, val, ['i64->ptr', cur], 7]]]],
                            [
                                'if',
                                ['==', ['and', ['-', ew, 1], 7], 0],
                                ['if', ['==', ['val->i64', [load, val, ['i64->ptr', ew], 7]], kw], [ret, ['i64->val', ew]]]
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
                ['if', ['==', sb, 2], ['call-void', "rt_sandbox_tick"]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['if', ['==', sb, 2], ['call-void', "rt_sandbox_tick"]],
                    [
                        'let',
                        [
                            [hd, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]],
                            [tl, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                        ],
                        ['set!', acc, [call, "rt_b_cons", hd, acc]],
                        ['set!', cur, tl]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_w1s_rev_copy",
            [[lst, val], [acc_in, val]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_w1s_rev_copy_slow", lst, acc_in]],
            [
                'let',
                [
                    [cur, i64, ['val->i64', lst]],
                    [acc, i64, ['val->i64', acc_in]],
                    [wp, i64, ['hp-get']],
                    [lim, i64, ['hl-get']]
                ],
                ['if', ['u<', lim, 24], [tailcall, "rt_w1s_rev_copy_slow", lst, acc_in]],
                [
                    'let',
                    [[slim, i64, ['-', lim, 24]]],
                    [
                        while,
                        ['==', ['and', cur, 7], 1],
                        [
                            'if',
                            ['u>', wp, slim],
                            [progn, ['hp-set', wp], [tailcall, "rt_w1s_rev_copy_slow", ['i64->val', cur], ['i64->val', acc]]]
                        ],
                        [
                            'let*',
                            [
                                [hd, i64, [load, i64, ['i64->ptr', cur], 7]],
                                [tl, i64, [load, i64, ['i64->ptr', cur], 15]],
                                [wpp, ptr, ['i64->ptr', wp]]
                            ],
                            [store, i64, wpp, 0, 6152],
                            [store, i64, wpp, 8, hd],
                            [store, i64, wpp, 16, acc],
                            ['set!', acc, ['or', wp, 1]],
                            ['set!', wp, ['+', wp, 24]],
                            ['set!', cur, tl]
                        ]
                    ],
                    ['hp-set', wp],
                    [ret, ['i64->val', acc]]
                ]
            ]
        ],
        [
            routine,
            "rt_fbip_reverse",
            [[lst, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[c0, i64, ['val->i64', lst]]],
                ['if', ['!=', ['and', ['-', c0, 1], 7], 0], [ret, [nil]]],
                ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_reverse", lst]],
                [
                    'let',
                    [[c1, i64, ['val->i64', [load, val, ['i64->ptr', c0], 15]]]],
                    ['if', ['==', c1, 7], [ret, lst]],
                    [
                        'let*',
                        [
                            [ns, i64, ['tc-load', 'nursery-start']],
                            [ne, i64, ['tc-load', 'nursery-end']],
                            [ab, i64, ['tc-load', 'arena-base']],
                            [lo, i64, ['if', ['u<=', ab, ns], ns, ab]],
                            [lo1, i64, ['+', lo, 1]],
                            [span, i64, ['if', ['u>=', lo, ne], 0, ['-', ne, lo]]]
                        ],
                        ['if', ['u>=', ['-', c0, lo1], span], [tailcall, "rt_w1s_rev_copy", lst, [nil]]],
                        [store, ptr, ['i64->ptr', c0], 15, ['i64->ptr', 7]],
                        [
                            'let',
                            [[d1, i64, ['-', c1, lo1]]],
                            ['if', ['!=', ['and', d1, 7], 0], [ret, lst]],
                            ['if', ['u>=', d1, span], [tailcall, "rt_w1s_rev_copy", ['i64->val', c1], lst]],
                            [
                                'let',
                                [[c2, ptr, [load, ptr, ['i64->ptr', c1], 15]]],
                                [store, ptr, ['i64->ptr', c1], 15, ['i64->ptr', c0]],
                                ['if', ['==', ['ptr->i64', c2], 7], [ret, ['i64->val', c1]]],
                                [
                                    'let',
                                    [[cur, ptr, c2], [acc, ptr, ['i64->ptr', c1]]],
                                    [
                                        while,
                                        ['==', 1, 1],
                                        [
                                            'let',
                                            [[da, i64, ['-', ['ptr->i64', cur], lo1]]],
                                            ['if', ['!=', ['and', da, 7], 0], [ret, ['i64->val', ['ptr->i64', acc]]]],
                                            [
                                                'if',
                                                ['u>=', da, span],
                                                [tailcall, "rt_w1s_rev_copy", ['i64->val', ['ptr->i64', cur]], ['i64->val', ['ptr->i64', acc]]]
                                            ],
                                            [
                                                'let',
                                                [[ca, ptr, [load, ptr, cur, 15]]],
                                                [store, ptr, cur, 15, acc],
                                                [
                                                    'let',
                                                    [[db, i64, ['-', ['ptr->i64', ca], lo1]]],
                                                    ['if', ['!=', ['and', db, 7], 0], [ret, ['i64->val', ['ptr->i64', cur]]]],
                                                    [
                                                        'if',
                                                        ['u>=', db, span],
                                                        [tailcall, "rt_w1s_rev_copy", ['i64->val', ['ptr->i64', ca]], ['i64->val', ['ptr->i64', cur]]]
                                                    ],
                                                    [
                                                        'let',
                                                        [[cb, ptr, [load, ptr, ca, 15]]],
                                                        [store, ptr, ca, 15, cur],
                                                        ['set!', acc, ca],
                                                        ['set!', cur, cb]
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
            '->',
            [val],
            [attrs, noguard],
            ['if', ['==', ['tc-load', sandbox], 2], [tailcall, "rt_b_vec_set", v, idx, val_v]],
            [
                'let',
                [[wv, i64, ['val->i64', v]], [wi, i64, ['val->i64', idx]]],
                ['if', ['!=', ['and', wv, 7], 5], [tailcall, "rt_b_vec_set", v, idx, val_v]],
                [
                    'let',
                    [[obj, i64, ['-', wv, 5]]],
                    [
                        'if',
                        ['!=', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 104],
                        [tailcall, "rt_b_vec_set", v, idx, val_v]
                    ],
                    [
                        'let*',
                        [
                            [ns, i64, ['tc-load', 'nursery-start']],
                            [ne, i64, ['tc-load', 'nursery-end']],
                            [ab, i64, ['tc-load', 'arena-base']],
                            [lo, i64, ['if', ['u>', ab, ns], ab, ns]]
                        ],
                        [
                            'if',
                            ['or', ['u>=', lo, ne], ['u>=', ['-', obj, lo], ['-', ne, lo]]],
                            [tailcall, "rt_b_vec_set", v, idx, val_v]
                        ],
                        ['if', ['!=', ['and', wi, 7], 0], [tailcall, "rt_prim_oob_val"]],
                        [
                            'let*',
                            [[n, i64, [load, i64, ['i64->ptr', obj], 8]], [i, i64, [sar, wi, 3]]],
                            ['if', ['<', i, 0], ['set!', i, ['+', i, n]]],
                            ['if', ['or', ['<', i, 0], ['>=', i, n]], [tailcall, "rt_prim_oob_val"]],
                            [storex, val, ['i64->ptr', obj], i, 8, 16, val_v],
                            [ret, v]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Returns Wave 1 System 2-generation copying GC, remembered-set write barrier, scoped arena
%% enter/evacuate/exit, weak-future/shared-bin sweeping, const freezing, and startup/CLI routines.
xa_air_rt_w1s_gc_arena_routines() ->
    [
        [
            routine,
            "rt_err_arena_depth",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_w1s_arena_depth"]]
        ],
        [
            routine,
            "rt_w1s_fatal_sb_mem",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [store, i64, ['i64->ptr', ['+', ['tc-load', base], 424]], 0, 1],
            [tailcall, "rt_fatal_str", [data, "rt_d_w1s_sb_mem"]]
        ],
        [
            routine,
            "rt_w1s_rem_try_grow",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [cnt, i64, ['tc-load', 'remset-count']],
                    [cap, i64, ['tc-load', 'remset-cap']],
                    [buf, i64, ['tc-load', 'remset-buf']],
                    [ncap, i64, ['if', ['<=', cap, 0], 512, [shl, cap, 1]]],
                    [nbytes, i64, [shl, ncap, 3]],
                    [m, i64, [sys, mmap, 0, nbytes, 3, 34, -1, 0]]
                ],
                ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                [
                    'if',
                    ['and', ['!=', buf, 0], ['>', cnt, 0]],
                    [memcpy, ['i64->ptr', m], ['i64->ptr', buf], [shl, cnt, 3]]
                ],
                ['if', ['and', ['!=', buf, 0], ['>', cap, 0]], ['sys-void', munmap, buf, [shl, cap, 3]]],
                ['tc-store', 'remset-buf', m],
                ['tc-store', 'remset-cap', ncap],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_w1s_rem_grow_and_push",
            [[slot_addr, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['==', [call, "rt_w1s_rem_try_grow"], 0], [progn, ['call-void', "rt_gc_oom"], [ret]]],
            [
                'let',
                [[cnt, i64, ['tc-load', 'remset-count']]],
                [storex, i64, ['i64->ptr', ['tc-load', 'remset-buf']], cnt, 8, 0, slot_addr],
                ['tc-store', 'remset-count', ['+', cnt, 1]]
            ]
        ],
        [
            routine,
            "rt_rem_slot",
            [[slot_addr, i64], [vw, i64]],
            '->',
            nil,
            [attrs, noguard],
            [store, i64, ['i64->ptr', slot_addr], 0, vw],
            [
                'let',
                [[tg, i64, ['and', vw, 7]]],
                ['if', ['u>=', ['-', tg, 1], 6], [ret]],
                [
                    'let*',
                    [
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [nsz, i64, ['-', ne, ns]],
                        [adepth, i64, ['tc-load', 'arena-depth']]
                    ],
                    ['if', ['and', ['==', adepth, 0], ['u<', ['-', slot_addr, ns], nsz]], [ret]],
                    [
                        'let',
                        [[obj, i64, ['-', vw, tg]]],
                        ['if', ['u>=', ['-', obj, ns], nsz], [ret]],
                        [
                            'if',
                            ['>', adepth, 0],
                            [
                                'let*',
                                [
                                    [tc, i64, ['tc-load', base]],
                                    [a0_hp, i64, [load, i64, ['i64->ptr', ['+', tc, 63424]], 0]],
                                    [cur_hp, i64, ['hp-get']]
                                ],
                                [
                                    'if',
                                    ['and', ['u>=', obj, a0_hp], ['u<', obj, cur_hp]],
                                    [
                                        'let',
                                        [[abase, i64, ['tc-load', 'arena-base']]],
                                        [
                                            'if',
                                            ['or', ['u<', slot_addr, abase], ['u>=', slot_addr, cur_hp]],
                                            [
                                                'let*',
                                                [
                                                    [top_ent, i64, ['+', ['+', tc, 63424], [shl, ['-', adepth, 1], 5]]],
                                                    [fl, i64, [load, i64, ['i64->ptr', top_ent], 16]]
                                                ],
                                                [store, i64, ['i64->ptr', top_ent], 16, ['or', fl, 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ['u<', ['-', slot_addr, ns], nsz], [ret]],
                        [
                            'let',
                            [
                                [cnt, i64, ['tc-load', 'remset-count']],
                                [cap, i64, ['tc-load', 'remset-cap']],
                                [buf, i64, ['tc-load', 'remset-buf']]
                            ],
                            ['if', ['or', ['==', buf, 0], ['>=', cnt, cap]], [tailcall, "rt_w1s_rem_grow_and_push", slot_addr]],
                            [storex, i64, ['i64->ptr', buf], cnt, 8, 0, slot_addr],
                            ['tc-store', 'remset-count', ['+', cnt, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_arena_enter",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[depth, i64, ['tc-load', 'arena-depth']]],
                ['if', ['u>=', depth, 64], [progn, ['call-void', "rt_err_arena_depth"], [ret]]],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [ent, i64, ['+', ['+', tc, 63424], [shl, depth, 5]]],
                        [cur_hp, i64, ['hp-get']],
                        [caller_fp, i64, [load, i64, ['i64->ptr', ['fp-get']], 0]]
                    ],
                    [store, i64, ['i64->ptr', ent], 0, cur_hp],
                    [
                        store,
                        i64,
                        ['i64->ptr', ent],
                        8,
                        [
                            'or',
                            ['and', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 4294967295],
                            [shl, ['tc-load', 'remset-count'], 32]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ent], 16, [shl, ['tc-load', 'catch-top'], 1]],
                    [store, i64, ['i64->ptr', ent], 24, caller_fp],
                    ['tc-store', 'arena-base', cur_hp],
                    ['tc-store', 'arena-depth', ['+', depth, 1]],
                    [ret]
                ]
            ]
        ],
        [
            routine,
            "rt_arena_unwind_to",
            [[fp, i64], [cb, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [depth, i64, ['tc-load', 'arena-depth']],
                    [arr, i64, ['+', ['tc-load', base], 63424]],
                    [new_abase, i64, 0]
                ],
                [
                    while,
                    ['>', depth, 0],
                    [
                        'let*',
                        [[ent, i64, ['+', arr, [shl, ['-', depth, 1], 5]]], [efp, i64, [load, i64, ['i64->ptr', ent], 24]]],
                        [
                            'if',
                            ['u<', efp, fp],
                            ['set!', depth, ['-', depth, 1]],
                            [
                                'if',
                                ['and', ['==', efp, fp], ['!=', cb, 0], ['u>=', [shr, [load, i64, ['i64->ptr', ent], 16], 1], cb]],
                                ['set!', depth, ['-', depth, 1]],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ent], 16, ['or', [load, i64, ['i64->ptr', ent], 16], 1]],
                                    ['set!', new_abase, [load, i64, ['i64->ptr', ent], 0]],
                                    [break]
                                ]
                            ]
                        ]
                    ]
                ],
                ['tc-store', 'arena-depth', depth],
                ['tc-store', 'arena-base', new_abase]
            ]
        ],
        [
            routine,
            "rt_arena_unwind_to_depth",
            [[target_depth, i64], [mark_dirty, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[depth, i64, ['tc-load', 'arena-depth']]],
                ['if', ['u<=', depth, target_depth], [ret]],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [arr, i64, ['+', tc, 63424]],
                        [dirty, i64, mark_dirty],
                        [k, i64, target_depth]
                    ],
                    [
                        while,
                        ['<', k, depth],
                        [
                            'let',
                            [[fl, i64, [load, i64, ['i64->ptr', ['+', arr, [shl, k, 5]]], 16]]],
                            ['if', ['!=', ['and', fl, 3], 0], ['set!', dirty, 1]]
                        ],
                        ['set!', k, ['+', k, 1]]
                    ],
                    ['tc-store', 'arena-depth', target_depth],
                    ['if', ['==', target_depth, 0], [progn, ['tc-store', 'arena-base', 0], [ret]]],
                    [
                        'let',
                        [[ent, i64, ['+', arr, [shl, ['-', target_depth, 1], 5]]]],
                        ['tc-store', 'arena-base', [load, i64, ['i64->ptr', ent], 0]],
                        [
                            'if',
                            ['!=', dirty, 0],
                            [store, i64, ['i64->ptr', ent], 16, ['or', [load, i64, ['i64->ptr', ent], 16], 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_sync_arenas",
            [[tc, i64], [base_hp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[depth, i64, ['tc-load', 'arena-depth']]],
                ['if', ['==', depth, 0], [ret]],
                ['tc-store', 'arena-base', base_hp],
                [
                    'let',
                    [[ent, i64, ['+', tc, 63424]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, depth],
                        [store, i64, ['i64->ptr', ent], 0, base_hp],
                        ['set!', ent, ['+', ent, 32]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_rlim_inf",
            [[res, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rl, ptr, [alloca, 16]]],
                ['if', ['!=', [sys, prlimit64, 0, res, 0, ['ptr->i64', rl]], 0], [ret, 0]],
                [ret, ['if', ['==', [load, i64, rl, 0], -1], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w1s_thp_hint",
            [[base, i64], [sz, i64], [skip, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    'linux-kernel',
                    [
                        'let',
                        [[tcb, i64, ['tc-load', base]]],
                        [
                            'if',
                            [
                                'and',
                                ['u>', sz, skip],
                                ['!=', ['tc-load', sandbox], 2],
                                ['==', [load, i64, ['i64->ptr', ['+', tcb, 122888]], 0], 0],
                                ['==', [load, i64, ['i64->ptr', ['+', tcb, 123000]], 0], 0],
                                ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0]
                            ],
                            ['sys-void', madvise, ['+', base, skip], ['-', sz, skip], 14]
                        ]
                    ]
                ],
                [portable, [ret]]
            ]
        ],
        [
            routine,
            "rt_w1s_thp_hint_heap",
            [[base, i64], [sz, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                tailcall,
                "rt_w1s_thp_hint",
                base,
                sz,
                ['if', ['and', ['u>=', sz, 16777216], ['!=', ['tc-load', 'non-main'], 0]], 0, 2097152]
            ]
        ],
        [
            routine,
            "rt_w1s_map_nursery",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'if',
                [
                    'and',
                    ['>', sz, 0],
                    ['u<=', sz, 1073741824],
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_opt_sbworker"]], 0], 0]
                ],
                [
                    'if',
                    ['and', ['!=', [call, "rt_w1s_rlim_inf", 9], 0], ['!=', [call, "rt_w1s_rlim_inf", 2], 0]],
                    [
                        'let*',
                        [[rsz, i64, [shl, sz, 2]], [m, i64, [sys, mmap, 0, rsz, 3, 16418, -1, 0]]],
                        [
                            'if',
                            ['>', m, 0],
                            [
                                progn,
                                ['call-void', "rt_w1s_thp_hint", m, rsz, 2097152],
                                [store, i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0, m],
                                [store, i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_end"]], 0, ['+', m, rsz]],
                                [ret, m]
                            ]
                        ]
                    ]
                ]
            ],
            [ret, [sys, mmap, 0, sz, 3, 34, -1, 0]]
        ],
        [
            routine,
            "rt_w1s_init_heap",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[sbuf, ptr, [alloca, 8]]],
                [store, i64, sbuf, 0, -7046029254386353131],
                [
                    'let',
                    [[got, i64, [sys, getrandom, ['ptr->i64', sbuf], 8, 0]]],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['sym-addr', "rt_hash_seed"]],
                        0,
                        ['if', ['==', got, 8], [load, i64, sbuf, 0], -7046029254386353131]
                    ]
                ]
            ],
            [
                'let',
                [[tab, i64, [sys, mmap, 0, 131072, 3, 34, -1, 0]]],
                ['if', ['<=', tab, 0], [ret, tab]],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, tab],
                [
                    'let',
                    [[nb, i64, [call, "rt_w1s_map_nursery", sz]]],
                    ['if', ['>', nb, 0], ['call-void', "rt_w1s_prefault_init", nb, sz]],
                    [ret, nb]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_grow",
            [[need, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['==', ['tc-load', 'arena-depth'], 0], ['==', ['tc-load', sandbox], 2]], [ret, 0]],
            [
                'let*',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [step, i64, ['tc-load', 'nursery-size']],
                    [rb, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0]],
                    [re, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_end"]], 0]]
                ],
                [
                    'if',
                    [
                        'or',
                        ['==', rb, 0],
                        ['!=', ns, rb],
                        ['!=', ['hl-get'], ne],
                        ['<=', step, 0],
                        ['u<=', need, ne],
                        ['u>', need, re]
                    ],
                    [ret, 0]
                ],
                [
                    'let',
                    [[nne, i64, ['+', ne, step]]],
                    [while, ['u<', nne, need], ['set!', nne, ['+', nne, step]]],
                    ['if', ['u>', nne, re], ['set!', nne, re]],
                    ['tc-store', 'nursery-end', nne],
                    ['hl-set', nne],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_nursery_soft_end",
            [[ns, i64], [ne, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[rb, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0]]],
                ['if', ['or', ['==', rb, 0], ['!=', ns, rb], ['==', ['tc-load', sandbox], 2]], [ret, ne]],
                ['let', [[se, i64, ['+', ns, ['tc-load', 'nursery-size']]]], [ret, ['if', ['u<', se, ne], se, ne]]]
            ]
        ],
        [
            routine,
            "rt_w1s_nursery_shrink",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', ['tc-load', 'arena-depth'], 0], [ret]],
            [
                'let*',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [se, i64, [call, "rt_w1s_nursery_soft_end", ns, ne]]
                ],
                [
                    'if',
                    ['and', ['u<', se, ne], ['u<=', ['hp-get'], se], ['==', ['hl-get'], ne]],
                    [progn, ['tc-store', 'nursery-end', se], ['hl-set', se]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_nursery_unmap",
            [[ns, i64], [ne, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [rbp_a, ptr, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]]],
                    [rep_a, ptr, ['i64->ptr', ['sym-addr', "rt_nur_rsv_end"]]],
                    [rb, i64, ['load-acq', i64, rbp_a, 0]],
                    [re, i64, ['load-acq', i64, rep_a, 0]]
                ],
                [
                    'if',
                    ['and', ['!=', rb, 0], ['==', ns, rb], ['u>', re, rb]],
                    [
                        progn,
                        ['store-rel', i64, rbp_a, 0, 0],
                        ['store-rel', i64, rep_a, 0, 0],
                        ['sys-void', munmap, rb, ['-', re, rb]]
                    ],
                    ['sys-void', munmap, ns, ['-', ne, ns]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_do_reset",
            [[tc, i64], [saved_hp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['!=', [load, i64, ['i64->ptr', ['+', tc, 69720]], 0], 0],
                ['call-void', "rt_w1s_fut_weak_sweep", tc, saved_hp, ['hp-get'], 0, 0, 0]
            ],
            [
                'let',
                [[mode, i64, [load, i64, ['i64->ptr', ['+', tc, 320]], 0]]],
                [
                    'if',
                    ['!=', mode, 2],
                    [progn, ['hp-set', saved_hp], ['call-void', "rt_w1s_nursery_shrink"], [ret]]
                ],
                [
                    'let',
                    [[cur_hp, i64, ['hp-get']], [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                    [
                        'if',
                        ['u>', cur_hp, sbhp],
                        [
                            'let',
                            [[recl, i64, ['-', cur_hp, sbhp]], [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]],
                            [
                                'if',
                                ['u>', recl, mlft],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 336]], 0, 0],
                                    ['call-void', "rt_w1s_fatal_sb_mem"],
                                    [ret]
                                ]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 336]], 0, ['-', mlft, recl]]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 408]], 0, saved_hp],
                    ['hp-set', saved_hp],
                    [
                        'let*',
                        [
                            [sb_hl, i64, [load, i64, ['i64->ptr', ['+', tc, 368]], 0]],
                            [mlft2, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]],
                            [avail, i64, ['if', ['u>=', sb_hl, saved_hp], ['-', sb_hl, saved_hp], 0]]
                        ],
                        ['if', ['u<', mlft2, avail], ['hl-set', ['+', saved_hp, mlft2]], ['hl-set', sb_hl]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_old_try_init",
            [[isz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[m, i64, [sys, mmap, 0, isz, 3, 34, -1, 0]]],
                ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0]],
                ['call-void', "rt_w1s_thp_hint", m, isz, 2097152],
                ['tc-store', 'old-start', m],
                ['tc-store', 'old-bump', m],
                ['tc-store', 'old-end', ['+', m, isz]],
                ['if', ['==', ['tc-load', 'semi-size'], 0], ['tc-store', 'semi-size', isz]],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_old_alloc",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', nbytes, 536870912], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                'let*',
                [
                    [sz, i64, ['if', ['<=', nbytes, 0], 8, ['and', ['+', nbytes, 7], -8]]],
                    [os, i64, ['tc-load', 'old-start']]
                ],
                [
                    'if',
                    ['==', os, 0],
                    [
                        'let*',
                        [[alt_s, i64, ['tc-load', 'old-alt-start']], [alt_e, i64, ['tc-load', 'old-alt-end']]],
                        [
                            'if',
                            ['!=', ['and', alt_s, 1], 0],
                            ['call-void', "rt_w1s_ring_leave", 0, 0],
                            [
                                'if',
                                ['and', ['!=', alt_s, 0], ['u>', alt_e, alt_s]],
                                [
                                    progn,
                                    ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]],
                                    ['tc-store', 'old-alt-start', 0],
                                    ['tc-store', 'old-alt-end', 0]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [nsz, i64, ['tc-load', 'nursery-size']],
                                [base_sz, i64, ['if', ['u>', nsz, 1048576], nsz, 1048576]],
                                [need_sz, i64, ['and', ['+', sz, 4095], -4096]],
                                [isz, i64, ['if', ['u<', base_sz, need_sz], need_sz, base_sz]]
                            ],
                            ['if', ['==', [call, "rt_w1s_old_try_init", isz], 0], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[ob, i64, ['tc-load', 'old-bump']], [oe, i64, ['tc-load', 'old-end']]],
                    [
                        'if',
                        ['u>', ['+', ob, sz], oe],
                        [
                            'let',
                            [[tc, i64, ['tc-load', base]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                                [
                                    'let',
                                    [[cur_hp, i64, ['hp-get']], [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                    [
                                        'if',
                                        ['u>', cur_hp, sbhp],
                                        [
                                            'let',
                                            [[used, i64, ['-', cur_hp, sbhp]], [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]],
                                            [
                                                'if',
                                                ['u>', used, mlft],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', ['+', tc, 336]], 0, 0],
                                                    ['call-void', "rt_w1s_fatal_sb_mem"],
                                                    [ret, 0]
                                                ]
                                            ],
                                            [store, i64, ['i64->ptr', ['+', tc, 336]], 0, ['-', mlft, used]],
                                            [store, i64, ['i64->ptr', ['+', tc, 408]], 0, cur_hp]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[orig_hl, i64, [load, i64, ['i64->ptr', ['+', tc, 368]], 0]]],
                                        ['if', ['!=', orig_hl, 0], ['hl-set', orig_hl]]
                                    ]
                                ]
                            ],
                            ['tc-store', 'is-major', sz],
                            ['call-void', "rt_gc_entry"],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', ['+', tc, 320]], 0], 2],
                                [
                                    'let*',
                                    [
                                        [nhp, i64, ['hp-get']],
                                        [nhl, i64, ['hl-get']],
                                        [mlft2, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]],
                                        [avail2, i64, ['if', ['u>=', nhl, nhp], ['-', nhl, nhp], 0]]
                                    ],
                                    [store, i64, ['i64->ptr', ['+', tc, 368]], 0, nhl],
                                    [store, i64, ['i64->ptr', ['+', tc, 408]], 0, nhp],
                                    [store, i64, ['i64->ptr', ['+', tc, 416]], 0, nhp],
                                    ['if', ['u<', mlft2, avail2], ['hl-set', ['+', nhp, mlft2]]]
                                ]
                            ],
                            ['set!', ob, ['tc-load', 'old-bump']],
                            ['set!', oe, ['tc-load', 'old-end']],
                            ['if', ['u>', ['+', ob, sz], oe], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]]
                        ]
                    ],
                    ['tc-store', 'old-bump', ['+', ob, sz]],
                    ['tc-store', 'gc-bytes-alloc', ['+', ['tc-load', 'gc-bytes-alloc'], sz]],
                    [
                        'if',
                        ['!=', ['and', ['tc-load', 'old-alt-start'], 1], 0],
                        [memset, ['i64->ptr', ob], [trunc, i8, 0], sz]
                    ],
                    [ret, ob]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_evac_copy",
            [[v, i64], [a_s, i64], [a_e, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', v, 7]]],
                ['if', ['u>=', ['-', tg, 1], 6], [ret, v]],
                [
                    'let',
                    [[obj, i64, ['-', v, tg]]],
                    ['if', ['u>=', ['-', obj, a_s], ['-', a_e, a_s]], [ret, v]],
                    [
                        'let*',
                        [[op, ptr, ['i64->ptr', obj]], [hdr, i64, [load, i64, op, 0]]],
                        ['if', ['!=', ['and', hdr, 1], 0], [ret, ['or', ['-', hdr, 1], tg]]],
                        [
                            'let*',
                            [[totb, i64, [shr, hdr, 8]], [dst, i64, ['tc-load', 'old-bump']], [dp, ptr, ['i64->ptr', dst]]],
                            ['tc-store', 'old-bump', ['+', dst, totb]],
                            [store, i64, dp, 0, hdr],
                            [
                                'if',
                                ['==', totb, 24],
                                [progn, [store, i64, dp, 8, [load, i64, op, 8]], [store, i64, dp, 16, [load, i64, op, 16]]],
                                [
                                    'if',
                                    ['==', totb, 16],
                                    [store, i64, dp, 8, [load, i64, op, 8]],
                                    [
                                        'if',
                                        ['==', totb, 32],
                                        [
                                            progn,
                                            [store, i64, dp, 8, [load, i64, op, 8]],
                                            [store, i64, dp, 16, [load, i64, op, 16]],
                                            [store, i64, dp, 24, [load, i64, op, 24]]
                                        ],
                                        [
                                            'if',
                                            ['==', totb, 40],
                                            [
                                                progn,
                                                [store, i64, dp, 8, [load, i64, op, 8]],
                                                [store, i64, dp, 16, [load, i64, op, 16]],
                                                [store, i64, dp, 24, [load, i64, op, 24]],
                                                [store, i64, dp, 32, [load, i64, op, 32]]
                                            ],
                                            [
                                                'if',
                                                ['==', totb, 48],
                                                [
                                                    progn,
                                                    [store, i64, dp, 8, [load, i64, op, 8]],
                                                    [store, i64, dp, 16, [load, i64, op, 16]],
                                                    [store, i64, dp, 24, [load, i64, op, 24]],
                                                    [store, i64, dp, 32, [load, i64, op, 32]],
                                                    [store, i64, dp, 40, [load, i64, op, 40]]
                                                ],
                                                [
                                                    'let',
                                                    [[sp, i64, ['+', obj, 8]], [wp, i64, ['+', dst, 8]], [end_p, i64, ['+', dst, totb]]],
                                                    [
                                                        while,
                                                        ['u<=', ['+', wp, 16], end_p],
                                                        [store, i64, ['i64->ptr', wp], 0, [load, i64, ['i64->ptr', sp], 0]],
                                                        [store, i64, ['i64->ptr', wp], 8, [load, i64, ['i64->ptr', sp], 8]],
                                                        ['set!', sp, ['+', sp, 16]],
                                                        ['set!', wp, ['+', wp, 16]]
                                                    ],
                                                    ['if', ['u<', wp, end_p], [store, i64, ['i64->ptr', wp], 0, [load, i64, ['i64->ptr', sp], 0]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [store, i64, op, 0, ['or', dst, 1]],
                            [ret, ['or', dst, tg]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_evac_val",
            [[v_i, i64], [a_s, i64], [a_e, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [ob0, i64, ['tc-load', 'old-bump']],
                    [root_i, i64, [call, "rt_w1s_arena_evac_copy", v_i, a_s, a_e]],
                    [asz, i64, ['-', a_e, a_s]],
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                    [scan, i64, ob0],
                    [to_p, i64, ['tc-load', 'old-bump']]
                ],
                [
                    while,
                    ['u<', scan, to_p],
                    [
                        'let*',
                        [
                            [hdr, i64, [load, i64, ['i64->ptr', scan], 0]],
                            [sub, i64, ['and', hdr, 248]],
                            [totb, i64, [shr, hdr, 8]],
                            [sb, i64, 0],
                            [se, i64, 0]
                        ],
                        [
                            'if',
                            ['==', sub, 8],
                            [progn, ['set!', sb, ['+', scan, 8]], ['set!', se, ['+', scan, 24]]],
                            [
                                'if',
                                ['==', sub, 232],
                                [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, totb]]],
                                [
                                    'if',
                                    ['==', sub, 104],
                                    [
                                        'let',
                                        [[n, i64, [load, i64, ['i64->ptr', scan], 8]]],
                                        ['set!', sb, ['+', scan, 16]],
                                        ['set!', se, ['+', ['+', scan, 16], [shl, n, 3]]]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 16],
                                        [progn, ['set!', scan, ['+', scan, totb]], [continue]],
                                        [
                                            'if',
                                            ['==', sub, 168],
                                            [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, 24]]],
                                            [
                                                'if',
                                                ['==', sub, 32],
                                                [progn, ['set!', sb, ['+', scan, 32]], ['set!', se, ['+', scan, totb]]],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['==', sub, 24],
                                                        ['==', sub, 40],
                                                        ['==', sub, 120],
                                                        ['==', sub, 152],
                                                        ['==', sub, 176],
                                                        ['==', sub, 200]
                                                    ],
                                                    [progn, ['set!', sb, ['+', scan, 8]], ['set!', se, ['+', scan, 16]]],
                                                    [progn, ['set!', scan, ['+', scan, totb]], [continue]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', scan, ['+', scan, totb]],
                        [
                            while,
                            ['u<', sb, se],
                            [
                                'let*',
                                [[ov, i64, [load, i64, ['i64->ptr', sb], 0]], [tg, i64, ['and', ov, 7]]],
                                [
                                    'if',
                                    ['u<', ['-', tg, 1], 6],
                                    [
                                        'let',
                                        [[obj, i64, ['-', ov, tg]]],
                                        [
                                            'if',
                                            ['u<', ['-', obj, a_s], asz],
                                            [
                                                'let',
                                                [[chdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                                                [
                                                    'if',
                                                    ['!=', ['and', chdr, 1], 0],
                                                    [store, i64, ['i64->ptr', sb], 0, ['or', ['-', chdr, 1], tg]],
                                                    [
                                                        progn,
                                                        [store, i64, ['i64->ptr', to_p], 0, chdr],
                                                        [
                                                            'let',
                                                            [[ctot, i64, [shr, chdr, 8]]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 24],
                                                                [
                                                                    progn,
                                                                    [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                    [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 16],
                                                                    [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 32],
                                                                        [
                                                                            progn,
                                                                            [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                            [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]],
                                                                            [store, i64, ['i64->ptr', to_p], 24, [load, i64, ['i64->ptr', obj], 24]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 40],
                                                                            [
                                                                                progn,
                                                                                [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                                [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]],
                                                                                [store, i64, ['i64->ptr', to_p], 24, [load, i64, ['i64->ptr', obj], 24]],
                                                                                [store, i64, ['i64->ptr', to_p], 32, [load, i64, ['i64->ptr', obj], 32]]
                                                                            ],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 48],
                                                                                [
                                                                                    progn,
                                                                                    [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                                    [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]],
                                                                                    [store, i64, ['i64->ptr', to_p], 24, [load, i64, ['i64->ptr', obj], 24]],
                                                                                    [store, i64, ['i64->ptr', to_p], 32, [load, i64, ['i64->ptr', obj], 32]],
                                                                                    [store, i64, ['i64->ptr', to_p], 40, [load, i64, ['i64->ptr', obj], 40]]
                                                                                ],
                                                                                [
                                                                                    'let',
                                                                                    [[off, i64, 8]],
                                                                                    [
                                                                                        while,
                                                                                        ['u<', off, ctot],
                                                                                        [store, i64, ['i64->ptr', ['+', to_p, off]], 0, [load, i64, ['i64->ptr', ['+', obj, off]], 0]],
                                                                                        ['set!', off, ['+', off, 8]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [store, i64, ['i64->ptr', obj], 0, ['or', to_p, 1]],
                                                            [store, i64, ['i64->ptr', sb], 0, ['or', to_p, tg]],
                                                            ['set!', to_p, ['+', to_p, ctot]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['u<', ['-', obj, ns], nsz],
                                                [
                                                    progn,
                                                    [
                                                        'if',
                                                        [
                                                            'or',
                                                            ['==', ['tc-load', 'remset-buf'], 0],
                                                            ['>=', ['tc-load', 'remset-count'], ['tc-load', 'remset-cap']]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', [call, "rt_w1s_rem_try_grow"], 0],
                                                            [progn, ['call-void', "rt_w1s_arena_evac_abort", v_i, ob0, to_p, a_s, asz], [ret, root_i]]
                                                        ]
                                                    ],
                                                    ['call-void', "rt_rem_slot", sb, ov]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', sb, ['+', sb, 8]]
                        ]
                    ]
                ],
                ['tc-store', 'old-bump', to_p],
                [
                    'let',
                    [[evac_bytes, i64, ['-', to_p, ob0]]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        [
                            'let*',
                            [
                                [cur_hp, i64, ['hp-get']],
                                [sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]],
                                [used, i64, ['if', ['u>', cur_hp, sbhp], ['-', cur_hp, sbhp], 0]],
                                [charge, i64, ['if', ['u>', evac_bytes, used], evac_bytes, used]],
                                [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                            ],
                            [
                                'if',
                                ['u>', charge, mlft],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 336]], 0, 0],
                                    ['call-void', "rt_w1s_fatal_sb_mem"],
                                    [ret, root_i]
                                ]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 336]], 0, ['-', mlft, charge]],
                            [store, i64, ['i64->ptr', ['+', tc, 408]], 0, cur_hp]
                        ]
                    ]
                ],
                ['call-void', "rt_w1s_arena_do_reset", tc, a_s],
                [ret, root_i]
            ]
        ],
        [
            routine,
            "rt_w1s_evac_slots",
            [[p, i64], [hdr, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[sub, i64, ['and', hdr, 248]]],
                ['if', ['==', sub, 8], [ret, ['+', p, 8], ['+', p, 24]]],
                [
                    'if',
                    ['or', ['==', sub, 232], ['==', sub, 32]],
                    [ret, ['+', p, ['if', ['==', sub, 32], 32, 16]], ['+', p, [shr, hdr, 8]]]
                ],
                [
                    'if',
                    ['==', sub, 104],
                    [ret, ['+', p, 16], ['+', ['+', p, 16], [shl, [load, i64, ['i64->ptr', p], 8], 3]]]
                ],
                ['if', ['==', sub, 168], [ret, ['+', p, 16], ['+', p, 24]]],
                [
                    'if',
                    [
                        'or',
                        ['==', sub, 24],
                        ['==', sub, 40],
                        ['==', sub, 120],
                        ['==', sub, 152],
                        ['==', sub, 176],
                        ['==', sub, 200]
                    ],
                    [ret, ['+', p, 8], ['+', p, 16]]
                ],
                [ret, p, p]
            ]
        ],
        [
            routine,
            "rt_w1s_evac_unfwd",
            [[w, i64], [a_s, i64], [asz, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', w, 7]]],
                ['if', ['u>=', ['-', tg, 1], 6], [ret]],
                [
                    'let',
                    [[obj, i64, ['-', w, tg]]],
                    ['if', ['u>=', ['-', obj, a_s], asz], [ret]],
                    [
                        'let',
                        [[h, i64, [load, i64, ['i64->ptr', obj], 0]]],
                        ['if', ['==', ['and', h, 1], 0], [ret]],
                        [store, i64, ['i64->ptr', obj], 0, [load, i64, ['i64->ptr', ['-', h, 1]], 0]],
                        [store, i64, ['i64->ptr', ['-', h, 1]], 0, obj]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_evac_abort",
            [[v_i, i64], [ob0, i64], [to_p, i64], [a_s, i64], [asz, i64]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            ['call-void', "rt_w1s_evac_unfwd", v_i, a_s, asz],
            [
                'let',
                [[scan, i64, ob0]],
                [
                    while,
                    ['u<', scan, to_p],
                    [
                        'let',
                        [[o, i64, [load, i64, ['i64->ptr', scan], 0]]],
                        ['if', ['u>=', ['-', o, a_s], asz], [break]],
                        [
                            'let',
                            [[hdr, i64, [load, i64, ['i64->ptr', o], 0]]],
                            [
                                'let-mv',
                                [[sb, i64], [se, i64]],
                                [call, "rt_w1s_evac_slots", o, hdr],
                                [
                                    'let',
                                    [[sp, i64, sb]],
                                    [
                                        while,
                                        ['u<', sp, se],
                                        ['call-void', "rt_w1s_evac_unfwd", [load, i64, ['i64->ptr', sp], 0], a_s, asz],
                                        ['set!', sp, ['+', sp, 8]]
                                    ]
                                ]
                            ],
                            ['set!', scan, ['+', scan, [shr, hdr, 8]]]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[cnt, i64, ['tc-load', 'remset-count']], [rbuf, i64, ['tc-load', 'remset-buf']]],
                [
                    while,
                    [
                        'and',
                        ['>', cnt, 0],
                        ['u<', ['-', [loadx, i64, ['i64->ptr', rbuf], ['-', cnt, 1], 8, 0], ob0], ['-', to_p, ob0]]
                    ],
                    ['set!', cnt, ['-', cnt, 1]]
                ],
                ['tc-store', 'remset-count', cnt]
            ],
            ['tc-store', 'old-bump', ob0],
            [tailcall, "rt_gc_oom"]
        ],
        [
            routine,
            "rt_w1s_remset_ptr_obj_p",
            [[from, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [rcnt, i64, ['tc-load', 'remset-count']],
                    [rbuf, i64, ['tc-load', 'remset-buf']],
                    [ri, i64, from],
                    [wi, i64, from],
                    [found, i64, 0]
                ],
                ['if', ['or', ['==', rbuf, 0], ['>=', from, rcnt]], [ret, 0]],
                [
                    while,
                    ['<', ri, rcnt],
                    [
                        'let',
                        [[e, i64, [loadx, i64, ['i64->ptr', rbuf], ri, 8, 0]], [keep, i64, 1]],
                        [
                            'if',
                            ['!=', ['and', e, 1], 0],
                            [
                                'let*',
                                [[hdr, i64, [load, i64, ['i64->ptr', ['-', e, 1]], 0]], [sub, i64, ['and', hdr, 248]]],
                                [
                                    'if',
                                    ['==', ['and', hdr, 1], 0],
                                    [
                                        'if',
                                        [
                                            'or',
                                            ['==', sub, 8],
                                            ['==', sub, 24],
                                            ['==', sub, 32],
                                            ['==', sub, 40],
                                            ['==', sub, 104],
                                            ['==', sub, 120],
                                            ['==', sub, 152],
                                            ['==', sub, 168],
                                            ['==', sub, 176],
                                            ['==', sub, 200],
                                            ['==', sub, 232]
                                        ],
                                        ['set!', found, 1],
                                        ['set!', keep, 0]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['!=', keep, 0],
                            [progn, [storex, i64, ['i64->ptr', rbuf], wi, 8, 0, e], ['set!', wi, ['+', wi, 1]]]
                        ]
                    ],
                    ['set!', ri, ['+', ri, 1]]
                ],
                ['tc-store', 'remset-count', wi],
                [ret, found]
            ]
        ],
        [
            routine,
            "rt_arena_exit_mv",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[depth, i64, ['tc-load', 'arena-depth']]],
                ['if', ['==', depth, 0], [ret]],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [new_depth, i64, ['-', depth, 1]],
                        [arr, i64, ['+', tc, 63424]],
                        [
                            new_abase,
                            i64,
                            [
                                'if',
                                ['==', new_depth, 0],
                                0,
                                [load, i64, ['i64->ptr', ['+', arr, [shl, ['-', new_depth, 1], 5]]], 0]
                            ]
                        ]
                    ],
                    ['tc-store', 'arena-depth', new_depth],
                    ['tc-store', 'arena-base', new_abase],
                    [
                        'if',
                        ['>', new_depth, 0],
                        [
                            'let',
                            [[outer, i64, ['+', arr, [shl, ['-', new_depth, 1], 5]]]],
                            [store, i64, ['i64->ptr', outer], 16, ['or', [load, i64, ['i64->ptr', outer], 16], 1]],
                            [ret]
                        ],
                        [tailcall, "rt_w1s_nursery_shrink"]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_reset_ret",
            [[v, val], [tc, i64], [saved_hp, i64]],
            '->',
            [val],
            ['call-void', "rt_w1s_arena_do_reset", tc, saved_hp],
            [ret, v]
        ],
        [
            routine,
            "rt_w1s_arena_exit_evac",
            [[v, val], [saved_hp, i64], [cur_hp, i64], [new_depth, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [arr, i64, ['+', tc, 63424]],
                    [max_need, i64, ['-', cur_hp, saved_hp]],
                    [os, i64, ['tc-load', 'old-start']]
                ],
                [
                    'if',
                    ['==', os, 0],
                    [
                        'let*',
                        [[alt_s, i64, ['tc-load', 'old-alt-start']], [alt_e, i64, ['tc-load', 'old-alt-end']]],
                        [
                            'if',
                            ['!=', ['and', alt_s, 1], 0],
                            ['call-void', "rt_w1s_ring_leave", 0, 0],
                            [
                                'if',
                                ['and', ['!=', alt_s, 0], ['u>', alt_e, alt_s]],
                                [
                                    progn,
                                    ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]],
                                    ['tc-store', 'old-alt-start', 0],
                                    ['tc-store', 'old-alt-end', 0]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [nsz, i64, ['tc-load', 'nursery-size']],
                                [base_sz, i64, ['if', ['u>', nsz, 1048576], nsz, 1048576]],
                                [need_sz, i64, ['and', ['+', max_need, 4095], -4096]],
                                [isz, i64, ['if', ['u<', base_sz, need_sz], need_sz, base_sz]],
                                [m, i64, [sys, mmap, 0, isz, 3, 34, -1, 0]]
                            ],
                            ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret, v]]],
                            ['call-void', "rt_w1s_thp_hint", m, isz, 2097152],
                            ['tc-store', 'old-start', m],
                            ['tc-store', 'old-bump', m],
                            ['tc-store', 'old-end', ['+', m, isz]],
                            ['if', ['==', ['tc-load', 'semi-size'], 0], ['tc-store', 'semi-size', isz]]
                        ]
                    ]
                ],
                [
                    'if',
                    ['u>', ['+', ['tc-load', 'old-bump'], max_need], ['tc-load', 'old-end']],
                    [
                        'let',
                        [[kept, val, v]],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            [
                                'let',
                                [[sbhp, i64, [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                [
                                    'if',
                                    ['u>', cur_hp, sbhp],
                                    [
                                        'let',
                                        [[recl, i64, ['-', cur_hp, sbhp]], [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]],
                                        [
                                            'if',
                                            ['u>', recl, mlft],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', tc, 336]], 0, 0],
                                                ['call-void', "rt_w1s_fatal_sb_mem"],
                                                [ret, kept]
                                            ]
                                        ],
                                        [store, i64, ['i64->ptr', ['+', tc, 336]], 0, ['-', mlft, recl]],
                                        [store, i64, ['i64->ptr', ['+', tc, 408]], 0, cur_hp]
                                    ]
                                ],
                                [
                                    'let',
                                    [[orig_hl, i64, [load, i64, ['i64->ptr', ['+', tc, 368]], 0]]],
                                    ['if', ['!=', orig_hl, 0], ['hl-set', orig_hl]]
                                ]
                            ]
                        ],
                        ['tc-store', 'is-major', 1],
                        ['call-void', "rt_gc_entry"],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            [
                                'let*',
                                [
                                    [nhp, i64, ['hp-get']],
                                    [nhl, i64, ['hl-get']],
                                    [mlft2, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]],
                                    [avail2, i64, ['if', ['u>=', nhl, nhp], ['-', nhl, nhp], 0]]
                                ],
                                [store, i64, ['i64->ptr', ['+', tc, 368]], 0, nhl],
                                [store, i64, ['i64->ptr', ['+', tc, 408]], 0, nhp],
                                [store, i64, ['i64->ptr', ['+', tc, 416]], 0, nhp],
                                ['if', ['u<', mlft2, avail2], ['hl-set', ['+', nhp, mlft2]]]
                            ]
                        ],
                        [ret, kept]
                    ]
                ],
                [
                    'let',
                    [[evac_v, i64, [call, "rt_w1s_arena_evac_val", ['val->i64', v], saved_hp, cur_hp]]],
                    [
                        'if',
                        ['>', new_depth, 0],
                        [
                            'let',
                            [[outer, i64, ['+', arr, [shl, ['-', new_depth, 1], 5]]]],
                            [store, i64, ['i64->ptr', outer], 16, ['or', [load, i64, ['i64->ptr', outer], 16], 1]]
                        ]
                    ],
                    [ret, ['i64->val', evac_v]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_exit_remchk",
            [[v, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [depth, i64, ['tc-load', 'arena-depth']],
                    [tc, i64, ['tc-load', base]],
                    [new_depth, i64, ['-', depth, 1]],
                    [arr, i64, ['+', tc, 63424]],
                    [ent, i64, ['+', arr, [shl, new_depth, 5]]],
                    [saved_hp, i64, [load, i64, ['i64->ptr', ent], 0]],
                    [saved_ep, i64, [load, i64, ['i64->ptr', ent], 8]],
                    [cur_hp, i64, ['hp-get']]
                ],
                [
                    'if',
                    ['!=', [call, "rt_w1s_remset_ptr_obj_p", [shr, saved_ep, 32]], 0],
                    [progn, ['call-void', "rt_arena_exit_mv"], [ret, v]]
                ],
                [
                    'let',
                    [
                        [
                            new_abase,
                            i64,
                            [
                                'if',
                                ['==', new_depth, 0],
                                0,
                                [load, i64, ['i64->ptr', ['+', arr, [shl, ['-', new_depth, 1], 5]]], 0]
                            ]
                        ]
                    ],
                    ['tc-store', 'arena-depth', new_depth],
                    ['tc-store', 'arena-base', new_abase]
                ],
                [
                    'let*',
                    [[vw, i64, ['val->i64', v]], [tg, i64, ['and', vw, 7]]],
                    [
                        'if',
                        ['and', ['u<', ['-', tg, 1], 6], ['u<', ['-', ['-', vw, tg], saved_hp], ['-', cur_hp, saved_hp]]],
                        [tailcall, "rt_w1s_arena_exit_evac", v, saved_hp, cur_hp, new_depth]
                    ]
                ],
                ['call-void', "rt_w1s_arena_do_reset", tc, saved_hp],
                [ret, v]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_exit_dirty",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [depth, i64, ['tc-load', 'arena-depth']],
                    [tc, i64, ['tc-load', base]],
                    [new_depth, i64, ['-', depth, 1]],
                    [ent, i64, ['+', ['+', tc, 63424], [shl, new_depth, 5]]]
                ],
                ['tc-store', 'arena-depth', new_depth],
                [
                    'if',
                    ['>', new_depth, 0],
                    [
                        'let',
                        [[outer, i64, ['-', ent, 32]]],
                        ['tc-store', 'arena-base', [load, i64, ['i64->ptr', outer], 0]],
                        [store, i64, ['i64->ptr', outer], 16, ['or', [load, i64, ['i64->ptr', outer], 16], 1]],
                        [ret, v]
                    ]
                ],
                ['tc-store', 'arena-base', 0],
                [
                    'if',
                    [
                        'and',
                        ['!=', ['tc-load', sandbox], 2],
                        ['u<', ['+', ['tc-load', 'nursery-start'], ['tc-load', 'nursery-size']], ['tc-load', 'nursery-end']]
                    ],
                    [tailcall, "rt_w1s_arena_shrink_ret", v]
                ],
                [ret, v]
            ]
        ],
        [
            routine,
            "rt_w1s_arena_shrink_ret",
            [[v, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_nursery_shrink"],
            [ret, v]
        ],
        [
            routine,
            "rt_arena_exit",
            [[v, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[depth, i64, ['tc-load', 'arena-depth']]],
                ['if', ['==', depth, 0], [ret, v]],
                [
                    'let*',
                    [
                        [tc, i64, ['tc-load', base]],
                        [new_depth, i64, ['-', depth, 1]],
                        [ent, i64, ['+', ['+', tc, 63424], [shl, new_depth, 5]]],
                        [flags, i64, [load, i64, ['i64->ptr', ent], 16]]
                    ],
                    ['if', ['!=', ['and', flags, 1], 0], [tailcall, "rt_w1s_arena_exit_dirty", v]],
                    [
                        'if',
                        [
                            '!=',
                            ['and', [load, i64, ['i64->ptr', ent], 8], 4294967295],
                            ['and', ['+', ['tc-load', 'gc-minor-cnt'], ['tc-load', 'gc-major-cnt']], 4294967295]
                        ],
                        [tailcall, "rt_w1s_arena_exit_dirty", v]
                    ],
                    [
                        'let',
                        [[saved_hp, i64, [load, i64, ['i64->ptr', ent], 0]], [cur_hp, i64, ['hp-get']]],
                        ['if', ['u<=', cur_hp, saved_hp], [tailcall, "rt_w1s_arena_exit_dirty", v]],
                        ['tc-store', 'mv-roots', 0, [nil]],
                        ['tc-store', 'mv-roots', 1, [nil]],
                        ['tc-store', 'mv-roots', 2, [nil]],
                        ['tc-store', 'mv-roots', 3, [nil]],
                        ['if', ['!=', ['and', flags, 2], 0], [tailcall, "rt_w1s_arena_exit_remchk", v]],
                        ['tc-store', 'arena-depth', new_depth],
                        [
                            'tc-store',
                            'arena-base',
                            ['if', ['==', new_depth, 0], 0, [load, i64, ['i64->ptr', ['-', ent, 32]], 0]]
                        ],
                        [
                            'let*',
                            [[vw, i64, ['val->i64', v]], [tg, i64, ['and', vw, 7]]],
                            [
                                'if',
                                ['and', ['u<', ['-', tg, 1], 6], ['u<', ['-', ['-', vw, tg], saved_hp], ['-', cur_hp, saved_hp]]],
                                [tailcall, "rt_w1s_arena_exit_evac", v, saved_hp, cur_hp, new_depth]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['!=', [load, i64, ['i64->ptr', ['+', tc, 69720]], 0], 0], ['==', ['tc-load', sandbox], 2]],
                            [tailcall, "rt_w1s_arena_reset_ret", v, tc, saved_hp]
                        ],
                        ['hp-set', saved_hp],
                        [
                            'if',
                            ['==', new_depth, 0],
                            [
                                'if',
                                ['u<', ['+', ['tc-load', 'nursery-start'], ['tc-load', 'nursery-size']], ['tc-load', 'nursery-end']],
                                [tailcall, "rt_w1s_arena_shrink_ret", v]
                            ]
                        ],
                        [ret, v]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_sbin_mark",
            [[m, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 69648]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [[len, i64, [load, i64, ['i64->ptr', tab], 8]], [ep, i64, ['+', tab, 16]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, len],
                        [
                            'let',
                            [[off, i64, [shl, i, 4]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', ep], off], m],
                                [progn, [store, i64, ['i64->ptr', ep], ['+', off, 8], 1], [ret]]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_sbin_sweep",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69648]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [[len, i64, [load, i64, ['i64->ptr', tab], 8]], [ep, i64, ['+', tab, 16]], [i, i64, 0], [w, i64, 0]],
                    [
                        while,
                        ['<', i, len],
                        [
                            'let*',
                            [
                                [off, i64, [shl, i, 4]],
                                [m, i64, [load, i64, ['i64->ptr', ep], off]],
                                [mk, i64, [load, i64, ['i64->ptr', ep], ['+', off, 8]]]
                            ],
                            [
                                'if',
                                ['!=', mk, 0],
                                [
                                    'let',
                                    [[woff, i64, [shl, w, 4]]],
                                    ['if', ['!=', w, i], [store, i64, ['i64->ptr', ep], woff, m]],
                                    [store, i64, ['i64->ptr', ep], ['+', woff, 8], 0],
                                    ['set!', w, ['+', w, 1]]
                                ],
                                [
                                    'if',
                                    ['==', [xadd, i64, ['i64->ptr', m], 8, -1], 1],
                                    ['sys-void', munmap, m, [load, i64, ['i64->ptr', m], 0]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', tab], 8, w]
                ]
            ],
            [store, i64, ['i64->ptr', ['+', tc, 69704]], 0, 0],
            [store, i64, ['i64->ptr', ['+', tc, 69712]], 0, 0]
        ],
        [
            routine,
            "rt_w1s_fut_release_blk",
            [[blk, i64], [tab, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            ['if', ['<=', blk, 2], [ret]],
            [
                'let',
                [[old, i64, [xadd, i64, ['i64->ptr', ['+', blk, 56]], 0, -1]]],
                [
                    'if',
                    ['==', old, 1],
                    [
                        'let',
                        [[enc, i64, ['load-acq', i64, ['i64->ptr', ['+', blk, 40]], 0]]],
                        [
                            'if',
                            ['and', ['!=', ['and', enc, 7], 0], ['!=', enc, 7], ['!=', ['and', enc, -8], 0]],
                            [
                                'let*',
                                [
                                    [em, i64, ['and', enc, -8]],
                                    [fl, i64, [load, i64, ['i64->ptr', em], 16]],
                                    [eab, i64, [load, i64, ['i64->ptr', em], 8]],
                                    [
                                        need_w2p,
                                        b1,
                                        [
                                            'or',
                                            ['and', ['==', ['and', [shr, fl, 62], 1], 0], ['!=', ['and', [shr, fl, 60], 1], 0]],
                                            ['!=', ['and', [shr, fl, 61], 1], 0],
                                            ['!=', ['and', [shr, fl, 58], 1], 0]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['and', need_w2p, ['!=', tab, 0]],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', blk], 0, [load, i64, ['i64->ptr', tab], 16]],
                                        [store, i64, ['i64->ptr', tab], 16, blk],
                                        [ret]
                                    ]
                                ],
                                [
                                    'if',
                                    ['>', eab, 0],
                                    [
                                        impl,
                                        [apple, ['call-void', "rt_pal_munmap_raw", em, eab]],
                                        [portable, ['sys-void', munmap, em, eab]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[bsz, i64, ['if', ['==', ['arch-id'], 1], 16384, 4096]]],
                            [
                                impl,
                                [apple, ['call-void', "rt_pal_munmap_raw", blk, bsz]],
                                [portable, ['sys-void', munmap, blk, bsz]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fut_weak_reg_tc",
            [[tc, i64], [fut_obj, i64], [blk, i64], [free_fn, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]]],
                [
                    'if',
                    ['!=', tab, 0],
                    [
                        'let',
                        [[len, i64, [load, i64, ['i64->ptr', tab], 8]], [cap, i64, [load, i64, ['i64->ptr', tab], 0]]],
                        [
                            'if',
                            ['>=', len, cap],
                            [
                                'let*',
                                [
                                    [old_bytes, i64, ['and', ['+', ['+', 32, ['*', cap, 24]], 4095], -4096]],
                                    [new_bytes, i64, [shl, old_bytes, 1]],
                                    [new_cap, i64, [udiv, ['-', new_bytes, 32], 24]],
                                    [ntab, i64, [sys, mmap, 0, new_bytes, 3, 34, -1, 0]]
                                ],
                                ['if', ['or', ['<=', ntab, 0], ['u>', ntab, -4096]], [ret, 0]],
                                [memcpy, ['i64->ptr', ntab], ['i64->ptr', tab], ['+', 32, ['*', len, 24]]],
                                ['sys-void', munmap, tab, old_bytes],
                                [store, i64, ['i64->ptr', ntab], 0, new_cap],
                                [store, i64, ['i64->ptr', ['+', tc, 69720]], 0, ntab],
                                ['set!', tab, ntab]
                            ]
                        ]
                    ],
                    [
                        progn,
                        ['set!', tab, [sys, mmap, 0, 4096, 3, 34, -1, 0]],
                        ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], [ret, 0]],
                        [store, i64, ['i64->ptr', tab], 0, 169],
                        [store, i64, ['i64->ptr', tab], 8, 0],
                        [store, i64, ['i64->ptr', tab], 16, 0],
                        [store, i64, ['i64->ptr', tab], 24, 0],
                        [store, i64, ['i64->ptr', ['+', tc, 69720]], 0, tab]
                    ]
                ],
                [
                    'let*',
                    [
                        [len2, i64, [load, i64, ['i64->ptr', tab], 8]],
                        [ep, ptr, ['i64->ptr', ['+', ['+', tab, 32], ['*', len2, 24]]]]
                    ],
                    [store, i64, ep, 0, fut_obj],
                    [store, i64, ep, 8, blk],
                    [store, i64, ep, 16, 0],
                    [store, i64, ['i64->ptr', tab], 8, ['+', len2, 1]],
                    [ret, 1]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fut_weak_reg",
            [[fut_obj, i64], [blk, i64], [free_fn, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_w1s_fut_weak_reg_tc", ['tc-load', base], fut_obj, blk, free_fn]
        ],
        [
            routine,
            "rt_w1s_fut_weak_unreg",
            [[blk, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [[tc, i64, ['tc-load', base]], [tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [[len, i64, [load, i64, ['i64->ptr', tab], 8]], [ep, i64, ['+', tab, 32]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, len],
                        [
                            'let',
                            [[off, i64, ['*', i, 24]]],
                            [
                                'if',
                                ['==', [load, i64, ['i64->ptr', ep], ['+', off, 8]], blk],
                                [
                                    'let',
                                    [[last, i64, ['-', len, 1]]],
                                    [
                                        'if',
                                        ['!=', i, last],
                                        [
                                            'let',
                                            [[loff, i64, ['*', last, 24]]],
                                            [store, i64, ['i64->ptr', ep], off, [load, i64, ['i64->ptr', ep], loff]],
                                            [store, i64, ['i64->ptr', ep], ['+', off, 8], [load, i64, ['i64->ptr', ep], ['+', loff, 8]]],
                                            [store, i64, ['i64->ptr', ep], ['+', off, 16], [load, i64, ['i64->ptr', ep], ['+', loff, 16]]]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', tab], 8, last],
                                    [ret]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fut_weak_sweep",
            [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [
                        [len, i64, [load, i64, ['i64->ptr', tab], 8]],
                        [ep, i64, ['+', tab, 32]],
                        [nsz, i64, ['-', ne, ns]],
                        [osz, i64, ['-', oe, os]],
                        [i, i64, 0],
                        [w, i64, 0],
                        [has_old, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, len],
                        [
                            'let*',
                            [
                                [off, i64, ['*', i, 24]],
                                [fobj, i64, [load, i64, ['i64->ptr', ep], off]],
                                [blk, i64, [load, i64, ['i64->ptr', ep], ['+', off, 8]]],
                                [in_n, b1, ['and', ['!=', ns, 0], ['u<', ['-', fobj, ns], nsz]]],
                                [in_o, b1, ['and', ['!=', is_maj, 0], ['!=', os, 0], ['u<', ['-', fobj, os], osz]]]
                            ],
                            [
                                'if',
                                ['or', in_n, in_o],
                                [
                                    'let',
                                    [[hdr, i64, [load, i64, ['i64->ptr', fobj], 0]]],
                                    [
                                        'if',
                                        ['!=', ['and', hdr, 1], 0],
                                        [
                                            'let',
                                            [[moved, i64, ['-', hdr, 1]], [woff, i64, ['*', w, 24]]],
                                            [store, i64, ['i64->ptr', ep], woff, moved],
                                            [store, i64, ['i64->ptr', ep], ['+', woff, 8], blk],
                                            ['set!', w, ['+', w, 1]]
                                        ],
                                        ['call-void', "rt_w1s_fut_release_blk", blk, tab]
                                    ]
                                ],
                                [
                                    'let',
                                    [[woff, i64, ['*', w, 24]]],
                                    [
                                        'if',
                                        ['!=', w, i],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ep], woff, fobj],
                                            [store, i64, ['i64->ptr', ep], ['+', woff, 8], blk]
                                        ]
                                    ],
                                    ['set!', w, ['+', w, 1]],
                                    ['if', ['and', ['!=', os, 0], ['u<', ['-', fobj, os], osz]], ['set!', has_old, 1]]
                                ]
                            ]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', tab], 8, w],
                    [
                        'if',
                        ['!=', is_maj, 0],
                        [store, i64, ['i64->ptr', tab], 24, [shl, w, 32]],
                        [
                            'if',
                            ['and', ['!=', os, 0], ['!=', has_old, 0]],
                            [store, i64, ['i64->ptr', tab], 24, ['+', [load, i64, ['i64->ptr', tab], 24], 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fut_weak_release_all",
            [[tc, i64], [unmap_tab, i64]],
            '->',
            nil,
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let',
                    [
                        [len, i64, [load, i64, ['i64->ptr', tab], 8]],
                        [cap, i64, [load, i64, ['i64->ptr', tab], 0]],
                        [ep, i64, ['+', tab, 32]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, len],
                        ['call-void', "rt_w1s_fut_release_blk", [load, i64, ['i64->ptr', ep], ['+', ['*', i, 24], 8]], tab],
                        ['set!', i, ['+', i, 1]]
                    ],
                    [store, i64, ['i64->ptr', tab], 8, 0],
                    [store, i64, ['i64->ptr', tab], 24, 0],
                    [
                        'if',
                        ['!=', unmap_tab, 0],
                        [
                            'let',
                            [[bytes, i64, ['and', ['+', ['+', 32, ['*', cap, 24]], 4095], -4096]]],
                            [store, i64, ['i64->ptr', ['+', tc, 69720]], 0, 0],
                            [
                                impl,
                                [apple, ['call-void', "rt_pal_munmap_raw", tab, bytes]],
                                [portable, ['sys-void', munmap, tab, bytes]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fut_weak_unmap_tab",
            [[tc, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tab, i64, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]]],
                ['if', ['==', tab, 0], [ret]],
                [
                    'let*',
                    [
                        [cap, i64, [load, i64, ['i64->ptr', tab], 0]],
                        [bytes, i64, ['and', ['+', ['+', 32, ['*', cap, 24]], 4095], -4096]]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 69720]], 0, 0],
                    ['sys-void', munmap, tab, bytes]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_copy_2gen",
            [[v, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [to_slot, i64], [is_maj, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', v, 7]]],
                ['if', ['u>=', ['-', tg, 1], 6], [ret, v]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', v, tg]],
                        [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                        [osz, i64, ['if', ['and', ['!=', is_maj, 0], ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]]
                    ],
                    [
                        'if',
                        ['not', ['or', ['u<', ['-', obj, os], osz], ['u<', ['-', obj, ns], nsz]]],
                        [
                            progn,
                            [
                                'if',
                                ['and', ['==', tg, 2], ['or', ['!=', is_maj, 0], ['==', os, 0]]],
                                [
                                    'if',
                                    ['!=', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 69648]], 0], 0],
                                    [
                                        'if',
                                        ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 144],
                                        ['call-void', "rt_w1s_sbin_mark", ['-', obj, 16]]
                                    ]
                                ]
                            ],
                            [ret, v]
                        ]
                    ],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                        ['if', ['!=', ['and', hdr, 1], 0], [ret, ['or', ['-', hdr, 1], tg]]],
                        [
                            'let*',
                            [
                                [totb, i64, [shr, hdr, 8]],
                                [dst, i64, [load, i64, ['i64->ptr', to_slot], 0]],
                                [op, ptr, ['i64->ptr', obj]],
                                [dp, ptr, ['i64->ptr', dst]]
                            ],
                            [store, i64, ['i64->ptr', to_slot], 0, ['+', dst, totb]],
                            [store, i64, dp, 0, hdr],
                            [
                                'if',
                                ['==', totb, 24],
                                [progn, [store, i64, dp, 8, [load, i64, op, 8]], [store, i64, dp, 16, [load, i64, op, 16]]],
                                [
                                    'if',
                                    ['==', totb, 16],
                                    [store, i64, dp, 8, [load, i64, op, 8]],
                                    [
                                        'if',
                                        ['==', totb, 32],
                                        [
                                            progn,
                                            [store, i64, dp, 8, [load, i64, op, 8]],
                                            [store, i64, dp, 16, [load, i64, op, 16]],
                                            [store, i64, dp, 24, [load, i64, op, 24]]
                                        ],
                                        [
                                            'if',
                                            ['==', totb, 40],
                                            [
                                                progn,
                                                [store, i64, dp, 8, [load, i64, op, 8]],
                                                [store, i64, dp, 16, [load, i64, op, 16]],
                                                [store, i64, dp, 24, [load, i64, op, 24]],
                                                [store, i64, dp, 32, [load, i64, op, 32]]
                                            ],
                                            [
                                                'if',
                                                ['==', totb, 48],
                                                [
                                                    progn,
                                                    [store, i64, dp, 8, [load, i64, op, 8]],
                                                    [store, i64, dp, 16, [load, i64, op, 16]],
                                                    [store, i64, dp, 24, [load, i64, op, 24]],
                                                    [store, i64, dp, 32, [load, i64, op, 32]],
                                                    [store, i64, dp, 40, [load, i64, op, 40]]
                                                ],
                                                [
                                                    'let',
                                                    [[sp, i64, ['+', obj, 8]], [wp, i64, ['+', dst, 8]], [end_p, i64, ['+', dst, totb]]],
                                                    [
                                                        while,
                                                        ['u<=', ['+', wp, 16], end_p],
                                                        [store, i64, ['i64->ptr', wp], 0, [load, i64, ['i64->ptr', sp], 0]],
                                                        [store, i64, ['i64->ptr', wp], 8, [load, i64, ['i64->ptr', sp], 8]],
                                                        ['set!', sp, ['+', sp, 16]],
                                                        ['set!', wp, ['+', wp, 16]]
                                                    ],
                                                    ['if', ['u<', wp, end_p], [store, i64, ['i64->ptr', wp], 0, [load, i64, ['i64->ptr', sp], 0]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [store, i64, op, 0, ['or', dst, 1]],
                            [ret, ['or', dst, tg]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_range_2gen",
            [[s_i, i64], [e_i, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [to_slot, i64], [is_maj, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [cur, i64, s_i],
                    [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                    [osz, i64, ['if', ['and', ['!=', is_maj, 0], ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]],
                    [
                        sbin_tab,
                        i64,
                        [
                            'if',
                            ['or', ['!=', is_maj, 0], ['==', os, 0]],
                            [load, i64, ['i64->ptr', ['+', ['tc-load', base], 69648]], 0],
                            0
                        ]
                    ],
                    [to_p, i64, [load, i64, ['i64->ptr', to_slot], 0]]
                ],
                [
                    while,
                    ['u<', cur, e_i],
                    [
                        'let*',
                        [[ov, i64, [load, i64, ['i64->ptr', cur], 0]], [tg, i64, ['and', ov, 7]]],
                        [
                            'if',
                            ['u<', ['-', tg, 1], 6],
                            [
                                'let',
                                [[obj, i64, ['-', ov, tg]]],
                                [
                                    'if',
                                    ['or', ['u<', ['-', obj, os], osz], ['u<', ['-', obj, ns], nsz]],
                                    [
                                        'let',
                                        [[chdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                                        [
                                            'if',
                                            ['!=', ['and', chdr, 1], 0],
                                            [store, i64, ['i64->ptr', cur], 0, ['or', ['-', chdr, 1], tg]],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', to_p], 0, chdr],
                                                [
                                                    'let',
                                                    [[ctot, i64, [shr, chdr, 8]]],
                                                    [
                                                        'if',
                                                        ['==', ctot, 24],
                                                        [
                                                            progn,
                                                            [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                            [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', ctot, 16],
                                                            [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 32],
                                                                [
                                                                    progn,
                                                                    [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                    [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]],
                                                                    [store, i64, ['i64->ptr', to_p], 24, [load, i64, ['i64->ptr', obj], 24]]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 40],
                                                                    [
                                                                        progn,
                                                                        [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                        [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]],
                                                                        [store, i64, ['i64->ptr', to_p], 24, [load, i64, ['i64->ptr', obj], 24]],
                                                                        [store, i64, ['i64->ptr', to_p], 32, [load, i64, ['i64->ptr', obj], 32]]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 48],
                                                                        [
                                                                            progn,
                                                                            [store, i64, ['i64->ptr', to_p], 8, [load, i64, ['i64->ptr', obj], 8]],
                                                                            [store, i64, ['i64->ptr', to_p], 16, [load, i64, ['i64->ptr', obj], 16]],
                                                                            [store, i64, ['i64->ptr', to_p], 24, [load, i64, ['i64->ptr', obj], 24]],
                                                                            [store, i64, ['i64->ptr', to_p], 32, [load, i64, ['i64->ptr', obj], 32]],
                                                                            [store, i64, ['i64->ptr', to_p], 40, [load, i64, ['i64->ptr', obj], 40]]
                                                                        ],
                                                                        [
                                                                            'let',
                                                                            [[off, i64, 8]],
                                                                            [
                                                                                while,
                                                                                ['u<', off, ctot],
                                                                                [store, i64, ['i64->ptr', ['+', to_p, off]], 0, [load, i64, ['i64->ptr', ['+', obj, off]], 0]],
                                                                                ['set!', off, ['+', off, 8]]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [store, i64, ['i64->ptr', obj], 0, ['or', to_p, 1]],
                                                    [store, i64, ['i64->ptr', cur], 0, ['or', to_p, tg]],
                                                    ['set!', to_p, ['+', to_p, ctot]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['==', tg, 2], ['!=', sbin_tab, 0]],
                                        [
                                            'if',
                                            ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 144],
                                            [
                                                'let',
                                                [
                                                    [m, i64, ['-', obj, 16]],
                                                    [slen, i64, [load, i64, ['i64->ptr', sbin_tab], 8]],
                                                    [sep, i64, ['+', sbin_tab, 16]],
                                                    [si, i64, 0]
                                                ],
                                                [
                                                    while,
                                                    ['<', si, slen],
                                                    [
                                                        'let',
                                                        [[soff, i64, [shl, si, 4]]],
                                                        [
                                                            'if',
                                                            ['==', [load, i64, ['i64->ptr', sep], soff], m],
                                                            [progn, [store, i64, ['i64->ptr', sep], ['+', soff, 8], 1], [break]]
                                                        ]
                                                    ],
                                                    ['set!', si, ['+', si, 1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, ['+', cur, 8]]
                ],
                [store, i64, ['i64->ptr', to_slot], 0, to_p]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_major_loop",
            [[scan_s, i64], [to_p_in, i64], [ns, i64], [nsz, i64], [os, i64], [osz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[scan, i64, scan_s], [to_p, ptr, ['i64->ptr', to_p_in]]],
                [
                    while,
                    ['u<', scan, ['ptr->i64', to_p]],
                    [
                        'let*',
                        [[hdr, i64, [load, i64, ['i64->ptr', scan], 0]], [sub, i64, ['and', hdr, 248]]],
                        [
                            'if',
                            ['==', sub, 8],
                            [
                                'let',
                                [
                                    [ps, i64, scan],
                                    [ov0, i64, [load, i64, ['i64->ptr', scan], 8]],
                                    [ov1, i64, [load, i64, ['i64->ptr', scan], 16]]
                                ],
                                ['set!', scan, ['+', scan, 24]],
                                [
                                    'if',
                                    ['or', ['u<', ['-', ov0, os], osz], ['u<', ['-', ov0, ns], nsz]],
                                    [
                                        'let',
                                        [[tg, i64, ['and', ov0, 7]]],
                                        [
                                            'if',
                                            ['u<', ['-', tg, 1], 6],
                                            [
                                                'let*',
                                                [[op, ptr, ['i64->ptr', ['-', ov0, tg]]], [chdr, i64, [load, i64, op, 0]]],
                                                [
                                                    'if',
                                                    ['!=', ['and', chdr, 1], 0],
                                                    [store, i64, ['i64->ptr', ['+', ps, 8]], 0, ['or', ['-', chdr, 1], tg]],
                                                    [
                                                        progn,
                                                        [store, i64, to_p, 0, chdr],
                                                        [
                                                            'let',
                                                            [[ctot, i64, [shr, chdr, 8]]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 24],
                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 16],
                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 32],
                                                                        [
                                                                            progn,
                                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                            [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 40],
                                                                            [
                                                                                progn,
                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                            ],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 48],
                                                                                [
                                                                                    progn,
                                                                                    [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                                    [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                                ],
                                                                                [
                                                                                    'if',
                                                                                    ['u>=', ctot, 56],
                                                                                    [
                                                                                        'let',
                                                                                        [[off, i64, ['-', ctot, 16]]],
                                                                                        [
                                                                                            while,
                                                                                            ['>=', off, 8],
                                                                                            [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                            ['set!', off, ['-', off, 16]]
                                                                                        ],
                                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                            [store, i64, ['i64->ptr', ['+', ps, 8]], 0, ['or', ['ptr->i64', to_p], tg]],
                                                            ['set!', to_p, ['ptr+', to_p, ctot]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['or', ['u<', ['-', ov1, os], osz], ['u<', ['-', ov1, ns], nsz]],
                                    [
                                        'let',
                                        [[tg, i64, ['and', ov1, 7]]],
                                        [
                                            'if',
                                            ['u<', ['-', tg, 1], 6],
                                            [
                                                'let*',
                                                [[op, ptr, ['i64->ptr', ['-', ov1, tg]]], [chdr, i64, [load, i64, op, 0]]],
                                                [
                                                    'if',
                                                    ['!=', ['and', chdr, 1], 0],
                                                    [store, i64, ['i64->ptr', ['+', ps, 16]], 0, ['or', ['-', chdr, 1], tg]],
                                                    [
                                                        progn,
                                                        [store, i64, to_p, 0, chdr],
                                                        [
                                                            'let',
                                                            [[ctot, i64, [shr, chdr, 8]]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 24],
                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 16],
                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 32],
                                                                        [
                                                                            progn,
                                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                            [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 40],
                                                                            [
                                                                                progn,
                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                            ],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 48],
                                                                                [
                                                                                    progn,
                                                                                    [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                                    [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                                ],
                                                                                [
                                                                                    'if',
                                                                                    ['u>=', ctot, 56],
                                                                                    [
                                                                                        'let',
                                                                                        [[off, i64, ['-', ctot, 16]]],
                                                                                        [
                                                                                            while,
                                                                                            ['>=', off, 8],
                                                                                            [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                            ['set!', off, ['-', off, 16]]
                                                                                        ],
                                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                            [store, i64, ['i64->ptr', ['+', ps, 16]], 0, ['or', ['ptr->i64', to_p], tg]],
                                                            ['set!', to_p, ['ptr+', to_p, ctot]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[totb, i64, [shr, hdr, 8]], [sb, i64, 0], [se, i64, 0]],
                                [
                                    'if',
                                    ['==', sub, 232],
                                    [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, totb]]],
                                    [
                                        'if',
                                        ['==', sub, 16],
                                        [progn, ['set!', scan, ['+', scan, totb]], [continue]],
                                        [
                                            'if',
                                            ['==', sub, 104],
                                            [
                                                'let',
                                                [[n, i64, [load, i64, ['i64->ptr', scan], 8]]],
                                                ['set!', sb, ['+', scan, 16]],
                                                ['set!', se, ['+', ['+', scan, 16], [shl, n, 3]]]
                                            ],
                                            [
                                                'if',
                                                ['==', sub, 168],
                                                [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, 24]]],
                                                [
                                                    'if',
                                                    ['==', sub, 32],
                                                    [progn, ['set!', sb, ['+', scan, 32]], ['set!', se, ['+', scan, totb]]],
                                                    [
                                                        'if',
                                                        [
                                                            'or',
                                                            ['==', sub, 24],
                                                            ['==', sub, 40],
                                                            ['==', sub, 120],
                                                            ['==', sub, 152],
                                                            ['==', sub, 176],
                                                            ['==', sub, 200]
                                                        ],
                                                        [progn, ['set!', sb, ['+', scan, 8]], ['set!', se, ['+', scan, 16]]],
                                                        [progn, ['set!', scan, ['+', scan, totb]], [continue]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', scan, ['+', scan, totb]],
                                [
                                    while,
                                    ['u<', sb, se],
                                    [
                                        'let',
                                        [[ov, i64, [load, i64, ['i64->ptr', sb], 0]]],
                                        [
                                            'if',
                                            ['or', ['u<', ['-', ov, os], osz], ['u<', ['-', ov, ns], nsz]],
                                            [
                                                'let',
                                                [[tg, i64, ['and', ov, 7]]],
                                                [
                                                    'if',
                                                    ['u<', ['-', tg, 1], 6],
                                                    [
                                                        'let*',
                                                        [[op, ptr, ['i64->ptr', ['-', ov, tg]]], [chdr, i64, [load, i64, op, 0]]],
                                                        [
                                                            'if',
                                                            ['!=', ['and', chdr, 1], 0],
                                                            [store, i64, ['i64->ptr', sb], 0, ['or', ['-', chdr, 1], tg]],
                                                            [
                                                                progn,
                                                                [store, i64, to_p, 0, chdr],
                                                                [
                                                                    'let',
                                                                    [[ctot, i64, [shr, chdr, 8]]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 24],
                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 16],
                                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 32],
                                                                                [
                                                                                    progn,
                                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                                ],
                                                                                [
                                                                                    'if',
                                                                                    ['==', ctot, 40],
                                                                                    [
                                                                                        progn,
                                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                        [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                                    ],
                                                                                    [
                                                                                        'if',
                                                                                        ['==', ctot, 48],
                                                                                        [
                                                                                            progn,
                                                                                            [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                            [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                                            [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                                        ],
                                                                                        [
                                                                                            'if',
                                                                                            ['u>=', ctot, 56],
                                                                                            [
                                                                                                'let',
                                                                                                [[off, i64, ['-', ctot, 16]]],
                                                                                                [
                                                                                                    while,
                                                                                                    ['>=', off, 8],
                                                                                                    [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                                    ['set!', off, ['-', off, 16]]
                                                                                                ],
                                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                                    [store, i64, ['i64->ptr', sb], 0, ['or', ['ptr->i64', to_p], tg]],
                                                                    ['set!', to_p, ['ptr+', to_p, ctot]]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', sb, ['+', sb, 8]]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, ['ptr->i64', to_p]]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_major_loop_sbin",
            [[scan_s, i64], [to_p_in, i64], [ns, i64], [nsz, i64], [os, i64], [osz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [scan, i64, scan_s],
                    [sbin_tab, i64, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 69648]], 0]],
                    [to_p, ptr, ['i64->ptr', to_p_in]]
                ],
                [
                    while,
                    ['u<', scan, ['ptr->i64', to_p]],
                    [
                        'let*',
                        [
                            [hdr, i64, [load, i64, ['i64->ptr', scan], 0]],
                            [sub, i64, ['and', hdr, 248]],
                            [totb, i64, [shr, hdr, 8]],
                            [sb, i64, 0],
                            [se, i64, 0]
                        ],
                        [
                            'if',
                            ['==', sub, 8],
                            [progn, ['set!', sb, ['+', scan, 8]], ['set!', se, ['+', scan, 24]]],
                            [
                                'if',
                                ['==', sub, 232],
                                [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, totb]]],
                                [
                                    'if',
                                    ['==', sub, 16],
                                    [progn, ['set!', scan, ['+', scan, totb]], [continue]],
                                    [
                                        'if',
                                        ['==', sub, 104],
                                        [
                                            'let',
                                            [[n, i64, [load, i64, ['i64->ptr', scan], 8]]],
                                            ['set!', sb, ['+', scan, 16]],
                                            ['set!', se, ['+', ['+', scan, 16], [shl, n, 3]]]
                                        ],
                                        [
                                            'if',
                                            ['==', sub, 168],
                                            [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, 24]]],
                                            [
                                                'if',
                                                ['==', sub, 32],
                                                [progn, ['set!', sb, ['+', scan, 32]], ['set!', se, ['+', scan, totb]]],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['==', sub, 24],
                                                        ['==', sub, 40],
                                                        ['==', sub, 120],
                                                        ['==', sub, 152],
                                                        ['==', sub, 176],
                                                        ['==', sub, 200]
                                                    ],
                                                    [progn, ['set!', sb, ['+', scan, 8]], ['set!', se, ['+', scan, 16]]],
                                                    [progn, ['set!', scan, ['+', scan, totb]], [continue]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', scan, ['+', scan, totb]],
                        [
                            while,
                            ['u<', sb, se],
                            [
                                'let*',
                                [[ov, i64, [load, i64, ['i64->ptr', sb], 0]], [tg, i64, ['and', ov, 7]]],
                                [
                                    'if',
                                    ['u<', ['-', tg, 1], 6],
                                    [
                                        'let',
                                        [[obj, i64, ['-', ov, tg]]],
                                        [
                                            'if',
                                            ['or', ['u<', ['-', obj, os], osz], ['u<', ['-', obj, ns], nsz]],
                                            [
                                                'let*',
                                                [[op, ptr, ['i64->ptr', obj]], [chdr, i64, [load, i64, op, 0]]],
                                                [
                                                    'if',
                                                    ['!=', ['and', chdr, 1], 0],
                                                    [store, i64, ['i64->ptr', sb], 0, ['or', ['-', chdr, 1], tg]],
                                                    [
                                                        progn,
                                                        [store, i64, to_p, 0, chdr],
                                                        [
                                                            'let',
                                                            [[ctot, i64, [shr, chdr, 8]]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 24],
                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 16],
                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 32],
                                                                        [
                                                                            progn,
                                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                            [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 40],
                                                                            [
                                                                                progn,
                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                            ],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 48],
                                                                                [
                                                                                    progn,
                                                                                    [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                                    [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                                ],
                                                                                [
                                                                                    'let',
                                                                                    [['end', i64, ['-', ctot, 16]], [off, i64, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 'end', [vload, [vec, i8, 16], op, 'end']],
                                                                                    [
                                                                                        while,
                                                                                        ['<', off, 'end'],
                                                                                        [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                        ['set!', off, ['+', off, 16]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                            [store, i64, ['i64->ptr', sb], 0, ['or', ['ptr->i64', to_p], tg]],
                                                            ['set!', to_p, ['ptr+', to_p, ctot]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['and', ['==', tg, 2], ['!=', sbin_tab, 0]],
                                                [
                                                    'if',
                                                    ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 144],
                                                    [
                                                        'let',
                                                        [
                                                            [m, i64, ['-', obj, 16]],
                                                            [slen, i64, [load, i64, ['i64->ptr', sbin_tab], 8]],
                                                            [sep, i64, ['+', sbin_tab, 16]],
                                                            [si, i64, 0]
                                                        ],
                                                        [
                                                            while,
                                                            ['<', si, slen],
                                                            [
                                                                'let',
                                                                [[soff, i64, [shl, si, 4]]],
                                                                [
                                                                    'if',
                                                                    ['==', [load, i64, ['i64->ptr', sep], soff], m],
                                                                    [progn, [store, i64, ['i64->ptr', sep], ['+', soff, 8], 1], [break]]
                                                                ]
                                                            ],
                                                            ['set!', si, ['+', si, 1]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', sb, ['+', sb, 8]]
                        ]
                    ]
                ],
                [ret, ['ptr->i64', to_p]]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_obj_2gen",
            [[p, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [to_slot, i64], [is_maj, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [hdr, i64, [load, i64, ['i64->ptr', p], 0]],
                    [sub, i64, ['and', hdr, 248]],
                    [totb, i64, [shr, hdr, 8]]
                ],
                [
                    'if',
                    ['==', sub, 8],
                    [
                        progn,
                        [
                            'call-void',
                            "rt_w1s_gc_scan_range_2gen",
                            ['+', p, 8],
                            ['+', p, 24],
                            ns,
                            ne,
                            os,
                            oe,
                            to_slot,
                            is_maj
                        ],
                        [ret, ['+', p, 24]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', sub, 24],
                            ['==', sub, 40],
                            ['==', sub, 120],
                            ['==', sub, 152],
                            ['==', sub, 176],
                            ['==', sub, 200]
                        ],
                        [
                            'call-void',
                            "rt_w1s_gc_scan_range_2gen",
                            ['+', p, 8],
                            ['+', p, 16],
                            ns,
                            ne,
                            os,
                            oe,
                            to_slot,
                            is_maj
                        ],
                        [
                            'if',
                            ['==', sub, 32],
                            [
                                'call-void',
                                "rt_w1s_gc_scan_range_2gen",
                                ['+', p, 32],
                                ['+', p, totb],
                                ns,
                                ne,
                                os,
                                oe,
                                to_slot,
                                is_maj
                            ],
                            [
                                'if',
                                ['==', sub, 104],
                                [
                                    'let',
                                    [[n, i64, [load, i64, ['i64->ptr', ['+', p, 8]], 0]]],
                                    [
                                        'call-void',
                                        "rt_w1s_gc_scan_range_2gen",
                                        ['+', p, 16],
                                        ['+', p, ['+', 16, ['*', n, 8]]],
                                        ns,
                                        ne,
                                        os,
                                        oe,
                                        to_slot,
                                        is_maj
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', sub, 168],
                                    [
                                        'call-void',
                                        "rt_w1s_gc_scan_range_2gen",
                                        ['+', p, 16],
                                        ['+', p, 24],
                                        ns,
                                        ne,
                                        os,
                                        oe,
                                        to_slot,
                                        is_maj
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 232],
                                        [
                                            'call-void',
                                            "rt_w1s_gc_scan_range_2gen",
                                            ['+', p, 16],
                                            ['+', p, totb],
                                            ns,
                                            ne,
                                            os,
                                            oe,
                                            to_slot,
                                            is_maj
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, ['+', p, totb]]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_copy_nursery",
            [[obj, i64], [tg, i64], [to_slot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[op, ptr, ['i64->ptr', obj]], [hdr, i64, [load, i64, op, 0]]],
                ['if', ['!=', ['and', hdr, 1], 0], [ret, ['or', ['-', hdr, 1], tg]]],
                [
                    'let*',
                    [
                        [totb, i64, [shr, hdr, 8]],
                        [dst, i64, [load, i64, ['i64->ptr', to_slot], 0]],
                        [dp, ptr, ['i64->ptr', dst]]
                    ],
                    [store, i64, ['i64->ptr', to_slot], 0, ['+', dst, totb]],
                    [store, i64, dp, 0, hdr],
                    [
                        'if',
                        ['==', totb, 24],
                        [progn, [store, i64, dp, 8, [load, i64, op, 8]], [store, i64, dp, 16, [load, i64, op, 16]]],
                        [
                            'if',
                            ['==', totb, 16],
                            [store, i64, dp, 8, [load, i64, op, 8]],
                            [
                                'if',
                                ['==', totb, 32],
                                [
                                    progn,
                                    [store, i64, dp, 8, [load, i64, op, 8]],
                                    [store, i64, dp, 16, [load, i64, op, 16]],
                                    [store, i64, dp, 24, [load, i64, op, 24]]
                                ],
                                [
                                    'if',
                                    ['==', totb, 40],
                                    [
                                        progn,
                                        [store, i64, dp, 8, [load, i64, op, 8]],
                                        [store, i64, dp, 16, [load, i64, op, 16]],
                                        [store, i64, dp, 24, [load, i64, op, 24]],
                                        [store, i64, dp, 32, [load, i64, op, 32]]
                                    ],
                                    [
                                        'if',
                                        ['==', totb, 48],
                                        [
                                            progn,
                                            [store, i64, dp, 8, [load, i64, op, 8]],
                                            [store, i64, dp, 16, [load, i64, op, 16]],
                                            [store, i64, dp, 24, [load, i64, op, 24]],
                                            [store, i64, dp, 32, [load, i64, op, 32]],
                                            [store, i64, dp, 40, [load, i64, op, 40]]
                                        ],
                                        [
                                            'let',
                                            [[sp, i64, ['+', obj, 8]], [wp, i64, ['+', dst, 8]], [end_p, i64, ['+', dst, totb]]],
                                            [
                                                while,
                                                ['u<=', ['+', wp, 16], end_p],
                                                [store, i64, ['i64->ptr', wp], 0, [load, i64, ['i64->ptr', sp], 0]],
                                                [store, i64, ['i64->ptr', wp], 8, [load, i64, ['i64->ptr', sp], 8]],
                                                ['set!', sp, ['+', sp, 16]],
                                                ['set!', wp, ['+', wp, 16]]
                                            ],
                                            ['if', ['u<', wp, end_p], [store, i64, ['i64->ptr', wp], 0, [load, i64, ['i64->ptr', sp], 0]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [store, i64, op, 0, ['or', dst, 1]],
                    [ret, ['or', dst, tg]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_range_minor",
            [[s_i, i64], [e_i, i64], [ns, i64], [nsz, i64], [to_slot, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur, i64, s_i], [to_p, ptr, ['i64->ptr', [load, i64, ['i64->ptr', to_slot], 0]]]],
                [
                    while,
                    ['u<', cur, e_i],
                    [
                        'let',
                        [[ov, i64, [load, i64, ['i64->ptr', cur], 0]]],
                        [
                            'if',
                            ['u<', ['-', ov, ns], nsz],
                            [
                                'let',
                                [[tg, i64, ['and', ov, 7]]],
                                [
                                    'if',
                                    ['u<', ['-', tg, 1], 6],
                                    [
                                        'let*',
                                        [[op, ptr, ['i64->ptr', ['-', ov, tg]]], [chdr, i64, [load, i64, op, 0]]],
                                        [
                                            'if',
                                            ['!=', ['and', chdr, 1], 0],
                                            [store, i64, ['i64->ptr', cur], 0, ['or', ['-', chdr, 1], tg]],
                                            [
                                                progn,
                                                [store, i64, to_p, 0, chdr],
                                                [
                                                    'let',
                                                    [[ctot, i64, [shr, chdr, 8]]],
                                                    [
                                                        'if',
                                                        ['==', ctot, 24],
                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                        [
                                                            'if',
                                                            ['==', ctot, 16],
                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 32],
                                                                [
                                                                    progn,
                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                    [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 40],
                                                                    [
                                                                        progn,
                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                        [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 48],
                                                                        [
                                                                            progn,
                                                                            [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                            [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                            [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['u>=', ctot, 56],
                                                                            [
                                                                                'let',
                                                                                [[off, i64, ['-', ctot, 16]]],
                                                                                [
                                                                                    while,
                                                                                    ['>=', off, 8],
                                                                                    [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                    ['set!', off, ['-', off, 16]]
                                                                                ],
                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                    [store, i64, ['i64->ptr', cur], 0, ['or', ['ptr->i64', to_p], tg]],
                                                    ['set!', to_p, ['ptr+', to_p, ctot]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, ['+', cur, 8]]
                ],
                [store, i64, ['i64->ptr', to_slot], 0, ['ptr->i64', to_p]]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_minor_loop",
            [[scan_s, i64], [to_p_in, i64], [ns, i64], [nsz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [scan, i64, scan_s],
                    [to_p, ptr, ['i64->ptr', to_p_in]],
                    [tagged_span, i64, ['and', ['+', nsz, 7], -8]]
                ],
                [
                    while,
                    ['u<', scan, ['ptr->i64', to_p]],
                    [
                        'let*',
                        [[hdr, i64, [load, i64, ['i64->ptr', scan], 0]], [sub, i64, ['and', hdr, 248]]],
                        [
                            'if',
                            ['==', sub, 8],
                            [
                                'let',
                                [
                                    [ps, i64, scan],
                                    [ov0, i64, [load, i64, ['i64->ptr', scan], 8]],
                                    [ov1, i64, [load, i64, ['i64->ptr', scan], 16]]
                                ],
                                ['set!', scan, ['+', scan, 24]],
                                [
                                    'if',
                                    ['u<', ['-', ov0, ns], tagged_span],
                                    [
                                        'let',
                                        [[tg, i64, ['and', ov0, 7]]],
                                        [
                                            'if',
                                            ['u<', ['-', tg, 1], 6],
                                            [
                                                'let*',
                                                [[op, ptr, ['i64->ptr', ['and', ov0, -8]]], [chdr, i64, [load, i64, op, 0]]],
                                                [
                                                    'if',
                                                    ['!=', ['and', chdr, 1], 0],
                                                    [store, i64, ['i64->ptr', ['+', ps, 8]], 0, ['or', ['-', chdr, 1], tg]],
                                                    [
                                                        progn,
                                                        [store, i64, to_p, 0, chdr],
                                                        [
                                                            'let',
                                                            [[ctot, i64, [shr, chdr, 8]]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 24],
                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 16],
                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 32],
                                                                        [
                                                                            progn,
                                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                            [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 40],
                                                                            [
                                                                                progn,
                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                            ],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 48],
                                                                                [
                                                                                    progn,
                                                                                    [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                                    [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                                ],
                                                                                [
                                                                                    'if',
                                                                                    ['u>=', ctot, 56],
                                                                                    [
                                                                                        'let',
                                                                                        [[off, i64, ['-', ctot, 16]]],
                                                                                        [
                                                                                            while,
                                                                                            ['>=', off, 8],
                                                                                            [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                            ['set!', off, ['-', off, 16]]
                                                                                        ],
                                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                            [store, i64, ['i64->ptr', ['+', ps, 8]], 0, ['or', ['ptr->i64', to_p], tg]],
                                                            ['set!', to_p, ['ptr+', to_p, ctot]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'if',
                                    ['u<', ['-', ov1, ns], tagged_span],
                                    [
                                        'let',
                                        [[tg, i64, ['and', ov1, 7]]],
                                        [
                                            'if',
                                            ['u<', ['-', tg, 1], 6],
                                            [
                                                'let*',
                                                [[op, ptr, ['i64->ptr', ['and', ov1, -8]]], [chdr, i64, [load, i64, op, 0]]],
                                                [
                                                    'if',
                                                    ['!=', ['and', chdr, 1], 0],
                                                    [store, i64, ['i64->ptr', ['+', ps, 16]], 0, ['or', ['-', chdr, 1], tg]],
                                                    [
                                                        progn,
                                                        [store, i64, to_p, 0, chdr],
                                                        [
                                                            'let',
                                                            [[ctot, i64, [shr, chdr, 8]]],
                                                            [
                                                                'if',
                                                                ['==', ctot, 24],
                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                [
                                                                    'if',
                                                                    ['==', ctot, 16],
                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 32],
                                                                        [
                                                                            progn,
                                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                            [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                        ],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 40],
                                                                            [
                                                                                progn,
                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                            ],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 48],
                                                                                [
                                                                                    progn,
                                                                                    [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                                    [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                                ],
                                                                                [
                                                                                    'if',
                                                                                    ['u>=', ctot, 56],
                                                                                    [
                                                                                        'let',
                                                                                        [[off, i64, ['-', ctot, 16]]],
                                                                                        [
                                                                                            while,
                                                                                            ['>=', off, 8],
                                                                                            [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                            ['set!', off, ['-', off, 16]]
                                                                                        ],
                                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                            [store, i64, ['i64->ptr', ['+', ps, 16]], 0, ['or', ['ptr->i64', to_p], tg]],
                                                            ['set!', to_p, ['ptr+', to_p, ctot]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[totb, i64, [shr, hdr, 8]], [sb, i64, 0], [se, i64, 0]],
                                [
                                    'if',
                                    ['==', sub, 232],
                                    [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, totb]]],
                                    [
                                        'if',
                                        ['==', sub, 16],
                                        [progn, ['set!', scan, ['+', scan, totb]], [continue]],
                                        [
                                            'if',
                                            ['==', sub, 104],
                                            [
                                                'let',
                                                [[n, i64, [load, i64, ['i64->ptr', scan], 8]]],
                                                ['set!', sb, ['+', scan, 16]],
                                                ['set!', se, ['+', ['+', scan, 16], [shl, n, 3]]]
                                            ],
                                            [
                                                'if',
                                                ['==', sub, 168],
                                                [progn, ['set!', sb, ['+', scan, 16]], ['set!', se, ['+', scan, 24]]],
                                                [
                                                    'if',
                                                    ['==', sub, 32],
                                                    [progn, ['set!', sb, ['+', scan, 32]], ['set!', se, ['+', scan, totb]]],
                                                    [
                                                        'if',
                                                        ['!=', ['and', [shr, 38305832, [shr, sub, 3]], 1], 0],
                                                        [progn, ['set!', sb, ['+', scan, 8]], ['set!', se, ['+', scan, 16]]],
                                                        [progn, ['set!', scan, ['+', scan, totb]], [continue]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', scan, ['+', scan, totb]],
                                [
                                    while,
                                    ['u<', sb, se],
                                    [
                                        'let',
                                        [[ov, i64, [load, i64, ['i64->ptr', sb], 0]]],
                                        [
                                            'if',
                                            ['u<', ['-', ov, ns], tagged_span],
                                            [
                                                'let',
                                                [[tg, i64, ['and', ov, 7]]],
                                                [
                                                    'if',
                                                    ['u<', ['-', tg, 1], 6],
                                                    [
                                                        'let*',
                                                        [[op, ptr, ['i64->ptr', ['and', ov, -8]]], [chdr, i64, [load, i64, op, 0]]],
                                                        [
                                                            'if',
                                                            ['!=', ['and', chdr, 1], 0],
                                                            [store, i64, ['i64->ptr', sb], 0, ['or', ['-', chdr, 1], tg]],
                                                            [
                                                                progn,
                                                                [store, i64, to_p, 0, chdr],
                                                                [
                                                                    'let',
                                                                    [[ctot, i64, [shr, chdr, 8]]],
                                                                    [
                                                                        'if',
                                                                        ['==', ctot, 24],
                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                        [
                                                                            'if',
                                                                            ['==', ctot, 16],
                                                                            [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                            [
                                                                                'if',
                                                                                ['==', ctot, 32],
                                                                                [
                                                                                    progn,
                                                                                    [store, i64, to_p, 8, [load, i64, op, 8]],
                                                                                    [vstore, [vec, i8, 16], to_p, 16, [vload, [vec, i8, 16], op, 16]]
                                                                                ],
                                                                                [
                                                                                    'if',
                                                                                    ['==', ctot, 40],
                                                                                    [
                                                                                        progn,
                                                                                        [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                        [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]]
                                                                                    ],
                                                                                    [
                                                                                        'if',
                                                                                        ['==', ctot, 48],
                                                                                        [
                                                                                            progn,
                                                                                            [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]],
                                                                                            [vstore, [vec, i8, 16], to_p, 24, [vload, [vec, i8, 16], op, 24]],
                                                                                            [store, i64, to_p, 40, [load, i64, op, 40]]
                                                                                        ],
                                                                                        [
                                                                                            'if',
                                                                                            ['u>=', ctot, 56],
                                                                                            [
                                                                                                'let',
                                                                                                [[off, i64, ['-', ctot, 16]]],
                                                                                                [
                                                                                                    while,
                                                                                                    ['>=', off, 8],
                                                                                                    [vstore, [vec, i8, 16], to_p, off, [vload, [vec, i8, 16], op, off]],
                                                                                                    ['set!', off, ['-', off, 16]]
                                                                                                ],
                                                                                                [vstore, [vec, i8, 16], to_p, 8, [vload, [vec, i8, 16], op, 8]]
                                                                                            ]
                                                                                        ]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [store, i64, op, 0, ['or', ['ptr->i64', to_p], 1]],
                                                                    [store, i64, ['i64->ptr', sb], 0, ['or', ['ptr->i64', to_p], tg]],
                                                                    ['set!', to_p, ['ptr+', to_p, ctot]]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', sb, ['+', sb, 8]]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, ['ptr->i64', to_p]]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_obj_minor",
            [[p, i64], [ns, i64], [nsz, i64], [to_slot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [pp, ptr, ['i64->ptr', p]],
                    [hdr, i64, [load, i64, pp, 0]],
                    [sub, i64, ['and', hdr, 248]],
                    [totb, i64, [shr, hdr, 8]]
                ],
                [
                    'if',
                    ['==', sub, 8],
                    [
                        'let*',
                        [[ov0, i64, [load, i64, pp, 8]], [tg0, i64, ['and', ov0, 7]]],
                        [
                            'if',
                            ['and', ['!=', tg0, 0], ['!=', ov0, 7]],
                            [
                                'let',
                                [[obj0, i64, ['-', ov0, tg0]]],
                                [
                                    'if',
                                    ['u<', ['-', obj0, ns], nsz],
                                    [store, i64, pp, 8, [call, "rt_w1s_gc_copy_nursery", obj0, tg0, to_slot]]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [[ov1, i64, [load, i64, pp, 16]], [tg1, i64, ['and', ov1, 7]]],
                            [
                                'if',
                                ['and', ['!=', tg1, 0], ['!=', ov1, 7]],
                                [
                                    'let',
                                    [[obj1, i64, ['-', ov1, tg1]]],
                                    [
                                        'if',
                                        ['u<', ['-', obj1, ns], nsz],
                                        [store, i64, pp, 16, [call, "rt_w1s_gc_copy_nursery", obj1, tg1, to_slot]]
                                    ]
                                ]
                            ]
                        ],
                        [ret, ['+', p, 24]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', sub, 24],
                            ['==', sub, 40],
                            ['==', sub, 120],
                            ['==', sub, 152],
                            ['==', sub, 176],
                            ['==', sub, 200]
                        ],
                        [
                            'let*',
                            [[ov, i64, [load, i64, pp, 8]], [tg, i64, ['and', ov, 7]]],
                            [
                                'if',
                                ['and', ['!=', tg, 0], ['!=', ov, 7]],
                                [
                                    'let',
                                    [[obj, i64, ['-', ov, tg]]],
                                    [
                                        'if',
                                        ['u<', ['-', obj, ns], nsz],
                                        [store, i64, pp, 8, [call, "rt_w1s_gc_copy_nursery", obj, tg, to_slot]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'if',
                            ['==', sub, 32],
                            ['call-void', "rt_w1s_gc_scan_range_minor", ['+', p, 32], ['+', p, totb], ns, nsz, to_slot],
                            [
                                'if',
                                ['==', sub, 104],
                                [
                                    'let',
                                    [[n, i64, [load, i64, pp, 8]]],
                                    [
                                        'call-void',
                                        "rt_w1s_gc_scan_range_minor",
                                        ['+', p, 16],
                                        ['+', p, ['+', 16, ['*', n, 8]]],
                                        ns,
                                        nsz,
                                        to_slot
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', sub, 168],
                                    [
                                        'let*',
                                        [[ov, i64, [load, i64, pp, 16]], [tg, i64, ['and', ov, 7]]],
                                        [
                                            'if',
                                            ['and', ['!=', tg, 0], ['!=', ov, 7]],
                                            [
                                                'let',
                                                [[obj, i64, ['-', ov, tg]]],
                                                [
                                                    'if',
                                                    ['u<', ['-', obj, ns], nsz],
                                                    [store, i64, pp, 16, [call, "rt_w1s_gc_copy_nursery", obj, tg, to_slot]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', sub, 232],
                                        ['call-void', "rt_w1s_gc_scan_range_minor", ['+', p, 16], ['+', p, totb], ns, nsz, to_slot]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [ret, ['+', p, totb]]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_scan_all_roots_minor",
            [[tc, i64], [ns, i64], [nsz, i64], [to_slot, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur_fp, i64, ['fp-get']]],
                [
                    while,
                    ['and', ['!=', cur_fp, 0], ['==', ['and', cur_fp, 7], 0]],
                    [
                        'let',
                        [[nslots, i64, [load, i64, ['i64->ptr', ['-', cur_fp, 8]], 0]]],
                        [
                            'if',
                            ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                            [
                                'let',
                                [[s_beg, i64, ['-', cur_fp, ['*', ['+', nslots, 1], 8]]], [s_end, i64, ['-', cur_fp, 8]]],
                                ['call-void', "rt_w1s_gc_scan_range_minor", s_beg, s_end, ns, nsz, to_slot]
                            ]
                        ]
                    ],
                    ['set!', cur_fp, [load, i64, ['i64->ptr', cur_fp], 0]]
                ]
            ],
            [
                'let',
                [[seg, i64, ['tc-load', 'ffi-saved-fp']]],
                [
                    while,
                    ['and', ['!=', seg, 0], ['==', ['and', seg, 7], 0]],
                    [
                        'let',
                        [[sfp, i64, [load, i64, ['i64->ptr', seg], 8]]],
                        [
                            while,
                            ['and', ['!=', sfp, 0], ['==', ['and', sfp, 7], 0]],
                            [
                                'let',
                                [[nslots, i64, [load, i64, ['i64->ptr', ['-', sfp, 8]], 0]]],
                                [
                                    'if',
                                    ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                                    [
                                        'let',
                                        [[s_beg, i64, ['-', sfp, ['*', ['+', nslots, 1], 8]]], [s_end, i64, ['-', sfp, 8]]],
                                        ['call-void', "rt_w1s_gc_scan_range_minor", s_beg, s_end, ns, nsz, to_slot]
                                    ]
                                ]
                            ],
                            ['set!', sfp, [load, i64, ['i64->ptr', sfp], 0]]
                        ]
                    ],
                    ['set!', seg, [load, i64, ['i64->ptr', seg], 0]]
                ]
            ],
            ['call-void', "rt_w1s_gc_scan_range_minor", ['+', tc, 232], ['+', tc, 264], ns, nsz, to_slot],
            ['call-void', "rt_w1s_gc_scan_range_minor", ['+', tc, 65480], ['+', tc, 65488], ns, nsz, to_slot],
            ['call-void', "rt_w1s_gc_scan_range_minor", ['+', tc, 69744], ['+', tc, 69800], ns, nsz, to_slot],
            [
                'let',
                [
                    [jrs, i64, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                    [jre, i64, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]],
                    [jrs2, i64, [load, i64, ['i64->ptr', ['+', tc, 480]], 0]],
                    [jre2, i64, [load, i64, ['i64->ptr', ['+', tc, 488]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', jrs, 0], ['u<', jrs, jre]],
                    ['call-void', "rt_w1s_gc_scan_range_minor", jrs, jre, ns, nsz, to_slot]
                ],
                [
                    'if',
                    ['and', ['!=', jrs2, 0], ['u<', jrs2, jre2]],
                    ['call-void', "rt_w1s_gc_scan_range_minor", jrs2, jre2, ns, nsz, to_slot]
                ],
                [
                    'let',
                    [[jnode, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                    [
                        while,
                        ['!=', jnode, 0],
                        [
                            'let',
                            [
                                [cs, i64, [load, i64, ['i64->ptr', ['+', jnode, 33554408]], 0]],
                                [ce, i64, [load, i64, ['i64->ptr', ['+', jnode, 33554416]], 0]]
                            ],
                            [
                                'if',
                                ['and', ['u<', cs, ce], ['!=', cs, jrs], ['!=', cs, jrs2]],
                                ['call-void', "rt_w1s_gc_scan_range_minor", cs, ce, ns, nsz, to_slot]
                            ]
                        ],
                        ['set!', jnode, [load, i64, ['i64->ptr', ['+', jnode, 33554424]], 0]]
                    ]
                ]
            ],
            [
                'let',
                [[eargc, i64, ['tc-load', 'extra-argc']]],
                [
                    'if',
                    ['>', eargc, 0],
                    [
                        'call-void',
                        "rt_w1s_gc_scan_range_minor",
                        ['+', tc, 512],
                        ['+', tc, ['+', 512, ['*', eargc, 8]]],
                        ns,
                        nsz,
                        to_slot
                    ]
                ]
            ],
            [
                'if',
                ['==', ['tc-load', 'non-main'], 0],
                [
                    progn,
                    [
                        'let',
                        [
                            [sr_s, i64, ['sym-addr', "rt_static_roots_start"]],
                            [sr_e, i64, ['sym-addr', "rt_static_roots_end"]],
                            [mg_s, i64, ['sym-addr', "xa_mut_globals_start"]],
                            [mg_e, i64, ['sym-addr', "xa_mut_globals_end"]]
                        ],
                        [
                            'if',
                            ['u<', sr_s, sr_e],
                            ['call-void', "rt_w1s_gc_scan_range_minor", sr_s, sr_e, ns, nsz, to_slot]
                        ],
                        [
                            'if',
                            ['u<', mg_s, mg_e],
                            ['call-void', "rt_w1s_gc_scan_range_minor", mg_s, mg_e, ns, nsz, to_slot]
                        ]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0],
                        [
                            'let',
                            [
                                [cg_s, i64, ['sym-addr', "xa_const_globals_start"]],
                                [cg_e, i64, ['sym-addr', "xa_const_globals_end"]]
                            ],
                            [
                                'if',
                                ['u<', cg_s, cg_e],
                                ['call-void', "rt_w1s_gc_scan_range_minor", cg_s, cg_e, ns, nsz, to_slot]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'let',
                [[rcnt, i64, ['tc-load', 'remset-count']], [rbuf, i64, ['tc-load', 'remset-buf']], [ri, i64, 0]],
                [
                    'if',
                    ['and', ['!=', rbuf, 0], ['>', rcnt, 0]],
                    [
                        while,
                        ['<', ri, rcnt],
                        [
                            'let',
                            [[slot_addr, i64, [loadx, i64, ['i64->ptr', rbuf], ri, 8, 0]]],
                            [
                                'if',
                                ['!=', ['and', slot_addr, 1], 0],
                                [
                                    'let',
                                    [[wob, i64, ['-', slot_addr, 1]]],
                                    [
                                        'if',
                                        ['==', ['and', [load, i64, ['i64->ptr', wob], 0], 1], 0],
                                        [
                                            'let',
                                            [['_wnx', i64, [call, "rt_w1s_gc_scan_obj_minor", wob, ns, nsz, to_slot]]],
                                            ['set!', '_wnx', 0]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [[ov, i64, [load, i64, ['i64->ptr', slot_addr], 0]], [tg, i64, ['and', ov, 7]]],
                                    [
                                        'if',
                                        ['and', ['!=', tg, 0], ['!=', ov, 7]],
                                        [
                                            'let',
                                            [[obj, i64, ['-', ov, tg]]],
                                            [
                                                'if',
                                                ['u<', ['-', obj, ns], nsz],
                                                [store, i64, ['i64->ptr', slot_addr], 0, [call, "rt_w1s_gc_copy_nursery", obj, tg, to_slot]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        ['set!', ri, ['+', ri, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_gc_sweep_syms_2gen",
            [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [prev_addr, i64, ['+', tc, 104]],
                    [cur, i64, ['tc-load', 'weak-sym-head']],
                    [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                    [osz, i64, ['if', ['and', ['!=', is_maj, 0], ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'let',
                        [[nxt, i64, [load, i64, ['i64->ptr', ['+', cur, 24]], 0]]],
                        [
                            'if',
                            ['or', ['u<', ['-', cur, ns], nsz], ['u<', ['-', cur, os], osz]],
                            [
                                'let',
                                [[hdr, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                [
                                    'if',
                                    ['!=', ['and', hdr, 1], 0],
                                    [
                                        'let',
                                        [[moved, i64, ['-', hdr, 1]]],
                                        [store, i64, ['i64->ptr', prev_addr], 0, moved],
                                        [store, i64, ['i64->ptr', ['+', moved, 24]], 0, nxt],
                                        ['set!', prev_addr, ['+', moved, 24]]
                                    ],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', prev_addr], 0, nxt],
                                        [
                                            'let',
                                            [[wsp, ptr, ['i64->ptr', ['sym-addr', "rt_weak_swept"]]]],
                                            [store, i64, wsp, 0, ['+', [load, i64, wsp, 0], 1]]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', prev_addr, ['+', cur, 24]]
                        ],
                        ['set!', cur, nxt]
                    ]
                ],
                [
                    'if',
                    ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                    [
                        'let',
                        [[dirty, i64, ['tc-load', 'weak-sym-dirty']]],
                        [
                            'if',
                            ['or', ['!=', ['and', dirty, 1], 0], ['and', ['!=', is_maj, 0], ['!=', ['and', dirty, 2], 0]]],
                            [
                                'let*',
                                [
                                    [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                                    [bend, i64, ['+', bkts, 131072]],
                                    [bp, i64, bkts],
                                    [any_surv, i64, 0]
                                ],
                                [
                                    while,
                                    ['u<', bp, bend],
                                    [
                                        'let',
                                        [[scur, i64, [load, i64, ['i64->ptr', bp], 0]]],
                                        [
                                            'if',
                                            ['!=', scur, 0],
                                            [
                                                'let',
                                                [[pa, i64, bp]],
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
                                                                        progn,
                                                                        [store, i64, ['i64->ptr', pa], 0, snxt],
                                                                        [
                                                                            'let',
                                                                            [[wsp, ptr, ['i64->ptr', ['sym-addr', "rt_weak_swept"]]]],
                                                                            [store, i64, wsp, 0, ['+', [load, i64, wsp, 0], 1]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['set!', pa, ['+', scur, 24]]
                                                        ],
                                                        ['set!', scur, snxt]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', bp, ['+', bp, 8]]
                                ],
                                [
                                    'if',
                                    ['!=', is_maj, 0],
                                    ['tc-store', 'weak-sym-dirty', ['if', ['!=', any_surv, 0], 2, 0]],
                                    [
                                        'if',
                                        ['==', ['tc-load', 'old-start'], 0],
                                        ['tc-store', 'weak-sym-dirty', ['if', ['!=', any_surv, 0], 1, 0]],
                                        [
                                            'tc-store',
                                            'weak-sym-dirty',
                                            ['if', ['or', ['!=', any_surv, 0], ['!=', ['and', dirty, 2], 0]], 2, 0]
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
            "rt_gc_scan_obj",
            [[p, i64], [from_s, i64], [from_e, i64], [to_ptr_slot, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [tailcall, "rt_w1s_gc_scan_obj_2gen", p, from_s, from_e, 0, 0, to_ptr_slot, 0]
        ],
        [
            routine,
            "rt_w1s_gc_scan_all_roots",
            [
                [tc, i64],
                [ns, i64],
                [ne, i64],
                [os, i64],
                [oe, i64],
                [to_slot, i64],
                [is_maj, i64],
                [scan_rem, i64]
            ],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[cur_fp, i64, ['fp-get']]],
                [
                    while,
                    ['and', ['!=', cur_fp, 0], ['==', ['and', cur_fp, 7], 0]],
                    [
                        'let',
                        [[nslots, i64, [load, i64, ['i64->ptr', ['-', cur_fp, 8]], 0]]],
                        [
                            'if',
                            ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                            [
                                'let',
                                [[s_beg, i64, ['-', cur_fp, ['*', ['+', nslots, 1], 8]]], [s_end, i64, ['-', cur_fp, 8]]],
                                ['call-void', "rt_w1s_gc_scan_range_2gen", s_beg, s_end, ns, ne, os, oe, to_slot, is_maj]
                            ]
                        ]
                    ],
                    ['set!', cur_fp, [load, i64, ['i64->ptr', cur_fp], 0]]
                ]
            ],
            [
                'let',
                [[seg, i64, ['tc-load', 'ffi-saved-fp']]],
                [
                    while,
                    ['and', ['!=', seg, 0], ['==', ['and', seg, 7], 0]],
                    [
                        'let',
                        [[sfp, i64, [load, i64, ['i64->ptr', seg], 8]]],
                        [
                            while,
                            ['and', ['!=', sfp, 0], ['==', ['and', sfp, 7], 0]],
                            [
                                'let',
                                [[nslots, i64, [load, i64, ['i64->ptr', ['-', sfp, 8]], 0]]],
                                [
                                    'if',
                                    ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                                    [
                                        'let',
                                        [[s_beg, i64, ['-', sfp, ['*', ['+', nslots, 1], 8]]], [s_end, i64, ['-', sfp, 8]]],
                                        ['call-void', "rt_w1s_gc_scan_range_2gen", s_beg, s_end, ns, ne, os, oe, to_slot, is_maj]
                                    ]
                                ]
                            ],
                            ['set!', sfp, [load, i64, ['i64->ptr', sfp], 0]]
                        ]
                    ],
                    ['set!', seg, [load, i64, ['i64->ptr', seg], 0]]
                ]
            ],
            [
                'call-void',
                "rt_w1s_gc_scan_range_2gen",
                ['+', tc, 232],
                ['+', tc, 264],
                ns,
                ne,
                os,
                oe,
                to_slot,
                is_maj
            ],
            [
                'call-void',
                "rt_w1s_gc_scan_range_2gen",
                ['+', tc, 65480],
                ['+', tc, 65488],
                ns,
                ne,
                os,
                oe,
                to_slot,
                is_maj
            ],
            [
                'call-void',
                "rt_w1s_gc_scan_range_2gen",
                ['+', tc, 69744],
                ['+', tc, 69800],
                ns,
                ne,
                os,
                oe,
                to_slot,
                is_maj
            ],
            [
                'let',
                [
                    [jrs, i64, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                    [jre, i64, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]],
                    [jrs2, i64, [load, i64, ['i64->ptr', ['+', tc, 480]], 0]],
                    [jre2, i64, [load, i64, ['i64->ptr', ['+', tc, 488]], 0]]
                ],
                [
                    'if',
                    ['and', ['!=', jrs, 0], ['u<', jrs, jre]],
                    ['call-void', "rt_w1s_gc_scan_range_2gen", jrs, jre, ns, ne, os, oe, to_slot, is_maj]
                ],
                [
                    'if',
                    ['and', ['!=', jrs2, 0], ['u<', jrs2, jre2]],
                    ['call-void', "rt_w1s_gc_scan_range_2gen", jrs2, jre2, ns, ne, os, oe, to_slot, is_maj]
                ],
                [
                    'let',
                    [[jnode, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                    [
                        while,
                        ['!=', jnode, 0],
                        [
                            'let',
                            [
                                [cs, i64, [load, i64, ['i64->ptr', ['+', jnode, 33554408]], 0]],
                                [ce, i64, [load, i64, ['i64->ptr', ['+', jnode, 33554416]], 0]]
                            ],
                            [
                                'if',
                                ['and', ['u<', cs, ce], ['!=', cs, jrs], ['!=', cs, jrs2]],
                                ['call-void', "rt_w1s_gc_scan_range_2gen", cs, ce, ns, ne, os, oe, to_slot, is_maj]
                            ]
                        ],
                        ['set!', jnode, [load, i64, ['i64->ptr', ['+', jnode, 33554424]], 0]]
                    ]
                ]
            ],
            [
                'let',
                [[eargc, i64, ['tc-load', 'extra-argc']]],
                [
                    'if',
                    ['>', eargc, 0],
                    [
                        'call-void',
                        "rt_w1s_gc_scan_range_2gen",
                        ['+', tc, 512],
                        ['+', tc, ['+', 512, ['*', eargc, 8]]],
                        ns,
                        ne,
                        os,
                        oe,
                        to_slot,
                        is_maj
                    ]
                ]
            ],
            [
                'if',
                ['==', ['tc-load', 'non-main'], 0],
                [
                    progn,
                    [
                        'let',
                        [
                            [sr_s, i64, ['sym-addr', "rt_static_roots_start"]],
                            [sr_e, i64, ['sym-addr', "rt_static_roots_end"]],
                            [mg_s, i64, ['sym-addr', "xa_mut_globals_start"]],
                            [mg_e, i64, ['sym-addr', "xa_mut_globals_end"]]
                        ],
                        [
                            'if',
                            ['u<', sr_s, sr_e],
                            ['call-void', "rt_w1s_gc_scan_range_2gen", sr_s, sr_e, ns, ne, os, oe, to_slot, is_maj]
                        ],
                        [
                            'if',
                            ['u<', mg_s, mg_e],
                            ['call-void', "rt_w1s_gc_scan_range_2gen", mg_s, mg_e, ns, ne, os, oe, to_slot, is_maj]
                        ]
                    ],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0],
                        [
                            'let',
                            [
                                [cg_s, i64, ['sym-addr', "xa_const_globals_start"]],
                                [cg_e, i64, ['sym-addr', "xa_const_globals_end"]]
                            ],
                            [
                                'if',
                                ['u<', cg_s, cg_e],
                                ['call-void', "rt_w1s_gc_scan_range_2gen", cg_s, cg_e, ns, ne, os, oe, to_slot, is_maj]
                            ]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['!=', scan_rem, 0],
                [
                    'let',
                    [[rcnt, i64, ['tc-load', 'remset-count']], [rbuf, i64, ['tc-load', 'remset-buf']], [ri, i64, 0]],
                    [
                        'if',
                        ['and', ['!=', rbuf, 0], ['>', rcnt, 0]],
                        [
                            while,
                            ['<', ri, rcnt],
                            [
                                'let',
                                [[slot_addr, i64, [loadx, i64, ['i64->ptr', rbuf], ri, 8, 0]]],
                                [
                                    'if',
                                    ['!=', ['and', slot_addr, 1], 0],
                                    [
                                        'let',
                                        [[wob, i64, ['-', slot_addr, 1]]],
                                        [
                                            'if',
                                            ['and', ['==', is_maj, 0], ['==', ['and', [load, i64, ['i64->ptr', wob], 0], 1], 0]],
                                            [
                                                'let',
                                                [['_wnx', i64, [call, "rt_w1s_gc_scan_obj_2gen", wob, ns, ne, os, oe, to_slot, is_maj]]],
                                                ['set!', '_wnx', 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[ov, i64, [load, i64, ['i64->ptr', slot_addr], 0]]],
                                        [
                                            'if',
                                            ['and', ['!=', ['and', ov, 7], 0], ['!=', ov, 7]],
                                            [
                                                'let',
                                                [[nv, i64, [call, "rt_w1s_gc_copy_2gen", ov, ns, ne, os, oe, to_slot, is_maj]]],
                                                ['if', ['!=', nv, ov], [store, i64, ['i64->ptr', slot_addr], 0, nv]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['set!', ri, ['+', ri, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_gc_run",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [sz0, i64, ['tc-load', 'nursery-size']],
                    [nsz, i64, ['if', ['==', sz0, 0], ['if', ['u>', ne, ns], ['-', ne, ns], 65536], sz0]],
                    [cur_hp, i64, ['hp-get']],
                    [used_n, i64, ['if', ['and', ['!=', ns, 0], ['u>=', cur_hp, ns]], ['-', cur_hp, ns], 0]],
                    [os, i64, ['tc-load', 'old-start']],
                    [oe, i64, ['tc-load', 'old-end']],
                    [ob, i64, ['tc-load', 'old-bump']],
                    [alt_s, i64, ['tc-load', 'old-alt-start']],
                    [alt_e, i64, ['tc-load', 'old-alt-end']],
                    [maj_req, i64, ['tc-load', 'is-major']]
                ],
                ['tc-store', 'is-major', 0],
                [
                    'if',
                    [
                        'and',
                        ['!=', ['and', alt_s, 1], 0],
                        ['or', ['==', os, 0], ['==', [call, "rt_w1s_ring_ok", ns], 0]]
                    ],
                    [progn, ['call-void', "rt_w1s_ring_leave", os, oe], ['set!', alt_s, 0], ['set!', alt_e, 0]]
                ],
                [
                    'if',
                    ['==', maj_req, 0],
                    [
                        progn,
                        [
                            'if',
                            ['!=', [load, i64, ['i64->ptr', ['+', tc, 69648]], 0], 0],
                            [
                                'let',
                                [
                                    [sb_bytes, i64, [load, i64, ['i64->ptr', ['+', tc, 69704]], 0]],
                                    [sb_cnt, i64, [load, i64, ['i64->ptr', ['+', tc, 69712]], 0]],
                                    [sb_thresh, i64, ['if', ['u>', nsz, 16777216], nsz, 16777216]]
                                ],
                                ['if', ['or', ['u>=', sb_bytes, sb_thresh], ['u>=', sb_cnt, 128]], ['set!', maj_req, 1]]
                            ]
                        ],
                        [
                            'let',
                            [[ftab, i64, [load, i64, ['i64->ptr', ['+', tc, 69720]], 0]]],
                            [
                                'if',
                                ['and', ['==', maj_req, 0], ['!=', ftab, 0]],
                                [
                                    'let',
                                    [[flen, i64, [load, i64, ['i64->ptr', ftab], 8]], [fhd, i64, [load, i64, ['i64->ptr', ftab], 24]]],
                                    [
                                        'if',
                                        [
                                            'or',
                                            ['and', ['>=', flen, 64], ['>=', flen, [shl, [shr, fhd, 32], 1]]],
                                            ['>=', ['and', fhd, 4294967295], 64]
                                        ],
                                        ['set!', maj_req, 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                ['tc-store', 'gc-bytes-alloc', ['+', ['tc-load', 'gc-bytes-alloc'], used_n]],
                [
                    'if',
                    ['and', ['==', os, 0], ['!=', ns, 0], ['==', maj_req, 0]],
                    [
                        'let*',
                        [
                            [
                                init_osz,
                                i64,
                                [
                                    'if',
                                    ['and', ['!=', ['tc-load', sandbox], 2], ['u>=', nsz, 1048576]],
                                    [shl, nsz, 1],
                                    ['if', ['u<', nsz, 65536], 65536, nsz]
                                ]
                            ],
                            [m, i64, [sys, mmap, 0, init_osz, 3, 34, -1, 0]]
                        ],
                        [
                            'if',
                            ['or', ['<=', m, 0], ['u>', m, -4096]],
                            [progn, ['tc-store', 'is-major', 0], ['call-void', "rt_gc_oom"], [ret]]
                        ],
                        ['tc-store', 'old-start', m],
                        ['tc-store', 'old-bump', m],
                        ['tc-store', 'old-end', ['+', m, init_osz]],
                        ['if', ['==', ['tc-load', 'semi-size'], 0], ['tc-store', 'semi-size', init_osz]],
                        ['set!', os, m],
                        ['set!', ob, m],
                        ['set!', oe, ['+', m, init_osz]]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', os, 0], ['==', ns, 0]],
                    [
                        'let',
                        [[to_s, i64, alt_s], [to_e, i64, alt_e]],
                        [
                            'if',
                            ['or', ['==', to_s, 0], ['u<', ['-', to_e, to_s], nsz]],
                            [
                                progn,
                                ['tc-store', 'old-alt-start', 0],
                                ['tc-store', 'old-alt-end', 0],
                                ['if', ['and', ['!=', to_s, 0], ['u>', to_e, to_s]], ['sys-void', munmap, to_s, ['-', to_e, to_s]]],
                                [
                                    'let',
                                    [[m, i64, [sys, mmap, 0, nsz, 3, 34, -1, 0]]],
                                    [
                                        'if',
                                        ['or', ['<=', m, 0], ['u>', m, -4096]],
                                        [progn, ['tc-store', 'is-major', 0], ['call-void', "rt_gc_oom"], [ret]]
                                    ],
                                    ['set!', to_s, m],
                                    ['set!', to_e, ['+', m, nsz]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[to_slot, i64, ['+', tc, 56]]],
                            [store, i64, ['i64->ptr', to_slot], 0, to_s],
                            [
                                'let',
                                [[new_hp, i64, [load, i64, ['i64->ptr', to_slot], 0]]],
                                ['tc-store', 'nursery-start', to_s],
                                ['tc-store', 'nursery-end', to_e],
                                ['tc-store', 'nursery-size', ['-', to_e, to_s]],
                                ['tc-store', 'old-alt-start', ns],
                                ['tc-store', 'old-alt-end', ne],
                                ['tc-store', 'old-bump', 0],
                                ['tc-store', 'remset-count', 0],
                                ['tc-store', 'gc-minor-cnt', ['+', ['tc-load', 'gc-minor-cnt'], 1]],
                                ['tc-store', 'gc-bytes-live', ['-', new_hp, to_s]],
                                ['hp-set', new_hp],
                                ['hl-set', to_e],
                                [
                                    'if',
                                    ['==', ['tc-load', sandbox], 2],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 368]], 0, to_e],
                                        [store, i64, ['i64->ptr', ['+', tc, 408]], 0, new_hp],
                                        [store, i64, ['i64->ptr', ['+', tc, 416]], 0, new_hp]
                                    ]
                                ],
                                ['call-void', "rt_w1s_sync_arenas", tc, new_hp],
                                [ret]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    ['and', ['==', maj_req, 0], ['!=', ns, 0], ['!=', os, 0], ['u<=', ['+', ob, used_n], oe]],
                    [
                        'let',
                        [
                            [to_slot, i64, ['+', tc, 56]],
                            [scan_s, i64, ob],
                            [nsz_cur, i64, ['if', ['u>', ne, ns], ['-', ne, ns], 0]]
                        ],
                        ['if', ['==', ob, os], ['call-void', "rt_w1s_thp_hint_heap", os, ['-', oe, os]]],
                        ['call-void', "rt_w1s_gc_scan_all_roots_minor", tc, ns, nsz_cur, to_slot],
                        [
                            'let',
                            [
                                [
                                    new_ob,
                                    i64,
                                    [call, "rt_w1s_gc_scan_minor_loop", scan_s, [load, i64, ['i64->ptr', to_slot], 0], ns, nsz_cur]
                                ]
                            ],
                            [store, i64, ['i64->ptr', to_slot], 0, new_ob],
                            ['call-void', "rt_w1s_gc_sweep_syms_2gen", tc, ns, ne, 0, 0, 0],
                            ['call-void', "rt_w1s_fut_weak_sweep", tc, ns, ne, os, oe, 0],
                            ['tc-store', 'remset-count', 0],
                            ['tc-store', 'gc-minor-cnt', ['+', ['tc-load', 'gc-minor-cnt'], 1]],
                            ['tc-store', 'gc-bytes-live', ['-', new_ob, os]],
                            [
                                'if',
                                ['and', ['!=', alt_s, 0], ['==', ['and', alt_s, 1], 0], ['!=', alt_s, os], ['u>', alt_e, alt_s]],
                                [
                                    progn,
                                    [
                                        'if',
                                        ['u>', ['-', alt_e, alt_s], nsz],
                                        [
                                            progn,
                                            ['call-void', "rt_w1s_nursery_unmap", ns, ne],
                                            ['set!', ns, alt_s],
                                            ['set!', ne, alt_e],
                                            ['tc-store', 'nursery-start', alt_s],
                                            ['tc-store', 'nursery-end', alt_e],
                                            ['tc-store', 'nursery-size', ['-', alt_e, alt_s]]
                                        ],
                                        ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]]
                                    ],
                                    ['tc-store', 'old-alt-start', 0],
                                    ['tc-store', 'old-alt-end', 0]
                                ]
                            ],
                            ['set!', ne, [call, "rt_w1s_nursery_soft_end", ns, ne]],
                            ['tc-store', 'nursery-end', ne],
                            ['hp-set', ns],
                            ['hl-set', ne],
                            [
                                'if',
                                ['==', ['tc-load', sandbox], 2],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 368]], 0, ne],
                                    [store, i64, ['i64->ptr', ['+', tc, 408]], 0, ns],
                                    [store, i64, ['i64->ptr', ['+', tc, 416]], 0, ns]
                                ]
                            ],
                            ['call-void', "rt_w1s_sync_arenas", tc, ns],
                            [ret]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [old_used, i64, ['if', ['u>=', ob, os], ['-', ob, os], 0]],
                        [extra_need, i64, ['if', ['>', maj_req, 1], maj_req, 0]],
                        [need0, i64, ['+', ['+', ['+', old_used, used_n], extra_need], 4096]],
                        [room, i64, [call, "rt_w1s_req_room", extra_need]],
                        [need, i64, ['if', ['u>', room, need0], room, need0]],
                        [semi0, i64, ['tc-load', 'semi-size']],
                        [new_sz, i64, ['if', ['u<', ['+', semi0, nsz], 65536], 65536, ['+', semi0, nsz]]],
                        [ring_keep, i64, ['and', alt_s, 1]],
                        [ring_use, i64, 0],
                        [new_old, i64, 0]
                    ],
                    [
                        while,
                        ['u<', new_sz, need],
                        [
                            'if',
                            ['u>=', new_sz, 4294967296],
                            [progn, ['tc-store', 'is-major', 0], ['call-void', "rt_gc_oom"], [ret]]
                        ],
                        ['set!', new_sz, [shl, new_sz, 1]]
                    ],
                    [
                        'if',
                        ['!=', ring_keep, 0],
                        [
                            'if',
                            ['u<=', new_sz, 1073741824],
                            [progn, ['set!', new_old, ['and', alt_s, -2]], ['set!', ring_use, 1]],
                            [
                                progn,
                                ['call-void', "rt_w1s_ring_leave", os, oe],
                                ['set!', ring_keep, 0],
                                ['set!', alt_s, 0],
                                ['set!', alt_e, 0]
                            ]
                        ]
                    ],
                    [
                        'if',
                        [
                            'and',
                            ['==', new_old, 0],
                            ['==', alt_s, 0],
                            ['u<=', new_sz, 1073741824],
                            ['!=', [call, "rt_w1s_ring_ok", ns], 0]
                        ],
                        [
                            'let',
                            [[rm, i64, [sys, mmap, 0, 1073741824, 3, 16418, -1, 0]]],
                            [
                                'if',
                                ['and', ['>', rm, 0], ['u<=', rm, -4096]],
                                [progn, ['set!', new_old, rm], ['set!', ring_use, 1]]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['==', new_old, 0],
                        [
                            progn,
                            ['set!', new_old, [sys, mmap, 0, new_sz, 3, 34, -1, 0]],
                            [
                                'if',
                                ['or', ['<=', new_old, 0], ['u>', new_old, -4096]],
                                [
                                    'let',
                                    [
                                        [
                                            min_sz,
                                            i64,
                                            [
                                                'if',
                                                ['==', ['arch-id'], 1],
                                                ['and', ['+', need0, 16383], -16384],
                                                ['and', ['+', need0, 4095], -4096]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['u<', min_sz, new_sz],
                                        [progn, ['set!', new_sz, min_sz], ['set!', new_old, [sys, mmap, 0, new_sz, 3, 34, -1, 0]]]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['or', ['<=', new_old, 0], ['u>', new_old, -4096]],
                                [progn, ['tc-store', 'is-major', 0], ['call-void', "rt_gc_oom"], [ret]]
                            ]
                        ]
                    ],
                    ['call-void', "rt_w1s_thp_hint_heap", new_old, new_sz],
                    [
                        progn,
                        [
                            'let*',
                            [
                                [tmp_slot, ptr, [alloca, 8]],
                                [to_slot, i64, ['ptr->i64', tmp_slot]],
                                [nsz_cur, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                                [osz_cur, i64, ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]]
                            ],
                            [store, i64, tmp_slot, 0, new_old],
                            ['call-void', "rt_w1s_gc_scan_all_roots", tc, ns, ne, os, oe, to_slot, 1, 0],
                            [
                                'let*',
                                [
                                    [to_p0, i64, [load, i64, tmp_slot, 0]],
                                    [
                                        final_to,
                                        i64,
                                        [
                                            'if',
                                            ['==', [load, i64, ['i64->ptr', ['+', tc, 69648]], 0], 0],
                                            [call, "rt_w1s_gc_scan_major_loop", new_old, to_p0, ns, nsz_cur, os, osz_cur],
                                            [call, "rt_w1s_gc_scan_major_loop_sbin", new_old, to_p0, ns, nsz_cur, os, osz_cur]
                                        ]
                                    ]
                                ],
                                ['call-void', "rt_w1s_gc_sweep_syms_2gen", tc, ns, ne, os, oe, 1],
                                ['call-void', "rt_w1s_fut_weak_sweep", tc, ns, ne, os, oe, 1],
                                ['call-void', "rt_w1s_sbin_sweep", tc],
                                [
                                    'if',
                                    ['and', ['!=', os, 0], ['u>', oe, os], ['==', ring_keep, 0]],
                                    ['sys-void', munmap, os, ['-', oe, os]]
                                ],
                                ['tc-store', 'old-start', new_old],
                                ['tc-store', 'old-end', ['+', new_old, new_sz]],
                                ['tc-store', 'old-bump', final_to],
                                [
                                    'let*',
                                    [
                                        [live_o, i64, ['-', final_to, new_old]],
                                        [s_need, i64, [shl, live_o, 1]],
                                        [s_cur, i64, ['if', ['==', semi0, 0], new_sz, semi0]]
                                    ],
                                    [while, ['u<=', s_cur, s_need], ['set!', s_cur, [shl, s_cur, 1]]],
                                    ['tc-store', 'semi-size', s_cur],
                                    ['tc-store', 'gc-bytes-live', live_o]
                                ],
                                ['tc-store', 'remset-count', 0],
                                ['tc-store', 'gc-major-cnt', ['+', ['tc-load', 'gc-major-cnt'], 1]],
                                [
                                    'if',
                                    ['and', ['!=', alt_s, 0], ['==', ring_keep, 0], ['!=', alt_s, os], ['u>', alt_e, alt_s]],
                                    [
                                        'if',
                                        ['and', ['!=', ns, 0], ['u>', ['-', alt_e, alt_s], nsz]],
                                        [
                                            progn,
                                            ['call-void', "rt_w1s_nursery_unmap", ns, ne],
                                            ['set!', ns, alt_s],
                                            ['set!', ne, alt_e],
                                            ['tc-store', 'nursery-start', alt_s],
                                            ['tc-store', 'nursery-end', alt_e],
                                            ['tc-store', 'nursery-size', ['-', alt_e, alt_s]]
                                        ],
                                        ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]]
                                    ]
                                ],
                                ['tc-store', 'old-alt-start', 0],
                                ['tc-store', 'old-alt-end', 0],
                                [
                                    'if',
                                    ['!=', ns, 0],
                                    [
                                        progn,
                                        ['set!', ne, [call, "rt_w1s_nursery_soft_end", ns, ne]],
                                        ['tc-store', 'nursery-end', ne],
                                        ['hp-set', ns],
                                        ['hl-set', ne],
                                        [
                                            'if',
                                            ['==', ['tc-load', sandbox], 2],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', tc, 368]], 0, ne],
                                                [store, i64, ['i64->ptr', ['+', tc, 408]], 0, ns],
                                                [store, i64, ['i64->ptr', ['+', tc, 416]], 0, ns]
                                            ]
                                        ],
                                        ['call-void', "rt_w1s_sync_arenas", tc, ns]
                                    ]
                                ],
                                [
                                    'let',
                                    [[ysz, i64, ['if', ['!=', ns, 0], ['-', ne, ns], 0]]],
                                    [
                                        'if',
                                        ['==', ring_use, 0],
                                        ['call-void', "rt_w1s_old_trim", new_old, new_sz, ['-', final_to, new_old], extra_need, ysz],
                                        [
                                            progn,
                                            [
                                                'tc-store',
                                                'old-end',
                                                ['+', new_old, [call, "rt_w1s_old_keep", new_sz, ['-', final_to, new_old], extra_need, ysz]]
                                            ],
                                            [
                                                'if',
                                                ['!=', ring_keep, 0],
                                                [
                                                    progn,
                                                    ['tc-store', 'old-alt-start', ['or', os, 1]],
                                                    ['tc-store', 'old-alt-end', ['+', os, 1073741824]]
                                                ],
                                                [
                                                    'let',
                                                    [[rm2, i64, [sys, mmap, 0, 1073741824, 3, 16418, -1, 0]]],
                                                    [
                                                        'if',
                                                        ['and', ['>', rm2, 0], ['u<=', rm2, -4096]],
                                                        [
                                                            progn,
                                                            ['tc-store', 'old-alt-start', ['or', rm2, 1]],
                                                            ['tc-store', 'old-alt-end', ['+', rm2, 1073741824]]
                                                        ],
                                                        [
                                                            'let*',
                                                            [
                                                                [oe0, i64, ['tc-load', 'old-end']],
                                                                [
                                                                    te,
                                                                    i64,
                                                                    [
                                                                        '+',
                                                                        new_old,
                                                                        [
                                                                            'if',
                                                                            ['==', ['arch-id'], 1],
                                                                            ['and', ['+', ['-', oe0, new_old], 16383], -16384],
                                                                            ['and', ['+', ['-', oe0, new_old], 4095], -4096]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                'if',
                                                                ['u<', te, ['+', new_old, 1073741824]],
                                                                ['sys-void', munmap, te, ['-', ['+', new_old, 1073741824], te]]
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
            "rt_w1s_req_room",
            [[req, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', req, 0], [ret, 0]],
            [
                'let',
                [[r4, i64, [shl, req, 2]]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['+', ['tc-load', base], 320]], 0], 2],
                    [
                        'let',
                        [[cap, i64, ['+', req, [load, i64, ['i64->ptr', ['+', ['tc-load', base], 336]], 0]]]],
                        [ret, ['if', ['u<', cap, r4], cap, r4]]
                    ]
                ],
                [ret, r4]
            ]
        ],
        [
            routine,
            "rt_w1s_old_keep",
            [[new_sz, i64], [live_o, i64], [req, i64], [young, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [nsz, i64, ['tc-load', 'nursery-size']],
                    [yz, i64, ['if', ['u>', young, nsz], young, nsz]],
                    [live_k, i64, ['if', ['==', ['tc-load', sandbox], 2], live_o, [shl, live_o, 1]]],
                    [k0, i64, ['+', ['+', live_k, [call, "rt_w1s_req_room", req]], 4096]],
                    [semi, i64, ['tc-load', 'semi-size']],
                    [k1, i64, ['+', ['if', ['u>', semi, k0], semi, k0], yz]],
                    [
                        keep,
                        i64,
                        ['if', ['==', ['arch-id'], 1], ['and', ['+', k1, 16383], -16384], ['and', ['+', k1, 4095], -4096]]
                    ]
                ],
                [ret, ['if', ['u<', keep, new_sz], keep, new_sz]]
            ]
        ],
        [
            routine,
            "rt_w1s_old_trim",
            [[new_old, i64], [new_sz, i64], [live_o, i64], [req, i64], [young, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[keep, i64, [call, "rt_w1s_old_keep", new_sz, live_o, req, young]]],
                [
                    'if',
                    ['u<', keep, new_sz],
                    [
                        progn,
                        ['sys-void', munmap, ['+', new_old, keep], ['-', new_sz, keep]],
                        ['tc-store', 'old-end', ['+', new_old, keep]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_ring_ok",
            [[ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['or', ['==', ns, 0], ['!=', ['tc-load', 'non-main'], 0]], [ret, 0]],
            [
                'let',
                [[rb, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0]]],
                [ret, ['if', ['and', ['!=', rb, 0], ['==', rb, ns]], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_w1s_ring_leave",
            [[os, i64], [oe, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [rs, i64, ['tc-load', 'old-alt-start']],
                    [sb, i64, ['and', rs, -2]],
                    [rr, i64, ['-', ['tc-load', 'old-alt-end'], sb]]
                ],
                ['if', ['==', ['and', rs, 1], 0], [ret]],
                ['tc-store', 'old-alt-start', 0],
                ['tc-store', 'old-alt-end', 0],
                ['sys-void', munmap, sb, rr],
                [
                    'if',
                    ['!=', os, 0],
                    [
                        'let',
                        [
                            [
                                te,
                                i64,
                                [
                                    '+',
                                    os,
                                    [
                                        'if',
                                        ['==', ['arch-id'], 1],
                                        ['and', ['+', ['-', oe, os], 16383], -16384],
                                        ['and', ['+', ['-', oe, os], 4095], -4096]
                                    ]
                                ]
                            ]
                        ],
                        ['if', ['u<', te, ['+', os, rr]], ['sys-void', munmap, te, ['-', ['+', os, rr], te]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_gc_grow_for",
            [[nbytes, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [cur_s, i64, ['tc-load', 'nursery-start']],
                    [cur_e, i64, ['tc-load', 'nursery-end']],
                    [cur_hp, i64, ['hp-get']],
                    [live, i64, ['if', ['and', ['!=', cur_s, 0], ['u>=', cur_hp, cur_s]], ['-', cur_hp, cur_s], 0]],
                    [need, i64, ['+', live, nbytes]],
                    [cur_sz, i64, ['if', ['and', ['!=', cur_s, 0], ['u>', cur_e, cur_s]], ['-', cur_e, cur_s], 65536]],
                    [new_sz, i64, ['if', ['u<', cur_sz, 65536], 65536, cur_sz]]
                ],
                [
                    while,
                    ['u<', new_sz, need],
                    ['if', ['u>=', new_sz, 2147483648], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                    ['set!', new_sz, [shl, new_sz, 1]]
                ],
                [
                    'if',
                    ['!=', ['and', ['tc-load', 'old-alt-start'], 1], 0],
                    ['call-void', "rt_w1s_ring_leave", ['tc-load', 'old-start'], ['tc-load', 'old-end']]
                ],
                [
                    'let',
                    [
                        [alt_s, i64, ['tc-load', 'old-alt-start']],
                        [alt_e, i64, ['tc-load', 'old-alt-end']],
                        [os, i64, ['tc-load', 'old-start']]
                    ],
                    [
                        'if',
                        ['and', ['!=', alt_s, 0], ['u>', alt_e, alt_s], ['!=', alt_s, os]],
                        [
                            progn,
                            ['sys-void', munmap, alt_s, ['-', alt_e, alt_s]],
                            ['tc-store', 'old-alt-start', 0],
                            ['tc-store', 'old-alt-end', 0]
                        ]
                    ]
                ],
                [
                    'let',
                    [[m, i64, [sys, mmap, 0, new_sz, 3, 34, -1, 0]]],
                    ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [progn, ['call-void', "rt_gc_oom"], [ret]]],
                    [
                        'if',
                        ['==', cur_s, 0],
                        [
                            progn,
                            ['tc-store', 'nursery-start', m],
                            ['tc-store', 'nursery-end', ['+', m, new_sz]],
                            ['tc-store', 'nursery-size', new_sz],
                            ['hp-set', m],
                            ['hl-set', ['+', m, new_sz]],
                            [
                                'if',
                                ['==', ['tc-load', sandbox], 2],
                                [
                                    'let',
                                    [[tc, i64, ['tc-load', base]]],
                                    [store, i64, ['i64->ptr', ['+', tc, 368]], 0, ['+', m, new_sz]],
                                    [store, i64, ['i64->ptr', ['+', tc, 408]], 0, m],
                                    [store, i64, ['i64->ptr', ['+', tc, 416]], 0, m]
                                ]
                            ]
                        ],
                        [
                            progn,
                            ['tc-store', 'old-alt-start', m],
                            ['tc-store', 'old-alt-end', ['+', m, new_sz]],
                            ['call-void', "rt_gc_entry"]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_perm_alloc",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['u>', nbytes, 536870912], [progn, ['call-void', "rt_prim_oob"], [ret, 0]]],
            [
                'let',
                [
                    [sz, i64, ['if', ['<=', nbytes, 0], 8, ['and', ['+', nbytes, 7], -8]]],
                    [lp, ptr, ['i64->ptr', ['sym-addr', "rt_perm_lock"]]],
                    [lkp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                    ['spin-hint']
                ],
                [store, i64, lkp, 0, ['or', [load, i64, lkp, 0], 1]],
                [
                    'let*',
                    [
                        [pp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]]],
                        [pe_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_end"]]],
                        [p, i64, [load, i64, pp_addr, 0]],
                        [pend, i64, [load, i64, pe_addr, 0]]
                    ],
                    [
                        'if',
                        ['u>', ['+', p, sz], pend],
                        [
                            'let*',
                            [
                                [need, i64, ['+', sz, 16]],
                                [chunk, i64, ['if', ['u<', need, 8388608], 8388608, ['and', ['+', need, 4095], -4096]]],
                                [m, i64, [sys, mmap, 0, chunk, 3, 34, -1, 0]]
                            ],
                            [
                                'if',
                                ['or', ['<=', m, 0], ['u>', m, -4096]],
                                [
                                    progn,
                                    [store, i64, lkp, 0, ['and', [load, i64, lkp, 0], -2]],
                                    ['store-rel', i64, lp, 0, 0],
                                    ['call-void', "rt_gc_oom"],
                                    [ret, 0]
                                ]
                            ],
                            [
                                impl,
                                [static, ['set!', p, m], ['set!', pend, ['+', m, chunk]], [store, i64, pe_addr, 0, pend]],
                                [
                                    portable,
                                    [
                                        'let',
                                        [[hp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]]]],
                                        [store, i64, ['i64->ptr', m], 0, [load, i64, hp_addr, 0]],
                                        [store, i64, ['i64->ptr', m], 8, chunk],
                                        [store, i64, hp_addr, 0, m]
                                    ],
                                    ['set!', p, ['+', m, 16]],
                                    ['set!', pend, ['+', m, chunk]],
                                    [store, i64, pe_addr, 0, pend]
                                ]
                            ]
                        ]
                    ],
                    [store, i64, pp_addr, 0, ['+', p, sz]],
                    [store, i64, lkp, 0, ['and', [load, i64, lkp, 0], -2]],
                    ['store-rel', i64, lp, 0, 0],
                    [ret, p]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_perm_alloc_grow_try_nolock",
            [[nbytes, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            ['if', ['u>', nbytes, 536870912], [ret, 0, 1]],
            [
                'let*',
                [
                    [sz, i64, ['if', ['<=', nbytes, 0], 8, ['and', ['+', nbytes, 7], -8]]],
                    [need, i64, ['+', sz, 16]],
                    [chunk, i64, ['if', ['u<', need, 8388608], 8388608, ['and', ['+', need, 4095], -4096]]],
                    [m, i64, [sys, mmap, 0, chunk, 3, 34, -1, 0]]
                ],
                ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0, 2]],
                [
                    impl,
                    [
                        static,
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_end"]], 0, ['+', m, chunk]],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]], 0, ['+', m, sz]],
                        [ret, m, 0]
                    ],
                    [
                        portable,
                        [
                            'let',
                            [[hp_addr, ptr, ['i64->ptr', ['sym-addr', "rt_perm_chunk_head"]]]],
                            [store, i64, ['i64->ptr', m], 0, [load, i64, hp_addr, 0]],
                            [store, i64, ['i64->ptr', m], 8, chunk],
                            [store, i64, hp_addr, 0, m]
                        ],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_end"]], 0, ['+', m, chunk]],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_perm_ptr"]], 0, ['+', ['+', m, 16], sz]],
                        [ret, ['+', m, 16], 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_perm_alloc_grow_nolock",
            [[nbytes, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[p, i64], [err, i64]],
                [call, "rt_w1s_perm_alloc_grow_try_nolock", nbytes],
                ['if', ['==', err, 0], [ret, p]],
                [
                    'let',
                    [[lkp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]],
                    [store, i64, lkp, 0, ['and', [load, i64, lkp, 0], -2]],
                    ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_perm_lock"]], 0, 0],
                    ['if', ['==', err, 1], ['call-void', "rt_prim_oob"], ['call-void', "rt_gc_oom"]],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_freeze_copy_nolock",
            [[v, i64], [ns, i64], [nsz, i64], [os, i64], [osz, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            [
                'let',
                [[tg, i64, ['and', v, 7]]],
                ['if', ['u>=', ['-', tg, 1], 6], [ret, v, 0]],
                [
                    'let',
                    [[obj, i64, ['-', v, tg]]],
                    [
                        'if',
                        ['not', ['or', ['u<', ['-', obj, ns], nsz], ['u<', ['-', obj, os], osz]]],
                        [
                            progn,
                            [
                                'if',
                                ['and', ['==', tg, 2], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 144]],
                                [xadd, i64, ['i64->ptr', ['-', obj, 16]], 8, 1]
                            ],
                            [ret, v, 0]
                        ]
                    ],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                        ['if', ['!=', ['and', hdr, 1], 0], [ret, ['or', ['-', hdr, 1], tg], 0]],
                        [
                            'let*',
                            [
                                [sub, i64, ['and', hdr, 248]],
                                [totb, i64, [shr, hdr, 8]],
                                [sz, i64, ['if', ['<=', totb, 0], 8, ['and', ['+', totb, 7], -8]]],
                                [pp_i, i64, ['sym-addr', "rt_perm_ptr"]],
                                [pe_i, i64, ['sym-addr', "rt_perm_end"]],
                                [p0, i64, [load, i64, ['i64->ptr', pp_i], 0]],
                                [pend, i64, [load, i64, ['i64->ptr', pe_i], 0]],
                                [dst, i64, 0]
                            ],
                            [
                                'if',
                                ['u<=', sz, ['-', pend, p0]],
                                [progn, [store, i64, ['i64->ptr', pp_i], 0, ['+', p0, sz]], ['set!', dst, p0]],
                                [
                                    'let-mv',
                                    [[gdst, i64], [gerr, i64]],
                                    [call, "rt_w1s_perm_alloc_grow_try_nolock", sz],
                                    ['if', ['!=', gerr, 0], [ret, v, gerr]],
                                    ['set!', dst, gdst]
                                ]
                            ],
                            [
                                'let',
                                [[dp, ptr, ['i64->ptr', dst]], [op, ptr, ['i64->ptr', obj]]],
                                [store, i64, dp, 0, hdr],
                                [
                                    'if',
                                    ['==', totb, 24],
                                    [vstore, [vec, i8, 16], dp, 8, [vload, [vec, i8, 16], op, 8]],
                                    [
                                        'if',
                                        ['==', totb, 16],
                                        [store, i64, dp, 8, [load, i64, op, 8]],
                                        [
                                            'if',
                                            ['==', totb, 32],
                                            [
                                                progn,
                                                [store, i64, dp, 8, [load, i64, op, 8]],
                                                [vstore, [vec, i8, 16], dp, 16, [vload, [vec, i8, 16], op, 16]]
                                            ],
                                            [
                                                'if',
                                                ['==', totb, 40],
                                                [
                                                    progn,
                                                    [vstore, [vec, i8, 16], dp, 8, [vload, [vec, i8, 16], op, 8]],
                                                    [vstore, [vec, i8, 16], dp, 24, [vload, [vec, i8, 16], op, 24]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', totb, 48],
                                                    [
                                                        progn,
                                                        [vstore, [vec, i8, 16], dp, 8, [vload, [vec, i8, 16], op, 8]],
                                                        [vstore, [vec, i8, 16], dp, 24, [vload, [vec, i8, 16], op, 24]],
                                                        [store, i64, dp, 40, [load, i64, op, 40]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['u>=', totb, 56],
                                                        [
                                                            'let',
                                                            [[off, i64, ['-', totb, 16]]],
                                                            [
                                                                while,
                                                                ['>=', off, 8],
                                                                [vstore, [vec, i8, 16], dp, off, [vload, [vec, i8, 16], op, off]],
                                                                ['set!', off, ['-', off, 16]]
                                                            ],
                                                            [vstore, [vec, i8, 16], dp, 8, [vload, [vec, i8, 16], op, 8]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [store, i64, op, 0, ['or', dst, 1]]
                            ],
                            ['if', ['!=', ['and', [shr, 577282106, [shr, sub, 3]], 1], 0], [ret, ['or', dst, tg], dst]],
                            [ret, ['or', dst, tg], 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_freeze_wl_grow",
            [[wl_ptr, i64], [wl_cap, i64], [wl_len, i64], [wl_is_mmap, i64]],
            '->',
            [i64, i64],
            [attrs, noguard],
            ['if', ['u>=', wl_cap, 67108864], [ret, 0, 0]],
            [
                'let*',
                [
                    [ncap, i64, ['if', ['==', wl_is_mmap, 0], 1024, [shl, wl_cap, 1]]],
                    [nbytes, i64, [shl, ncap, 3]],
                    [m, i64, [sys, mmap, 0, nbytes, 3, 34, -1, 0]]
                ],
                ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, 0, 0]],
                [memcpy, ['i64->ptr', m], ['i64->ptr', wl_ptr], [shl, wl_len, 3]],
                ['if', ['!=', wl_is_mmap, 0], ['sys-void', munmap, wl_ptr, [shl, wl_cap, 3]]],
                [ret, m, ncap]
            ]
        ],
        [
            routine,
            "rt_w1s_freeze_val_nolock",
            [[v, i64], [depth, i64], [ns, i64], [nsz, i64], [os, i64], [osz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let-mv',
                [[root_v, i64], [root_st, i64]],
                [call, "rt_w1s_freeze_copy_nolock", v, ns, nsz, os, osz],
                ['if', ['==', root_st, 0], [ret, root_v]],
                [
                    'if',
                    ['u<=', root_st, 2],
                    [
                        'let',
                        [[lkp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]],
                        [store, i64, lkp, 0, ['and', [load, i64, lkp, 0], -2]],
                        ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_perm_lock"]], 0, 0],
                        ['if', ['==', root_st, 1], ['call-void', "rt_prim_oob"], ['call-void', "rt_gc_oom"]],
                        [ret, v]
                    ]
                ],
                [
                    'let',
                    [
                        [wl_ptr, i64, ['ptr->i64', [alloca, 1024]]],
                        [wl_cap, i64, 128],
                        [wl_len, i64, 0],
                        [wl_mmap, i64, 0],
                        [cur, i64, root_st],
                        [err, i64, 0]
                    ],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let*',
                            [
                                [hdr, i64, [load, i64, ['i64->ptr', cur], 0]],
                                [sub, i64, ['and', hdr, 248]],
                                [totb, i64, [shr, hdr, 8]],
                                [sb, i64, 0],
                                [se, i64, 0]
                            ],
                            [
                                'if',
                                ['==', sub, 8],
                                [progn, ['set!', sb, ['+', cur, 8]], ['set!', se, ['+', cur, 24]]],
                                [
                                    'if',
                                    ['==', sub, 232],
                                    [progn, ['set!', sb, ['+', cur, 16]], ['set!', se, ['+', cur, totb]]],
                                    [
                                        'if',
                                        ['==', sub, 104],
                                        [
                                            'let',
                                            [[n, i64, [load, i64, ['i64->ptr', cur], 8]]],
                                            ['set!', sb, ['+', cur, 16]],
                                            ['set!', se, ['+', ['+', cur, 16], [shl, n, 3]]]
                                        ],
                                        [
                                            'if',
                                            ['==', sub, 32],
                                            [progn, ['set!', sb, ['+', cur, 32]], ['set!', se, ['+', cur, totb]]],
                                            [
                                                'if',
                                                ['==', sub, 168],
                                                [progn, ['set!', sb, ['+', cur, 16]], ['set!', se, ['+', cur, 24]]],
                                                [
                                                    'if',
                                                    ['!=', ['and', [shr, 38305832, [shr, sub, 3]], 1], 0],
                                                    [progn, ['set!', sb, ['+', cur, 8]], ['set!', se, ['+', cur, 16]]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[next_cur, i64, 0]],
                                [
                                    while,
                                    ['u<', sb, se],
                                    [
                                        'let*',
                                        [[ev, i64, [load, i64, ['i64->ptr', sb], 0]], [etg, i64, ['and', ev, 7]]],
                                        [
                                            'if',
                                            ['u<', ['-', etg, 1], 6],
                                            [
                                                'let-mv',
                                                [[fev, i64], [est, i64]],
                                                [call, "rt_w1s_freeze_copy_nolock", ev, ns, nsz, os, osz],
                                                ['if', ['and', ['!=', est, 0], ['u<=', est, 2]], [progn, ['set!', err, est], [break]]],
                                                ['if', ['!=', fev, ev], [store, i64, ['i64->ptr', sb], 0, fev]],
                                                [
                                                    'if',
                                                    ['!=', est, 0],
                                                    [
                                                        'if',
                                                        ['==', next_cur, 0],
                                                        ['set!', next_cur, est],
                                                        [
                                                            progn,
                                                            [
                                                                'if',
                                                                ['>=', wl_len, wl_cap],
                                                                [
                                                                    'let-mv',
                                                                    [[np, i64], [nc, i64]],
                                                                    [call, "rt_w1s_freeze_wl_grow", wl_ptr, wl_cap, wl_len, wl_mmap],
                                                                    ['if', ['==', np, 0], [progn, ['set!', err, 2], [break]]],
                                                                    ['set!', wl_ptr, np],
                                                                    ['set!', wl_cap, nc],
                                                                    ['set!', wl_mmap, 1]
                                                                ]
                                                            ],
                                                            [storex, i64, ['i64->ptr', wl_ptr], wl_len, 8, 0, est],
                                                            ['set!', wl_len, ['+', wl_len, 1]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', sb, ['+', sb, 8]]
                                ],
                                ['if', ['!=', err, 0], [break]],
                                [
                                    'if',
                                    ['!=', next_cur, 0],
                                    ['set!', cur, next_cur],
                                    [
                                        'if',
                                        ['>', wl_len, 0],
                                        [
                                            progn,
                                            ['set!', wl_len, ['-', wl_len, 1]],
                                            ['set!', cur, [loadx, i64, ['i64->ptr', wl_ptr], wl_len, 8, 0]]
                                        ],
                                        [break]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['!=', wl_mmap, 0], ['sys-void', munmap, wl_ptr, [shl, wl_cap, 3]]],
                    [
                        'if',
                        ['!=', err, 0],
                        [
                            'let',
                            [[lkp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]],
                            [store, i64, lkp, 0, ['and', [load, i64, lkp, 0], -2]],
                            ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_perm_lock"]], 0, 0],
                            ['if', ['==', err, 1], ['call-void', "rt_prim_oob"], ['call-void', "rt_gc_oom"]]
                        ]
                    ],
                    [ret, root_v]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_freeze_val",
            [[v, i64]],
            '->',
            [i64],
            [
                'let',
                [[tg, i64, ['and', v, 7]]],
                ['if', ['or', ['==', tg, 0], ['==', v, 7]], [ret, v]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', v, tg]],
                        [ns, i64, ['tc-load', 'nursery-start']],
                        [ne, i64, ['tc-load', 'nursery-end']],
                        [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                        [os, i64, ['tc-load', 'old-start']],
                        [oe, i64, ['tc-load', 'old-end']],
                        [osz, i64, ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]]
                    ],
                    [
                        'if',
                        ['not', ['or', ['u<', ['-', obj, ns], nsz], ['u<', ['-', obj, os], osz]]],
                        [
                            progn,
                            [
                                'if',
                                ['and', ['==', tg, 2], ['==', ['and', [load, i64, ['i64->ptr', obj], 0], 248], 144]],
                                [xadd, i64, ['i64->ptr', ['-', obj, 16]], 8, 1]
                            ],
                            [ret, v]
                        ]
                    ],
                    [
                        'let',
                        [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                        ['if', ['!=', ['and', hdr, 1], 0], [ret, ['or', ['-', hdr, 1], tg]]]
                    ],
                    [
                        'let',
                        [[lp_i, i64, ['sym-addr', "rt_perm_lock"]], [lkp_i, i64, ['+', ['tc-load', base], 432]]],
                        [
                            while,
                            ['==', 1, 1],
                            ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ['i64->ptr', lp_i], 0, 0, 1], ['if', ok, [break]]],
                            ['spin-hint']
                        ],
                        [store, i64, ['i64->ptr', lkp_i], 0, ['or', [load, i64, ['i64->ptr', lkp_i], 0], 1]],
                        [
                            'let',
                            [[res, i64, [call, "rt_w1s_freeze_val_nolock", v, 0, ns, nsz, os, osz]]],
                            [store, i64, ['i64->ptr', lkp_i], 0, ['and', [load, i64, ['i64->ptr', lkp_i], 0], -2]],
                            ['store-rel', i64, ['i64->ptr', lp_i], 0, 0],
                            [ret, res]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fwd_range",
            [[s, i64], [e, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                    [os, i64, ['tc-load', 'old-start']],
                    [oe, i64, ['tc-load', 'old-end']],
                    [osz, i64, ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]],
                    [cur, i64, s]
                ],
                [
                    while,
                    ['u<', cur, e],
                    [
                        'let*',
                        [[v, i64, [load, i64, ['i64->ptr', cur], 0]], [tg, i64, ['and', v, 7]]],
                        [
                            'if',
                            ['and', ['!=', tg, 0], ['!=', v, 7]],
                            [
                                'let',
                                [[obj, i64, ['-', v, tg]]],
                                [
                                    'if',
                                    ['or', ['u<', ['-', obj, ns], nsz], ['u<', ['-', obj, os], osz]],
                                    [
                                        'let',
                                        [[hdr, i64, [load, i64, ['i64->ptr', obj], 0]]],
                                        ['if', ['!=', ['and', hdr, 1], 0], [store, i64, ['i64->ptr', cur], 0, ['or', ['-', hdr, 1], tg]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, ['+', cur, 8]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fwd_all_roots",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[tc, i64, ['tc-load', base]], [cur_fp, i64, ['fp-get']]],
                [
                    while,
                    ['and', ['!=', cur_fp, 0], ['==', ['and', cur_fp, 7], 0]],
                    [
                        'let',
                        [[nslots, i64, [load, i64, ['i64->ptr', ['-', cur_fp, 8]], 0]]],
                        [
                            'if',
                            ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                            ['call-void', "rt_w1s_fwd_range", ['-', cur_fp, ['*', ['+', nslots, 1], 8]], ['-', cur_fp, 8]]
                        ]
                    ],
                    ['set!', cur_fp, [load, i64, ['i64->ptr', cur_fp], 0]]
                ],
                [
                    'let',
                    [[seg, i64, ['tc-load', 'ffi-saved-fp']]],
                    [
                        while,
                        ['and', ['!=', seg, 0], ['==', ['and', seg, 7], 0]],
                        [
                            'let',
                            [[sfp, i64, [load, i64, ['i64->ptr', seg], 8]]],
                            [
                                while,
                                ['and', ['!=', sfp, 0], ['==', ['and', sfp, 7], 0]],
                                [
                                    'let',
                                    [[nslots, i64, [load, i64, ['i64->ptr', ['-', sfp, 8]], 0]]],
                                    [
                                        'if',
                                        ['and', ['>', nslots, 0], ['<', nslots, 65536]],
                                        ['call-void', "rt_w1s_fwd_range", ['-', sfp, ['*', ['+', nslots, 1], 8]], ['-', sfp, 8]]
                                    ]
                                ],
                                ['set!', sfp, [load, i64, ['i64->ptr', sfp], 0]]
                            ]
                        ],
                        ['set!', seg, [load, i64, ['i64->ptr', seg], 0]]
                    ]
                ],
                ['call-void', "rt_w1s_fwd_range", ['+', tc, 232], ['+', tc, 264]],
                ['call-void', "rt_w1s_fwd_range", ['+', tc, 65480], ['+', tc, 65488]],
                ['call-void', "rt_w1s_fwd_range", ['+', tc, 69744], ['+', tc, 69800]],
                [
                    'let',
                    [
                        [jrs, i64, [load, i64, ['i64->ptr', ['+', tc, 280]], 0]],
                        [jre, i64, [load, i64, ['i64->ptr', ['+', tc, 288]], 0]],
                        [jrs2, i64, [load, i64, ['i64->ptr', ['+', tc, 480]], 0]],
                        [jre2, i64, [load, i64, ['i64->ptr', ['+', tc, 488]], 0]]
                    ],
                    ['if', ['and', ['!=', jrs, 0], ['u<', jrs, jre]], ['call-void', "rt_w1s_fwd_range", jrs, jre]],
                    ['if', ['and', ['!=', jrs2, 0], ['u<', jrs2, jre2]], ['call-void', "rt_w1s_fwd_range", jrs2, jre2]],
                    [
                        'let',
                        [[jnode, i64, [load, i64, ['i64->ptr', ['+', tc, 400]], 0]]],
                        [
                            while,
                            ['!=', jnode, 0],
                            [
                                'let',
                                [
                                    [cs, i64, [load, i64, ['i64->ptr', ['+', jnode, 33554408]], 0]],
                                    [ce, i64, [load, i64, ['i64->ptr', ['+', jnode, 33554416]], 0]]
                                ],
                                [
                                    'if',
                                    ['and', ['u<', cs, ce], ['!=', cs, jrs], ['!=', cs, jrs2]],
                                    ['call-void', "rt_w1s_fwd_range", cs, ce]
                                ]
                            ],
                            ['set!', jnode, [load, i64, ['i64->ptr', ['+', jnode, 33554424]], 0]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[eargc, i64, ['tc-load', 'extra-argc']]],
                    [
                        'if',
                        ['>', eargc, 0],
                        ['call-void', "rt_w1s_fwd_range", ['+', tc, 512], ['+', tc, ['+', 512, ['*', eargc, 8]]]]
                    ]
                ],
                [
                    'if',
                    ['==', ['tc-load', 'non-main'], 0],
                    [
                        'let',
                        [
                            [sr_s, i64, ['sym-addr', "rt_static_roots_start"]],
                            [sr_e, i64, ['sym-addr', "rt_static_roots_end"]],
                            [mg_s, i64, ['sym-addr', "xa_mut_globals_start"]],
                            [mg_e, i64, ['sym-addr', "xa_mut_globals_end"]]
                        ],
                        ['if', ['u<', sr_s, sr_e], ['call-void', "rt_w1s_fwd_range", sr_s, sr_e]],
                        ['if', ['u<', mg_s, mg_e], ['call-void', "rt_w1s_fwd_range", mg_s, mg_e]]
                    ]
                ],
                [
                    'let',
                    [[rcnt, i64, ['tc-load', 'remset-count']], [rbuf, i64, ['tc-load', 'remset-buf']], [ri, i64, 0]],
                    [
                        'if',
                        ['and', ['!=', rbuf, 0], ['>', rcnt, 0]],
                        [
                            while,
                            ['<', ri, rcnt],
                            [
                                'let',
                                [[slot_addr, i64, [loadx, i64, ['i64->ptr', rbuf], ri, 8, 0]]],
                                [
                                    'if',
                                    ['!=', ['and', slot_addr, 1], 0],
                                    ['call-void', "rt_w1s_fwd_obj", ['-', slot_addr, 1]],
                                    ['call-void', "rt_w1s_fwd_range", slot_addr, ['+', slot_addr, 8]]
                                ]
                            ],
                            ['set!', ri, ['+', ri, 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fwd_obj",
            [[p, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [hdr, i64, [load, i64, ['i64->ptr', p], 0]],
                    [sub, i64, ['and', hdr, 248]],
                    [totb, i64, [shr, hdr, 8]]
                ],
                ['if', ['!=', ['and', hdr, 1], 0], [ret]],
                [
                    'if',
                    ['==', sub, 8],
                    ['call-void', "rt_w1s_fwd_range", ['+', p, 8], ['+', p, 24]],
                    [
                        'if',
                        ['!=', ['and', [shr, 38305832, [shr, sub, 3]], 1], 0],
                        ['call-void', "rt_w1s_fwd_range", ['+', p, 8], ['+', p, 16]],
                        [
                            'if',
                            ['==', sub, 32],
                            ['call-void', "rt_w1s_fwd_range", ['+', p, 32], ['+', p, totb]],
                            [
                                'if',
                                ['==', sub, 104],
                                [
                                    'call-void',
                                    "rt_w1s_fwd_range",
                                    ['+', p, 16],
                                    ['+', p, ['+', 16, [shl, [load, i64, ['i64->ptr', p], 8], 3]]]
                                ],
                                [
                                    'if',
                                    ['==', sub, 168],
                                    ['call-void', "rt_w1s_fwd_range", ['+', p, 16], ['+', p, 24]],
                                    ['if', ['==', sub, 232], ['call-void', "rt_w1s_fwd_range", ['+', p, 16], ['+', p, totb]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_promote_init_prefix",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [nsz, i64, ['tc-load', 'nursery-size']],
                    [rb, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0]],
                    [re, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_end"]], 0]],
                    [cur, i64, ['hp-get']],
                    [
                        nb,
                        i64,
                        [
                            '+',
                            ns,
                            [
                                'if',
                                ['u<', cur, ns],
                                0,
                                [
                                    'if',
                                    ['==', ['arch-id'], 1],
                                    ['and', ['+', ['-', cur, ns], 16383], -16384],
                                    ['and', ['+', ['-', cur, ns], 4095], -4096]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'or',
                        ['==', rb, 0],
                        ['!=', ns, rb],
                        ['<', nsz, 65536],
                        ['!=', ['tc-load', 'nursery-end'], ['+', ns, nsz]],
                        ['!=', ['hl-get'], ['+', ns, nsz]],
                        ['u<', cur, ns],
                        ['u>', ['+', nb, nsz], re],
                        ['u<', ['+', nb, nsz], nb]
                    ],
                    [ret, 0]
                ],
                [
                    'if',
                    [
                        'or',
                        ['!=', ['tc-load', 'old-start'], 0],
                        ['!=', ['tc-load', 'remset-count'], 0],
                        ['!=', ['tc-load', 'gc-minor-cnt'], 0],
                        ['!=', ['tc-load', 'gc-major-cnt'], 0],
                        ['!=', ['tc-load', 'arena-depth'], 0],
                        ['==', ['tc-load', sandbox], 2],
                        ['!=', ['tc-load', 'non-main'], 0],
                        ['!=', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0]
                    ],
                    [ret, 0]
                ],
                ['tc-store', 'gc-bytes-alloc', ['+', ['tc-load', 'gc-bytes-alloc'], ['-', cur, ns]]],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0, nb],
                ['tc-store', 'nursery-start', nb],
                ['tc-store', 'nursery-end', ['+', nb, nsz]],
                ['hp-set', nb],
                ['hl-set', ['+', nb, nsz]],
                ['tc-store', 'weak-sym-dirty', 0],
                [ret, 1]
            ]
        ],
        [
            routine,
            "rt_freeze_const_globals",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['if', ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0], 0], [ret]],
            [
                'if',
                ['!=', [call, "rt_w1s_promote_init_prefix"], 0],
                [
                    progn,
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 1],
                    ['call-void', "rt_w1s_prefault_nursery"],
                    [ret]
                ]
            ],
            [
                'let*',
                [
                    [tc, i64, ['tc-load', base]],
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                    [os, i64, ['tc-load', 'old-start']],
                    [oe, i64, ['tc-load', 'old-end']],
                    [osz, i64, ['if', ['and', ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]],
                    [cur, i64, ['sym-addr', "xa_const_globals_start"]],
                    ['end', i64, ['sym-addr', "xa_const_globals_end"]],
                    [sr_cur, i64, ['sym-addr', "rt_static_roots_start"]],
                    [sr_end, i64, ['sym-addr', "rt_static_roots_end"]],
                    [tv_addr, i64, ['sym-addr', "rt_val_t"]],
                    [tv, i64, [load, i64, ['i64->ptr', tv_addr], 0]],
                    [has_tv, b1, ['and', ['!=', tv, 0], ['!=', tv, 7]]],
                    [bkts0, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]
                ],
                [
                    'if',
                    ['or', ['u<', cur, 'end'], ['u<', sr_cur, sr_end], has_tv, ['!=', bkts0, 0]],
                    [
                        'let',
                        [[lp_i, i64, ['sym-addr', "rt_perm_lock"]], [lkp_i, i64, ['+', tc, 432]]],
                        [
                            while,
                            ['==', 1, 1],
                            ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ['i64->ptr', lp_i], 0, 0, 1], ['if', ok, [break]]],
                            ['spin-hint']
                        ],
                        [store, i64, ['i64->ptr', lkp_i], 0, ['or', [load, i64, ['i64->ptr', lkp_i], 0], 1]],
                        [
                            while,
                            ['u<', cur, 'end'],
                            [
                                'let*',
                                [[v, i64, [load, i64, ['i64->ptr', cur], 0]], [tg, i64, ['and', v, 7]]],
                                [
                                    'if',
                                    ['and', ['!=', tg, 0], ['!=', v, 7]],
                                    [
                                        'let',
                                        [[fv, i64, [call, "rt_w1s_freeze_val_nolock", v, 0, ns, nsz, os, osz]]],
                                        ['if', ['!=', fv, v], [store, i64, ['i64->ptr', cur], 0, fv]]
                                    ]
                                ]
                            ],
                            ['set!', cur, ['+', cur, 8]]
                        ],
                        [
                            while,
                            ['u<', sr_cur, sr_end],
                            [
                                'let*',
                                [[sv, i64, [load, i64, ['i64->ptr', sr_cur], 0]], [stg, i64, ['and', sv, 7]]],
                                [
                                    'if',
                                    ['and', ['!=', stg, 0], ['!=', sv, 7]],
                                    [
                                        'let',
                                        [[fsv, i64, [call, "rt_w1s_freeze_val_nolock", sv, 0, ns, nsz, os, osz]]],
                                        ['if', ['!=', fsv, sv], [store, i64, ['i64->ptr', sr_cur], 0, fsv]]
                                    ]
                                ]
                            ],
                            ['set!', sr_cur, ['+', sr_cur, 8]]
                        ],
                        [
                            'if',
                            has_tv,
                            [
                                'let',
                                [[ftv, i64, [call, "rt_w1s_freeze_val_nolock", tv, 0, ns, nsz, os, osz]]],
                                ['if', ['!=', ftv, tv], [store, i64, ['i64->ptr', tv_addr], 0, ftv]]
                            ]
                        ],
                        [
                            'if',
                            ['!=', bkts0, 0],
                            [
                                'let',
                                [[bend0, i64, ['+', bkts0, 131072]], [bp0, i64, bkts0]],
                                [
                                    while,
                                    ['u<', bp0, bend0],
                                    [
                                        'let',
                                        [[sc0, i64, [load, i64, ['i64->ptr', bp0], 0]]],
                                        [
                                            'if',
                                            ['!=', sc0, 0],
                                            [
                                                'let',
                                                [[pa0, i64, bp0]],
                                                [
                                                    while,
                                                    ['!=', sc0, 0],
                                                    [
                                                        'let',
                                                        [[snxt0, i64, [load, i64, ['i64->ptr', ['+', sc0, 24]], 0]]],
                                                        [
                                                            'if',
                                                            ['or', ['u<', ['-', sc0, ns], nsz], ['u<', ['-', sc0, os], osz]],
                                                            [
                                                                'let*',
                                                                [
                                                                    [fv0, i64, [call, "rt_w1s_freeze_val_nolock", ['or', sc0, 5], 0, ns, nsz, os, osz]],
                                                                    [mv0, i64, ['and', fv0, -8]]
                                                                ],
                                                                [store, i64, ['i64->ptr', pa0], 0, mv0],
                                                                [store, i64, ['i64->ptr', ['+', mv0, 24]], 0, snxt0],
                                                                ['set!', pa0, ['+', mv0, 24]]
                                                            ],
                                                            ['set!', pa0, ['+', sc0, 24]]
                                                        ],
                                                        ['set!', sc0, snxt0]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', bp0, ['+', bp0, 8]]
                                ]
                            ]
                        ],
                        [store, i64, ['i64->ptr', lkp_i], 0, ['and', [load, i64, ['i64->ptr', lkp_i], 0], -2]],
                        ['store-rel', i64, ['i64->ptr', lp_i], 0, 0]
                    ]
                ],
                ['call-void', "rt_w1s_fwd_all_roots"],
                [
                    'let',
                    [
                        [has_heap_sym, i64, 0],
                        [prev_addr, i64, ['+', tc, 104]],
                        [sym_cur, i64, ['tc-load', 'weak-sym-head']]
                    ],
                    [
                        while,
                        ['!=', sym_cur, 0],
                        [
                            'let',
                            [[nxt, i64, [load, i64, ['i64->ptr', ['+', sym_cur, 24]], 0]]],
                            [
                                'if',
                                ['or', ['u<', ['-', sym_cur, ns], nsz], ['u<', ['-', sym_cur, os], osz]],
                                [
                                    'let',
                                    [[hdr, i64, [load, i64, ['i64->ptr', sym_cur], 0]]],
                                    [
                                        'if',
                                        ['!=', ['and', hdr, 1], 0],
                                        [
                                            'let',
                                            [[moved, i64, ['-', hdr, 1]]],
                                            [store, i64, ['i64->ptr', prev_addr], 0, moved],
                                            [store, i64, ['i64->ptr', ['+', moved, 24]], 0, nxt],
                                            ['set!', prev_addr, ['+', moved, 24]]
                                        ],
                                        [progn, ['set!', has_heap_sym, 1], ['set!', prev_addr, ['+', sym_cur, 24]]]
                                    ]
                                ],
                                ['set!', prev_addr, ['+', sym_cur, 24]]
                            ],
                            ['set!', sym_cur, nxt]
                        ]
                    ],
                    [
                        'if',
                        ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_multicore_active"]], 0], 0],
                        [
                            'let*',
                            [
                                [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                                [bend, i64, ['+', bkts, 131072]],
                                [bp, i64, bkts]
                            ],
                            [
                                while,
                                ['u<', bp, bend],
                                [
                                    'let',
                                    [[sc, i64, [load, i64, ['i64->ptr', bp], 0]]],
                                    [
                                        'if',
                                        ['!=', sc, 0],
                                        [
                                            'let',
                                            [[pa, i64, bp]],
                                            [
                                                while,
                                                ['!=', sc, 0],
                                                [
                                                    'let',
                                                    [[snxt, i64, [load, i64, ['i64->ptr', ['+', sc, 24]], 0]]],
                                                    [
                                                        'if',
                                                        ['or', ['u<', ['-', sc, ns], nsz], ['u<', ['-', sc, os], osz]],
                                                        [
                                                            'let',
                                                            [[hdr, i64, [load, i64, ['i64->ptr', sc], 0]]],
                                                            [
                                                                'if',
                                                                ['!=', ['and', hdr, 1], 0],
                                                                [
                                                                    'let',
                                                                    [[moved, i64, ['-', hdr, 1]]],
                                                                    [store, i64, ['i64->ptr', pa], 0, moved],
                                                                    [store, i64, ['i64->ptr', ['+', moved, 24]], 0, snxt],
                                                                    ['set!', pa, ['+', moved, 24]]
                                                                ],
                                                                [progn, ['set!', has_heap_sym, 1], ['set!', pa, ['+', sc, 24]]]
                                                            ]
                                                        ],
                                                        ['set!', pa, ['+', sc, 24]]
                                                    ],
                                                    ['set!', sc, snxt]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                ['set!', bp, ['+', bp, 8]]
                            ],
                            ['if', ['==', has_heap_sym, 0], ['tc-store', 'weak-sym-dirty', 0]]
                        ]
                    ]
                ],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_const_frozen"]], 0, 1]
            ]
        ],
        [
            routine,
            "rt_sigaction_ign_pipe",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[sa, ptr, [alloca, 32]]],
                [memset, sa, 0, 32],
                [store, i64, sa, 0, 1],
                ['sys-void', rt_sigaction, 13, ['ptr->i64', sa], 0, 8]
            ]
        ],
        [
            routine,
            "rt_w1s_sig_dfl_child",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [apple, [ret]],
                [
                    portable,
                    [
                        'let',
                        [[sa, ptr, [alloca, 32]]],
                        [memset, sa, 0, 32],
                        ['sys-void', rt_sigaction, 13, ['ptr->i64', sa], 0, 8],
                        ['sys-void', rt_sigaction, 25, ['ptr->i64', sa], 0, 8]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_init_main_stk",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[lim, i64, [call, "rt_pal_stack_limit"]]],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_main_stk_limit"]], 0, lim],
                        ['tc-store', 'stack-limit', lim],
                        [ret]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [[rlim, ptr, [alloca, 16]], [rc, i64, [sys, getrlimit, 3, ['ptr->i64', rlim]]]],
                        ['if', ['!=', rc, 0], [ret]],
                        [
                            'let*',
                            [
                                [slim0, i64, [load, i64, rlim, 0]],
                                [slim, i64, ['if', ['u>', slim0, 1073741824], 1073741824, slim0]],
                                [envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]]
                            ],
                            [while, ['!=', [load, i64, ['i64->ptr', envp], 0], 0], ['set!', envp, ['+', envp, 8]]],
                            ['set!', envp, ['+', envp, 8]],
                            [
                                'let',
                                [[execfn, i64, 0]],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        'let',
                                        [[atype, i64, [load, i64, ['i64->ptr', envp], 0]], [aval, i64, [load, i64, ['i64->ptr', envp], 8]]],
                                        ['set!', envp, ['+', envp, 16]],
                                        ['if', ['==', atype, 31], [progn, ['set!', execfn, aval], [break]]],
                                        ['if', ['==', atype, 0], [break]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[top, i64, 0]],
                                    [
                                        'if',
                                        ['!=', execfn, 0],
                                        [
                                            progn,
                                            [
                                                'let',
                                                [[p, i64, execfn]],
                                                [while, ['!=', [zext, i64, [load, i8, ['i64->ptr', p], 0]], 0], ['set!', p, ['+', p, 1]]],
                                                ['set!', top, ['+', p, 1]]
                                            ]
                                        ],
                                        [
                                            'set!',
                                            top,
                                            ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0], ['+', [shr, slim, 2], 16384]]
                                        ]
                                    ],
                                    ['set!', top, ['and', ['+', top, 4103], -4096]],
                                    [
                                        'let*',
                                        [
                                            [bot, i64, ['-', top, slim]],
                                            [rsv, i64, ['if', ['u<', slim, 1048576], [shr, slim, 2], 262144]],
                                            [lim, i64, ['+', bot, rsv]],
                                            [argv0, i64, ['-', [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0], 8]]
                                        ],
                                        [
                                            'if',
                                            ['u<', lim, argv0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['sym-addr', "rt_main_stk_limit"]], 0, lim],
                                                ['tc-store', 'stack-limit', lim]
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
            "rt_b_cli_args",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [ret, [load, val, ['i64->ptr', ['sym-addr', "rt_user_cli_list"]], 0]]
        ],
        [
            routine,
            "rt_b_sys_argv",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [
                'let*',
                [
                    [argc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0]],
                    [argv_base, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0]],
                    [i, i64, ['-', argc, 1]],
                    [acc, val, [nil]]
                ],
                [
                    while,
                    ['>=', i, 0],
                    [
                        'let*',
                        [
                            [cstr, i64, [loadx, i64, ['i64->ptr', argv_base], i, 8, 0]],
                            [s, val, [call, "rt_w1s_str_from_cstr", cstr]]
                        ],
                        ['set!', acc, [call, "rt_b_cons", s, acc]],
                        ['set!', i, ['-', i, 1]]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_b_sys_time_ns",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [
                impl,
                [
                    apple,
                    [
                        'let',
                        [[tot, i64, [call, "rt_pal_clock_ns"]]],
                        [
                            'if',
                            ['and', ['>=', tot, 0], ['==', [sar, [shl, tot, 3], 3], tot]],
                            [ret, ['fix-word', [shl, tot, 3]]]
                        ],
                        [ret, ['call-rt', "rt_u64_to_val", tot]]
                    ]
                ],
                [
                    portable,
                    [
                        'let*',
                        [
                            [ts, ptr, [alloca, 16]],
                            [rc, i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]],
                            [sec, i64, [load, i64, ts, 0]],
                            [nsec, i64, [load, i64, ts, 8]],
                            [tot, i64, ['+', ['*', sec, 1000000000], nsec]]
                        ],
                        [
                            'if',
                            ['and', ['>=', tot, 0], ['==', [sar, [shl, tot, 3], 3], tot]],
                            [ret, ['fix-word', [shl, tot, 3]]]
                        ],
                        [ret, ['call-rt', "rt_u64_to_val", tot]]
                    ]
                ]
            ]
        ]
    ].

%% Returns Wave 1 System capability-checked file I/O, mmap-file, ELF chunk output,
%% filesystem syscalls (stat/mkdir/rename/unlink/readdir), and path-restricted sys-exec routines.
xa_air_rt_w1s_os_io_routines() ->
    [
        [
            routine,
            "rt_w1s_io_err",
            nil,
            '->',
            nil,
            [attrs, noguard, noreturn],
            [tailcall, "rt_fatal_str", [data, "rt_d_w1s_io"]]
        ],
        [
            routine,
            "rt_w1s_chk_cap",
            [[need, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'if',
                    ['or', ['==', need, 0], ['!=', ['and', ['tc-load', 'caps-mask'], need], need]],
                    ['call-void', "rt_sb_cap_err"]
                ]
            ]
        ],
        [routine, "rt_w1s_sb_tick", nil, '->', nil, [attrs, noguard], [tailcall, "rt_sandbox_tick"]],
        [
            routine,
            "rt_w1s_str_check_no_nul",
            [[s, val]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret]]],
                [
                    'let*',
                    [
                        [obj, i64, ['-', w, 2]],
                        [slen, i64, [load, i64, ['i64->ptr', obj], 8]],
                        [base, i64, ['+', obj, 16]],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<=', ['+', i, 8], slen],
                        [
                            'let',
                            [[q, i64, [load, i64, ['i64->ptr', ['+', base, i]], 0]]],
                            [
                                'if',
                                ['!=', ['and', ['and', ['-', q, 72340172838076673], ['xor', q, -1]], -9187201950435737472], 0],
                                [progn, ['call-void', "rt_w1s_io_err"], [ret]]
                            ]
                        ],
                        ['set!', i, ['+', i, 8]]
                    ],
                    [
                        while,
                        ['<', i, slen],
                        [
                            'if',
                            ['==', [zext, i64, [load, i8, ['i64->ptr', base], i]], 0],
                            [progn, ['call-void', "rt_w1s_io_err"], [ret]]
                        ],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_file_str_storage",
            [[sz, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[nsz, i64, ['tc-load', 'nursery-size']]],
                [
                    'if',
                    [
                        'or',
                        ['u<', sz, 65536],
                        ['u<', nsz, 4194304],
                        ['u>', sz, nsz],
                        ['!=', ['tc-load', sandbox], 0],
                        ['!=', ['tc-load', 'arena-depth'], 0],
                        ['!=', ['tc-load', 'gc-major-cnt'], 0],
                        ['!=', ['tc-load', 'old-alt-start'], 0],
                        ['==', [call, "rt_w1s_ring_ok", ['tc-load', 'nursery-start']], 0]
                    ],
                    [tailcall, "rt_alloc", sz]
                ],
                [
                    'if',
                    ['==', ['tc-load', 'old-start'], 0],
                    [
                        'let',
                        [[isz, i64, ['if', ['u<=', nsz, 33554432], [shl, nsz, 1], 67108864]]],
                        ['if', ['==', [call, "rt_w1s_old_try_init", isz], 0], [tailcall, "rt_alloc", sz]]
                    ]
                ],
                [
                    'let*',
                    [
                        [ob, i64, ['tc-load', 'old-bump']],
                        [next, i64, ['+', ob, sz]],
                        [budget, i64, ['if', ['u<=', nsz, 33554432], ['+', nsz, [shr, nsz, 1]], 50331648]]
                    ],
                    [
                        'if',
                        ['or', ['u>', ['-', next, ['tc-load', 'old-start']], budget], ['u>', next, ['tc-load', 'old-end']]],
                        [tailcall, "rt_alloc", sz]
                    ],
                    ['tc-store', 'old-bump', next],
                    ['tc-store', 'gc-bytes-alloc', ['+', ['tc-load', 'gc-bytes-alloc'], sz]],
                    [ret, ob]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_str_alloc_large",
            [[nbytes, i64], [file_snapshot, i64]],
            '->',
            [val],
            [
                'if',
                ['or', ['<', nbytes, 0], ['u>', nbytes, 536870888]],
                [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
            ],
            ['if', ['==', nbytes, 0], [ret, [data, "rt_d_empty"]]],
            [
                'let*',
                [
                    [totb, i64, ['and', ['+', nbytes, 24], -8]],
                    [
                        p,
                        i64,
                        ['if', ['!=', file_snapshot, 0], [call, "rt_w1s_file_str_storage", totb], [call, "rt_alloc", totb]]
                    ],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                [store, i64, pp, 0, ['or', [shl, totb, 8], 16]],
                [store, i64, pp, 8, nbytes],
                [store, i8, pp, ['+', 16, nbytes], [trunc, i8, 0]],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_w1s_str_from_buf",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            ['if', ['<=', n, 0], [ret, [data, "rt_d_empty"]]],
            [
                'let',
                [
                    [
                        out,
                        val,
                        ['if', ['u>', n, 67108864], [call, "rt_w1s_str_alloc_large", n, 0], [call, "rt_str_alloc", n]]
                    ]
                ],
                [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]], ['i64->ptr', buf], n],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w1s_str_from_cstr",
            [[p, i64]],
            '->',
            [val],
            [
                'let',
                [[n, i64, 0]],
                [while, ['!=', [zext, i64, [load, i8, ['i64->ptr', p], n]], 0], ['set!', n, ['+', n, 1]]],
                [tailcall, "rt_w1s_str_from_buf", p, n]
            ]
        ],
        [
            routine,
            "rt_w1s_write_all_chk",
            [[fd, i64], [buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[off, i64, 0]],
                [
                    while,
                    ['<', off, n],
                    [
                        'let',
                        [[rc, i64, [sys, write, fd, ['+', buf, off], ['-', n, off]]]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['<=', rc, 0], [ret, -1]],
                        ['set!', off, ['+', off, rc]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w1s_out_oflags",
            [[sb, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', sb, 2], [ret, 526913]],
            [impl, ['linux-kernel', [ret, 524353]], [portable, [ret, 524865]]]
        ],
        [
            routine,
            "rt_w1s_trunc_tail",
            [[fd, i64], [n, i64], [wrc, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    'linux-kernel',
                    [
                        'if',
                        ['!=', wrc, 0],
                        [
                            'let',
                            [[zrc, i64, -4]],
                            [while, ['==', zrc, -4], ['set!', zrc, [sys, ftruncate, fd, 0]]],
                            [ret, wrc]
                        ]
                    ],
                    [
                        'let',
                        [[rc, i64, -4]],
                        [while, ['==', rc, -4], ['set!', rc, [sys, ftruncate, fd, n]]],
                        ['if', ['==', rc, 0], [ret, 0]]
                    ],
                    [
                        'let*',
                        [[st, ptr, [alloca, 48]], [src, i64, [call, "rt_w1s_stat_fd", fd, st]]],
                        ['if', ['and', ['>=', src, 0], ['!=', ['and', [load, i64, st, 0], 61440], 32768]], [ret, 0]],
                        [ret, -1]
                    ]
                ],
                [portable, [ret, wrc]]
            ]
        ],
        [
            routine,
            "rt_w1s_mmap_anon",
            [[nbytes, i64], [noreserve, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [flags, i64, ['if', ['!=', noreserve, 0], 16418, 34]],
                    [m, i64, [sys, mmap, 0, nbytes, 3, flags, -1, 0]]
                ],
                ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, -1]],
                [ret, m]
            ]
        ],
        [
            routine,
            "rt_w1s_grow_buf",
            [[old_p, i64], [used, i64], [cap, i64], [other_cap, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[ncap, i64, [shl, cap, 1]]],
                ['if', ['<=', ncap, 0], [ret, -1]],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let*',
                        [
                            [tc, i64, ['tc-load', base]],
                            [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                            [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                        ],
                        ['if', ['u>', used_sb, mlft], [ret, -2]],
                        [
                            'let',
                            [['rem', i64, ['-', mlft, used_sb]]],
                            [
                                'if',
                                ['or', ['u>', ncap, 'rem'], ['u>', other_cap, 'rem'], ['u>', ['+', ncap, other_cap], 'rem']],
                                [ret, -2]
                            ]
                        ]
                    ]
                ],
                [
                    'let',
                    [[nbuf, i64, [call, "rt_w1s_mmap_anon", ncap, 0]]],
                    ['if', ['<=', nbuf, 0], [ret, -1]],
                    ['if', ['>', used, 0], [memcpy, ['i64->ptr', nbuf], ['i64->ptr', old_p], used]],
                    ['sys-void', munmap, old_p, cap],
                    [ret, nbuf]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_read_stream",
            [[fd, i64]],
            '->',
            [val],
            [
                'let',
                [[tc, i64, ['tc-load', base]], [sbuf, ptr, [alloca, 4096]], [off, i64, 0]],
                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                [
                    'let',
                    [[sb_i, i64, ['ptr->i64', sbuf]]],
                    [
                        while,
                        ['<', off, 4096],
                        [
                            'let',
                            [[rc, i64, [sys, read, fd, ['+', sb_i, off], ['-', 4096, off]]]],
                            ['if', ['==', rc, -4], [continue]],
                            [
                                'if',
                                ['<', rc, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                    ['sys-void', close, fd],
                                    ['call-void', "rt_w1s_io_err"],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'if',
                                ['==', rc, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                    ['sys-void', close, fd],
                                    ['if', ['==', off, 0], [ret, [data, "rt_d_empty"]], [ret, [call, "rt_w1s_str_from_buf", sb_i, off]]]
                                ]
                            ],
                            ['set!', off, ['+', off, rc]]
                        ]
                    ],
                    [
                        'let',
                        [[m, i64, [call, "rt_w1s_mmap_anon", 67112960, 1]]],
                        [
                            'if',
                            ['<=', m, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                ['sys-void', close, fd],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, m],
                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 67112960],
                        [memcpy, ['i64->ptr', m], sbuf, off],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'let*',
                                [
                                    ['rem', i64, ['-', 67108865, off]],
                                    [chunk, i64, ['if', ['>', 'rem', 65536], 65536, 'rem']],
                                    [rc, i64, [sys, read, fd, ['+', m, off], chunk]]
                                ],
                                ['if', ['==', rc, -4], [continue]],
                                [
                                    'if',
                                    ['<', rc, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                        ['sys-void', munmap, m, 67112960],
                                        ['sys-void', close, fd],
                                        ['call-void', "rt_w1s_io_err"],
                                        [ret, [nil]]
                                    ]
                                ],
                                ['if', ['==', rc, 0], [break]],
                                ['set!', off, ['+', off, rc]],
                                [
                                    'if',
                                    ['>', off, 67108864],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                        ['sys-void', munmap, m, 67112960],
                                        ['sys-void', close, fd],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w1s_rf_toolarge"]],
                                        [ret, [nil]]
                                    ]
                                ]
                            ]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                        ['sys-void', close, fd],
                        [
                            'let',
                            [[s, val, [call, "rt_w1s_str_from_buf", m, off]]],
                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                            ['sys-void', munmap, m, 67112960],
                            [ret, s]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_stat_at",
            [[dirfd, i64], [cpath, i64], [stx_flags, i64], [fstat_flags, i64], [out, ptr]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [android, [tailcall, "rt_w1s_fstatat_out", dirfd, cpath, fstat_flags, out]],
                [
                    portable,
                    [
                        'let*',
                        [
                            [buf, ptr, [alloca, 256]],
                            [rc, i64, [sys, statx, dirfd, cpath, stx_flags, 2047, ['ptr->i64', buf]]]
                        ],
                        [
                            'if',
                            ['==', rc, 0],
                            [
                                progn,
                                [store, i64, out, 0, ['and', [zext, i64, [load, i16, buf, 28]], 65535]],
                                [store, i64, out, 8, [load, i64, buf, 40]],
                                [store, i64, out, 16, [load, i64, buf, 112]],
                                [store, i64, out, 24, [load, i64, buf, 32]],
                                [
                                    store,
                                    i64,
                                    out,
                                    32,
                                    [
                                        'or',
                                        [shl, [zext, i64, [load, i32, buf, 136]], 32],
                                        ['and', [zext, i64, [load, i32, buf, 140]], 4294967295]
                                    ]
                                ],
                                [ret, 0]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', rc, -38], ['==', rc, -1]],
                            [tailcall, "rt_w1s_fstatat_out", dirfd, cpath, fstat_flags, out]
                        ],
                        [ret, rc]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fstatat_out",
            [[dirfd, i64], [cpath, i64], [fstat_flags, i64], [out, ptr]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [buf, ptr, [alloca, 256]],
                    [rc, i64, [sys, newfstatat, dirfd, cpath, ['ptr->i64', buf], fstat_flags]]
                ],
                ['if', ['!=', rc, 0], [ret, rc]],
                [
                    'let*',
                    [
                        [st_dev, i64, [load, i64, buf, 0]],
                        [maj, i64, ['or', ['and', [shr, st_dev, 8], 4095], ['and', [shr, st_dev, 32], 4294963200]]],
                        [min, i64, ['or', ['and', st_dev, 255], ['and', [shr, st_dev, 12], 4294967040]]],
                        [
                            mode,
                            i64,
                            [
                                'if',
                                ['==', ['arch-id'], 0],
                                ['and', [zext, i64, [load, i32, buf, 24]], 4294967295],
                                ['and', [zext, i64, [load, i32, buf, 16]], 4294967295]
                            ]
                        ]
                    ],
                    [store, i64, out, 0, mode],
                    [store, i64, out, 8, [load, i64, buf, 48]],
                    [store, i64, out, 16, [load, i64, buf, 88]],
                    [store, i64, out, 24, [load, i64, buf, 8]],
                    [store, i64, out, 32, ['or', [shl, maj, 32], min]],
                    [ret, 0]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_stat_fd",
            [[fd, i64], [out, ptr]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [[ps, ptr, [alloca, 48]], [rc, i64, [call, "rt_pal_fstat", fd, ['ptr->i64', ps]]]],
                        ['if', ['!=', rc, 0], [ret, rc]],
                        [store, i64, out, 0, [zext, i64, [load, i32, ps, 0]]],
                        [store, i64, out, 8, [load, i64, ps, 8]],
                        [store, i64, out, 16, [load, i64, ps, 16]],
                        [store, i64, out, 24, [load, i64, ps, 32]],
                        [store, i64, out, 32, [load, i64, ps, 40]],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [[emp_c, i64, ['+', ['-', ['val->i64', [data, "rt_d_empty"]], 2], 16]]],
                        [tailcall, "rt_w1s_stat_at", fd, emp_c, 4096, 4096, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_stat_path",
            [[cpath, i64], [nofollow, i64], [out, ptr]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    apple,
                    [
                        'let*',
                        [[ps, ptr, [alloca, 48]], [rc, i64, [call, "rt_pal_stat", cpath, nofollow, ['ptr->i64', ps]]]],
                        ['if', ['!=', rc, 0], [ret, rc]],
                        [store, i64, out, 0, [zext, i64, [load, i32, ps, 0]]],
                        [store, i64, out, 8, [load, i64, ps, 8]],
                        [store, i64, out, 16, [load, i64, ps, 16]],
                        [store, i64, out, 24, [load, i64, ps, 32]],
                        [store, i64, out, 32, [load, i64, ps, 40]],
                        [ret, 0]
                    ]
                ],
                [
                    portable,
                    [
                        'let',
                        [
                            [stx_fl, i64, ['if', ['!=', nofollow, 0], 2304, 2048]],
                            [fstat_fl, i64, ['if', ['!=', nofollow, 0], 256, 0]]
                        ],
                        [tailcall, "rt_w1s_stat_at", -100, cpath, stx_fl, fstat_fl, out]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_read_file",
            [[path, val]],
            '->',
            [val],
            [
                'let',
                [[sb, i64, ['tc-load', sandbox]]],
                [
                    'if',
                    ['==', sb, 2],
                    ['if', ['!=', ['and', ['tc-load', 'caps-mask'], 2], 2], ['call-void', "rt_sb_cap_err"]]
                ],
                ['call-void', "rt_w1s_str_check_no_nul", path],
                [
                    'let*',
                    [
                        [oflags, i64, ['+', 524288, ['if', ['==', sb, 2], 2048, 0]]],
                        [fd, i64, [sys, openat, -100, ['+', ['-', ['val->i64', path], 2], 16], oflags, 0]]
                    ],
                    ['if', ['<', fd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [
                        'let*',
                        [
                            [st, ptr, [alloca, 48]],
                            [src, i64, [call, "rt_w1s_stat_fd", fd, st]],
                            [mode, i64, ['if', ['<', src, 0], 0, [load, i64, st, 0]]],
                            [fsize, i64, ['if', ['<', src, 0], 0, [load, i64, st, 8]]]
                        ],
                        [
                            'if',
                            ['or', ['<', src, 0], ['==', ['and', mode, 61440], 16384]],
                            [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['!=', ['and', mode, 61440], 32768],
                            [
                                progn,
                                [
                                    'if',
                                    ['==', sb, 2],
                                    [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                                ],
                                [tailcall, "rt_w1s_read_stream", fd]
                            ]
                        ],
                        [
                            'if',
                            ['==', fsize, 0],
                            [
                                progn,
                                ['if', ['==', sb, 2], [progn, ['sys-void', close, fd], [ret, [data, "rt_d_empty"]]]],
                                [tailcall, "rt_w1s_read_stream", fd]
                            ]
                        ],
                        [
                            'if',
                            ['u>', fsize, 268435456],
                            [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                        ],
                        [
                            'if',
                            ['==', sb, 2],
                            [
                                'let*',
                                [
                                    [tc, i64, ['tc-load', base]],
                                    [totb, i64, ['and', ['+', fsize, 24], -8]],
                                    [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                    [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', used_sb, mlft], ['u>', totb, ['-', mlft, used_sb]]],
                                    [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_fatal_sb_mem"], [ret, [nil]]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[tc, i64, ['tc-load', base]]],
                            [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                            [
                                'let',
                                [[out, val, [call, "rt_w1s_str_alloc_large", fsize, 1]], [off, i64, 0]],
                                [
                                    while,
                                    ['<', off, fsize],
                                    [
                                        'let*',
                                        [
                                            [buf, i64, ['+', ['-', ['val->i64', out], 2], 16, off]],
                                            [rc, i64, [sys, read, fd, buf, ['-', fsize, off]]]
                                        ],
                                        ['if', ['==', rc, -4], [continue]],
                                        [
                                            'if',
                                            ['<', rc, 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                                ['sys-void', close, fd],
                                                ['call-void', "rt_w1s_io_err"],
                                                [ret, [nil]]
                                            ]
                                        ],
                                        ['if', ['==', rc, 0], [break]],
                                        ['set!', off, ['+', off, rc]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', off, fsize],
                                    [
                                        'let',
                                        [[oo, i64, ['-', ['val->i64', out], 2]]],
                                        [store, i64, ['i64->ptr', oo], 8, off],
                                        [store, i8, ['i64->ptr', ['+', oo, 16]], off, [trunc, i8, 0]]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                ['sys-void', close, fd],
                                [ret, out]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_write_file",
            [[path, val], [content, val]],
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
                ['!=', ['and', ['val->i64', content], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [sb, i64, ['tc-load', sandbox]],
                    [oflags, i64, ['+', 524865, ['if', ['==', sb, 2], 2048, 0]]],
                    [fd, i64, [sys, openat, -100, ['+', ['-', ['val->i64', path], 2], 16], oflags, 420]]
                ],
                ['if', ['<', fd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                [
                    'if',
                    ['==', sb, 2],
                    [
                        'let*',
                        [
                            [st, ptr, [alloca, 48]],
                            [src, i64, [call, "rt_w1s_stat_fd", fd, st]],
                            [mode, i64, ['if', ['<', src, 0], 0, [load, i64, st, 0]]]
                        ],
                        [
                            'if',
                            ['or', ['<', src, 0], ['!=', ['and', mode, 61440], 32768]],
                            [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [co, i64, ['-', ['val->i64', content], 2]],
                        [slen, i64, [load, i64, ['i64->ptr', co], 8]],
                        [wrc, i64, [call, "rt_w1s_write_all_chk", fd, ['+', co, 16], slen]]
                    ],
                    ['sys-void', close, fd],
                    ['if', ['<', wrc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [ret, [true]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_append_file",
            [[path, val], [content, val]],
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
                ['!=', ['and', ['val->i64', content], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [sb, i64, ['tc-load', sandbox]],
                    [base_flags, i64, ['if', ['==', ['arch-id'], 0], 656449, 558145]],
                    [oflags, i64, ['+', base_flags, ['if', ['==', sb, 2], 2048, 0]]],
                    [fd, i64, [sys, openat, -100, ['+', ['-', ['val->i64', path], 2], 16], oflags, 420]]
                ],
                ['if', ['<', fd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                [
                    'if',
                    ['==', sb, 2],
                    [
                        'let*',
                        [
                            [st, ptr, [alloca, 48]],
                            [src, i64, [call, "rt_w1s_stat_fd", fd, st]],
                            [mode, i64, ['if', ['<', src, 0], 0, [load, i64, st, 0]]]
                        ],
                        [
                            'if',
                            ['or', ['<', src, 0], ['!=', ['and', mode, 61440], 32768]],
                            [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [
                        [co, i64, ['-', ['val->i64', content], 2]],
                        [slen, i64, [load, i64, ['i64->ptr', co], 8]],
                        [wrc, i64, [call, "rt_w1s_write_all_chk", fd, ['+', co, 16], slen]]
                    ],
                    ['sys-void', close, fd],
                    ['if', ['<', wrc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [ret, [true]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_mmap_file",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_sb_mmap"]], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let',
                [[fd, i64, [sys, openat, -100, ['+', ['-', ['val->i64', path], 2], 16], 526336, 0]]],
                ['if', ['<', fd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [st, ptr, [alloca, 48]],
                        [src, i64, [call, "rt_w1s_stat_fd", fd, st]],
                        [mode, i64, ['if', ['<', src, 0], 0, [load, i64, st, 0]]],
                        [fsize, i64, ['if', ['<', src, 0], 0, [load, i64, st, 8]]]
                    ],
                    [
                        'if',
                        ['<', src, 0],
                        [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                    ],
                    [
                        'if',
                        ['!=', ['and', mode, 61440], 32768],
                        [
                            progn,
                            ['sys-void', close, fd],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w1s_mmf_notreg"]],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'if',
                        ['u>', fsize, 536870888],
                        [progn, ['sys-void', close, fd], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                    ],
                    ['if', ['==', fsize, 0], [tailcall, "rt_w1s_read_stream", fd]],
                    [
                        'let',
                        [[tc, i64, ['tc-load', base]]],
                        [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                        [
                            'let',
                            [[out, val, [call, "rt_w1s_str_alloc_large", fsize, 1]], [off, i64, 0]],
                            [
                                while,
                                ['<', off, fsize],
                                [
                                    'let*',
                                    [
                                        [buf, i64, ['+', ['-', ['val->i64', out], 2], 16, off]],
                                        [rc, i64, [sys, read, fd, buf, ['-', fsize, off]]]
                                    ],
                                    ['if', ['==', rc, -4], [continue]],
                                    [
                                        'if',
                                        ['<', rc, 0],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                            ['sys-void', close, fd],
                                            ['call-void', "rt_w1s_io_err"],
                                            [ret, [nil]]
                                        ]
                                    ],
                                    ['if', ['==', rc, 0], [break]],
                                    ['set!', off, ['+', off, rc]]
                                ]
                            ],
                            [
                                'let',
                                [[oo, i64, ['-', ['val->i64', out], 2]]],
                                [store, i64, ['i64->ptr', oo], 8, off],
                                [store, i8, ['i64->ptr', ['+', oo, 16]], off, [trunc, i8, 0]]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                            ['sys-void', close, fd],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_rl_lookahead",
            [[fd, i64]],
            '->',
            [i64],
            [
                'let',
                [[bp, i64, ['ptr->i64', [alloca, 8]]], [seen_cr, i64, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[rc, i64, [sys, read, fd, bp, 1]]],
                        ['if', ['==', rc, -4], [continue]],
                        ['if', ['==', rc, 0], [ret, ['if', ['!=', seen_cr, 0], 2, 1]]],
                        ['if', ['<', rc, 0], [ret, 4]],
                        [
                            'let',
                            [[b, i64, [zext, i64, [load, i8, ['i64->ptr', bp], 0]]]],
                            ['if', ['==', b, 10], [ret, ['if', ['!=', seen_cr, 0], 2, 1]]],
                            ['if', ['or', ['!=', b, 13], ['!=', seen_cr, 0]], [ret, 3]],
                            ['set!', seen_cr, 1]
                        ]
                    ]
                ],
                [ret, 3]
            ]
        ],
        [
            routine,
            "rt_w1s_rl_poison",
            [[ctx, i64]],
            '->',
            nil,
            ['call-void', "rt_w1s_proc_lock"],
            [
                'if',
                ['==', ctx, 0],
                [store, i64, ['i64->ptr', ['sym-addr', "rt_rl_stdin_poison"]], 0, 1],
                [
                    'let',
                    [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_proc_tab"], [shl, ['and', ctx, 63], 5]]]]],
                    [
                        'if',
                        ['==', [load, i64, sp, 0], ctx],
                        [
                            'let',
                            [[ofd, i64, [load, i64, sp, 24]]],
                            ['if', ['>=', ofd, 0], [store, i64, sp, 24, ['or', ofd, 4294967296]]]
                        ]
                    ]
                ]
            ],
            ['call-void', "rt_w1s_proc_unlock"]
        ],
        [
            routine,
            "rt_w1s_fd_read_line",
            [[fd, i64], [ctx, i64]],
            '->',
            [val],
            [
                'let',
                [[tc, i64, ['tc-load', base]]],
                [
                    'if',
                    ['and', ['==', ctx, 0], ['!=', [load, i64, ['i64->ptr', ['sym-addr', "rt_rl_stdin_poison"]], 0], 0]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_rl_toolarge"]], [ret, [nil]]]
                ],
                [
                    'if',
                    ['==', ['tc-load', sandbox], 2],
                    [
                        'let*',
                        [
                            [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                            [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                        ],
                        [
                            'if',
                            ['or', ['u>', used_sb, mlft], ['u>', 65536, ['-', mlft, used_sb]]],
                            [progn, ['call-void', "rt_sandbox_mem_err"], [ret, [nil]]]
                        ]
                    ]
                ],
                [
                    'let',
                    [[buf, i64, [call, "rt_w1s_mmap_anon", 65536, 0]]],
                    ['if', ['<=', buf, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [
                        'let',
                        [[cap, i64, 65536], [n, i64, 0], [got, i64, 0], [lim, i64, 0]],
                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, buf],
                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, cap],
                        [
                            while,
                            ['==', 1, 1],
                            [
                                'if',
                                ['==', n, cap],
                                [
                                    progn,
                                    ['if', ['u>=', cap, 16777216], [progn, ['set!', lim, [call, "rt_w1s_rl_lookahead", fd]], [break]]],
                                    [
                                        'let',
                                        [[ncap, i64, [shl, cap, 1]]],
                                        [
                                            'if',
                                            ['==', ['tc-load', sandbox], 2],
                                            [
                                                'let*',
                                                [
                                                    [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                                    [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                                                ],
                                                [
                                                    'if',
                                                    ['or', ['u>', used_sb, mlft], ['u>', ['+', cap, ncap], ['-', mlft, used_sb]]],
                                                    [
                                                        progn,
                                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                                        ['sys-void', munmap, buf, cap],
                                                        ['call-void', "rt_sandbox_mem_err"],
                                                        [ret, [nil]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[nbuf, i64, [call, "rt_w1s_mmap_anon", ncap, 0]]],
                                            [
                                                'if',
                                                ['<=', nbuf, 0],
                                                [
                                                    progn,
                                                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                                    ['sys-void', munmap, buf, cap],
                                                    ['call-void', "rt_w1s_io_err"],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [memcpy, ['i64->ptr', nbuf], ['i64->ptr', buf], n],
                                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, nbuf],
                                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, ncap],
                                            ['sys-void', munmap, buf, cap],
                                            ['set!', buf, nbuf],
                                            ['set!', cap, ncap]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'let',
                                [[rc, i64, [sys, read, fd, ['+', buf, n], 1]]],
                                ['if', ['==', rc, -4], [continue]],
                                ['if', ['==', rc, 0], [break]],
                                ['if', ['<', rc, 0], [progn, ['set!', got, 0], [break]]],
                                ['set!', got, 1],
                                ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', buf], n]], 10], [break]],
                                ['set!', n, ['+', n, 1]]
                            ]
                        ],
                        [
                            'if',
                            ['==', lim, 3],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                ['sys-void', munmap, buf, cap],
                                ['call-void', "rt_w1s_rl_poison", ctx],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_rl_toolarge"]],
                                [ret, [nil]]
                            ]
                        ],
                        ['if', ['==', lim, 4], ['set!', got, 0]],
                        [
                            'if',
                            ['==', got, 0],
                            [
                                progn,
                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                ['sys-void', munmap, buf, cap],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['!=', lim, 2],
                                ['and', ['>', n, 0], ['==', [zext, i64, [load, i8, ['i64->ptr', buf], ['-', n, 1]]], 13]]
                            ],
                            ['set!', n, ['-', n, 1]]
                        ],
                        [
                            'if',
                            ['and', ['>', n, 0], ['==', ['tc-load', sandbox], 2]],
                            [
                                'let*',
                                [
                                    [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                    [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', used_sb, mlft], ['u>', ['+', cap, ['and', ['+', n, 24], -8]], ['-', mlft, used_sb]]],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                        ['sys-void', munmap, buf, cap],
                                        ['call-void', "rt_sandbox_mem_err"],
                                        [ret, [nil]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[s, val, [call, "rt_w1s_str_from_buf", buf, n]]],
                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                            ['sys-void', munmap, buf, cap],
                            [ret, s]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_read_line",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [tailcall, "rt_w1s_fd_read_line", 0, 0]
        ],
        [
            routine,
            "rt_w1s_unpack_i64pair",
            [[p_in, i64], [dst_end, i64], [pobj, i64], [robj, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[plen, i64, [load, i64, ['i64->ptr', pobj], 8]], [rlen, i64, [load, i64, ['i64->ptr', robj], 8]]],
                [
                    'if',
                    [
                        'or',
                        ['<', plen, 0],
                        ['<', rlen, 0],
                        ['!=', ['and', rlen, 1], 0],
                        ['u>', plen, 67108864],
                        ['u>', rlen, 67108864]
                    ],
                    [ret, -1]
                ],
                [
                    'let',
                    [
                        [p, i64, p_in],
                        [pi, i64, 0],
                        [ri, i64, 0],
                        [next_rel, i64, ['if', ['<', 0, rlen], [load, i64, ['i64->ptr', robj], 16], -1]],
                        [pp, ptr, ['i64->ptr', ['+', pobj, 16]]],
                        [rp, ptr, ['i64->ptr', ['+', robj, 16]]]
                    ],
                    [
                        while,
                        ['<', pi, plen],
                        [
                            'let',
                            [[v, i64, 0]],
                            [
                                'if',
                                ['==', pi, next_rel],
                                [
                                    progn,
                                    ['set!', v, [loadx, i64, rp, ['+', ri, 1], 8, 0]],
                                    ['set!', ri, ['+', ri, 2]],
                                    ['set!', next_rel, ['if', ['<', ri, rlen], [loadx, i64, rp, ri, 8, 0], -1]]
                                ],
                                ['set!', v, [loadx, i64, pp, pi, 8, 0]]
                            ],
                            ['set!', pi, ['+', pi, 1]],
                            [
                                'if',
                                ['<', v, 0],
                                [
                                    'let',
                                    [[zc, i64, ['-', 0, v]]],
                                    ['if', ['u>', zc, ['-', dst_end, p]], [ret, -1]],
                                    ['set!', p, ['+', p, zc]]
                                ],
                                [
                                    'let',
                                    [[cnt, i64, [shr, v, 56]]],
                                    ['if', ['or', ['u>', cnt, 7], ['u>', cnt, ['-', dst_end, p]]], [ret, -1]],
                                    [
                                        'let',
                                        [[val_u, i64, ['and', v, ['-', [shl, 1, [shl, cnt, 3]], 1]]]],
                                        [
                                            'if',
                                            ['>=', ['-', dst_end, p], 8],
                                            [progn, [store, i64, ['i64->ptr', p], 0, val_u], ['set!', p, ['+', p, cnt]]],
                                            [
                                                'let',
                                                [[k, i64, 0]],
                                                [
                                                    while,
                                                    ['<', k, cnt],
                                                    [store, i8, ['i64->ptr', p], 0, [trunc, i8, val_u]],
                                                    ['set!', val_u, [shr, val_u, 8]],
                                                    ['set!', p, ['+', p, 1]],
                                                    ['set!', k, ['+', k, 1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    ['if', ['!=', ri, rlen], [ret, -1]],
                    [ret, p]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_unpack_chunks",
            [[dst_start, i64], [chunks, val], [dst_end, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[p, i64, dst_start], [cur, i64, ['val->i64', chunks]]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    [
                        'let',
                        [[el, i64, [load, i64, ['i64->ptr', cur], 7]]],
                        ['set!', cur, [load, i64, ['i64->ptr', cur], 15]],
                        [
                            'if',
                            ['==', ['and', el, 7], 0],
                            [
                                'let',
                                [[v, i64, [sar, el, 3]]],
                                [
                                    'if',
                                    ['<', v, 0],
                                    [
                                        'let',
                                        [[zc, i64, ['-', 0, v]]],
                                        ['if', ['u>', zc, ['-', dst_end, p]], [ret, -1]],
                                        ['set!', p, ['+', p, zc]]
                                    ],
                                    [
                                        'let',
                                        [[cnt, i64, [shr, v, 56]]],
                                        ['if', ['or', ['u>', cnt, 7], ['u>', cnt, ['-', dst_end, p]]], [ret, -1]],
                                        [
                                            'let',
                                            [[val_u, i64, ['and', v, ['-', [shl, 1, [shl, cnt, 3]], 1]]]],
                                            [
                                                'if',
                                                ['>=', ['-', dst_end, p], 8],
                                                [progn, [store, i64, ['i64->ptr', p], 0, val_u], ['set!', p, ['+', p, cnt]]],
                                                [
                                                    'let',
                                                    [[k, i64, 0]],
                                                    [
                                                        while,
                                                        ['<', k, cnt],
                                                        [store, i8, ['i64->ptr', p], 0, [trunc, i8, val_u]],
                                                        ['set!', val_u, [shr, val_u, 8]],
                                                        ['set!', p, ['+', p, 1]],
                                                        ['set!', k, ['+', k, 1]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['==', ['and', el, 7], 2],
                                [
                                    'let*',
                                    [[sobj, i64, ['-', el, 2]], [slen, i64, [load, i64, ['i64->ptr', sobj], 8]]],
                                    ['if', ['u>', slen, ['-', dst_end, p]], [ret, -1]],
                                    ['if', ['>', slen, 0], [memcpy, ['i64->ptr', p], ['i64->ptr', ['+', sobj, 16]], slen]],
                                    ['set!', p, ['+', p, slen]]
                                ],
                                [
                                    'if',
                                    ['==', ['and', el, 7], 5],
                                    [
                                        'let',
                                        [[vobj, i64, ['-', el, 5]]],
                                        ['if', ['!=', ['and', [load, i64, ['i64->ptr', vobj], 0], 248], 104], [ret, -1]],
                                        ['if', ['!=', [load, i64, ['i64->ptr', vobj], 8], 2], [ret, -1]],
                                        [
                                            'let',
                                            [[pv, i64, [load, i64, ['i64->ptr', vobj], 16]], [rv, i64, [load, i64, ['i64->ptr', vobj], 24]]],
                                            ['if', ['or', ['!=', ['and', pv, 7], 5], ['!=', ['and', rv, 7], 5]], [ret, -1]],
                                            [
                                                'let',
                                                [[pobj, i64, ['-', pv, 5]], [robj, i64, ['-', rv, 5]]],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['!=', ['and', [load, i64, ['i64->ptr', pobj], 0], 248], 136],
                                                        ['!=', ['and', [load, i64, ['i64->ptr', robj], 0], 248], 136]
                                                    ],
                                                    [ret, -1]
                                                ],
                                                [
                                                    'let',
                                                    [[np, i64, [call, "rt_w1s_unpack_i64pair", p, dst_end, pobj, robj]]],
                                                    ['if', ['<', np, 0], [ret, -1]],
                                                    ['set!', p, np]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [ret, -1]
                                ]
                            ]
                        ]
                    ]
                ],
                ['if', ['!=', cur, 7], [ret, -1]],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_b_write_elf_raw",
            [[path, val], [chunks, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'if',
                ['!=', ['and', ['val->i64', chunks], 7], 1],
                [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]
            ],
            [
                'let*',
                [
                    [co, i64, ['-', ['val->i64', chunks], 1]],
                    [hdr_w, i64, [load, i64, ['i64->ptr', co], 8]],
                    [tail, val, [load, val, ['i64->ptr', co], 16]]
                ],
                ['if', ['!=', ['and', hdr_w, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[tsz, i64, [sar, hdr_w, 3]]],
                    [
                        'if',
                        ['or', ['<', tsz, 0], ['u>', tsz, 268435456]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let*',
                        [[msz, i64, ['+', tsz, 4096]], [tc, i64, ['tc-load', base]]],
                        [
                            'if',
                            ['==', ['tc-load', sandbox], 2],
                            [
                                'let*',
                                [
                                    [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                    [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', used_sb, mlft], ['u>', msz, ['-', mlft, used_sb]]],
                                    [progn, ['call-void', "rt_sandbox_mem_err"], [ret, [nil]]]
                                ]
                            ]
                        ],
                        [
                            'let',
                            [[buf, i64, [call, "rt_w1s_mmap_anon", msz, 0]]],
                            ['if', ['<=', buf, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, buf],
                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, msz],
                            [
                                'if',
                                ['!=', [call, "rt_w1s_unpack_chunks", buf, tail, ['+', buf, tsz]], 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                    ['sys-void', munmap, buf, msz],
                                    ['call-void', "rt_w1s_io_err"],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'let*',
                                [
                                    [sb, i64, ['tc-load', sandbox]],
                                    [oflags, i64, [call, "rt_w1s_out_oflags", sb]],
                                    [fd, i64, [sys, openat, -100, ['+', ['-', ['val->i64', path], 2], 16], oflags, 493]]
                                ],
                                [
                                    'if',
                                    ['<', fd, 0],
                                    [
                                        progn,
                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                        ['sys-void', munmap, buf, msz],
                                        ['call-void', "rt_w1s_io_err"],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', sb, 2],
                                    [
                                        'let*',
                                        [
                                            [st, ptr, [alloca, 48]],
                                            [src, i64, [call, "rt_w1s_stat_fd", fd, st]],
                                            [mode, i64, ['if', ['<', src, 0], 0, [load, i64, st, 0]]]
                                        ],
                                        [
                                            'if',
                                            ['or', ['<', src, 0], ['!=', ['and', mode, 61440], 32768]],
                                            [
                                                progn,
                                                ['sys-void', close, fd],
                                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                                ['sys-void', munmap, buf, msz],
                                                ['call-void', "rt_w1s_io_err"],
                                                [ret, [nil]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[wrc, i64, [call, "rt_w1s_write_all_chk", fd, buf, tsz]]],
                                    [
                                        'if',
                                        ['==', ['and', oflags, 512], 0],
                                        ['set!', wrc, [call, "rt_w1s_trunc_tail", fd, ['if', ['==', wrc, 0], tsz, 0], wrc]]
                                    ],
                                    ['if', ['==', wrc, 0], ['sys-void', fchmod, fd, 493]],
                                    ['sys-void', close, fd],
                                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                    ['sys-void', munmap, buf, msz],
                                    ['if', ['<', wrc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                    [ret, [true]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_stat",
            [[path, val]],
            '->',
            [val],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                ['if', ['!=', ['and', ['tc-load', 'caps-mask'], 2], 2], ['call-void', "rt_sb_cap_err"]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [st, ptr, [alloca, 48]],
                    [cpath, i64, ['+', ['-', ['val->i64', path], 2], 16]],
                    [rc, i64, [call, "rt_w1s_stat_path", cpath, 0, st]]
                ],
                [
                    'if',
                    ['<', rc, 0],
                    [
                        'if',
                        ['or', ['==', rc, -2], ['==', rc, -20], ['==', rc, -36]],
                        [ret, [nil]],
                        [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [mode, i64, [load, i64, st, 0]],
                        [fsize, i64, [load, i64, st, 8]],
                        [mtime, i64, [load, i64, st, 16]],
                        [dir_v, val, ['if', ['==', ['and', mode, 61440], 16384], [true], [nil]]],
                        [l1, val, [call, "rt_b_cons", dir_v, [nil]]],
                        [l2, val, [call, "rt_b_cons", ['fix-word', [shl, mode, 3]], l1]],
                        [
                            mt_v,
                            val,
                            [
                                'if',
                                ['and', ['>=', mtime, -1152921504606846976], ['<=', mtime, 1152921504606846975]],
                                ['fix-word', [shl, mtime, 3]],
                                [call, "rt_i64_to_val", mtime]
                            ]
                        ],
                        [l3, val, [call, "rt_b_cons", mt_v, l2]],
                        [
                            sz_v,
                            val,
                            [
                                'if',
                                ['and', ['>=', fsize, -1152921504606846976], ['<=', fsize, 1152921504606846975]],
                                ['fix-word', [shl, fsize, 3]],
                                [call, "rt_i64_to_val", fsize]
                            ]
                        ]
                    ],
                    [tailcall, "rt_b_cons", sz_v, l3]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_lstat",
            [[path, val]],
            '->',
            [val],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                ['if', ['!=', ['and', ['tc-load', 'caps-mask'], 2], 2], ['call-void', "rt_sb_cap_err"]]
            ],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [st, ptr, [alloca, 48]],
                    [cpath, i64, ['+', ['-', ['val->i64', path], 2], 16]],
                    [rc, i64, [call, "rt_w1s_stat_path", cpath, 1, st]]
                ],
                [
                    'if',
                    ['<', rc, 0],
                    [
                        'if',
                        ['or', ['==', rc, -2], ['==', rc, -20], ['==', rc, -36]],
                        [ret, [nil]],
                        [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                    ]
                ],
                [
                    'let*',
                    [
                        [mode, i64, [load, i64, st, 0]],
                        [fsize, i64, [load, i64, st, 8]],
                        [mtime, i64, [load, i64, st, 16]],
                        [dir_v, val, ['if', ['==', ['and', mode, 61440], 16384], [true], [nil]]],
                        [l1, val, [call, "rt_b_cons", dir_v, [nil]]],
                        [l2, val, [call, "rt_b_cons", ['fix-word', [shl, mode, 3]], l1]],
                        [
                            mt_v,
                            val,
                            [
                                'if',
                                ['and', ['>=', mtime, -1152921504606846976], ['<=', mtime, 1152921504606846975]],
                                ['fix-word', [shl, mtime, 3]],
                                [call, "rt_i64_to_val", mtime]
                            ]
                        ],
                        [l3, val, [call, "rt_b_cons", mt_v, l2]],
                        [
                            sz_v,
                            val,
                            [
                                'if',
                                ['and', ['>=', fsize, -1152921504606846976], ['<=', fsize, 1152921504606846975]],
                                ['fix-word', [shl, fsize, 3]],
                                [call, "rt_i64_to_val", fsize]
                            ]
                        ]
                    ],
                    [tailcall, "rt_b_cons", sz_v, l3]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_readlink",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let*',
                [
                    [buf, ptr, [alloca, 4096]],
                    [buf_i, i64, ['ptr->i64', buf]],
                    [rc, i64, [sys, readlinkat, -100, ['+', ['-', ['val->i64', path], 2], 16], buf_i, 4096]]
                ],
                ['if', ['or', ['<', rc, 0], ['>=', rc, 4096]], [ret, [nil]]],
                [ret, [call, "rt_w1s_str_from_buf", buf_i, rc]]
            ]
        ],
        [
            routine,
            "rt_b_sys_getcwd",
            nil,
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            [
                'let*',
                [[buf, ptr, [alloca, 4096]], [buf_i, i64, ['ptr->i64', buf]], [rc, i64, [sys, getcwd, buf_i, 4096]]],
                [
                    'if',
                    ['or', ['<', rc, 2], ['!=', [zext, i64, [load, i8, buf, 0]], 47]],
                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                ],
                [ret, [call, "rt_w1s_str_from_buf", buf_i, ['-', rc, 1]]]
            ]
        ],
        [
            routine,
            "rt_b_write_stdout",
            [[s, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 1],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let*',
                    [
                        [so, i64, ['-', ws, 2]],
                        [slen, i64, [load, i64, ['i64->ptr', so], 8]],
                        [wrc, i64, [call, "rt_w1s_write_all_chk", 1, ['+', so, 16], slen]]
                    ],
                    ['if', ['<', wrc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [ret, [true]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_fd_read_bytes",
            [[fdv, val], [nv, val]],
            '->',
            [val],
            [
                'let*',
                [[fd, i64, [call, "rt_val_to_raw_i64", fdv]], [max_n, i64, [call, "rt_val_to_raw_i64", nv]]],
                ['call-void', "rt_w1s_chk_cap", ['if', ['u<=', fd, 2], 1, 3]],
                [
                    'if',
                    ['or', ['<', fd, 0], ['>', fd, 2147483647]],
                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['or', ['<', max_n, 0], ['u>', max_n, 268435456]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    'if',
                    ['==', max_n, 0],
                    [
                        'let*',
                        [[raw, i64, [call, "rt_alloc", 16]], [pp, ptr, ['i64->ptr', raw]]],
                        [store, i64, pp, 0, ['or', [shl, 16, 8], 248]],
                        [store, i64, pp, 8, 0],
                        [ret, ['i64->val', ['or', raw, 5]]]
                    ]
                ],
                [
                    'if',
                    ['<=', max_n, 4096],
                    [
                        'let',
                        [[sbuf, i64, ['ptr->i64', [alloca, 4096]]], [r, i64, -4]],
                        [while, ['==', r, -4], ['set!', r, [call, "rt_pal_read", fd, sbuf, max_n]]],
                        ['if', ['<', r, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                        [
                            'let*',
                            [
                                [totb, i64, ['and', ['+', ['+', 16, r], 7], -8]],
                                [raw, i64, [call, "rt_alloc", totb]],
                                [pp, ptr, ['i64->ptr', raw]]
                            ],
                            [store, i64, pp, 0, ['or', [shl, totb, 8], 248]],
                            [store, i64, pp, 8, r],
                            [
                                'if',
                                ['>', r, 0],
                                [
                                    progn,
                                    [store, i64, pp, ['-', totb, 8], 0],
                                    [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', sbuf], r]
                                ]
                            ],
                            [ret, ['i64->val', ['or', raw, 5]]]
                        ]
                    ]
                ],
                [
                    'let*',
                    [[sz, i64, ['and', ['+', max_n, 4095], -4096]], [tc, i64, ['tc-load', base]]],
                    [
                        'if',
                        ['==', ['tc-load', sandbox], 2],
                        [
                            'let*',
                            [
                                [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                            ],
                            [
                                'if',
                                ['or', ['u>', used_sb, mlft], ['u>', sz, ['-', mlft, used_sb]]],
                                [progn, ['call-void', "rt_sandbox_mem_err"], [ret, [nil]]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[buf, i64, [call, "rt_pal_mmap_anon", sz]]],
                        [
                            'if',
                            ['or', ['<=', buf, 0], ['u>', buf, -4096]],
                            [progn, ['call-void', "rt_gc_oom"], [ret, [nil]]]
                        ],
                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, buf],
                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, sz],
                        [
                            'let',
                            [[r, i64, -4]],
                            [while, ['==', r, -4], ['set!', r, [call, "rt_pal_read", fd, buf, max_n]]],
                            [
                                'if',
                                ['<', r, 0],
                                [
                                    progn,
                                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                    [call, "rt_pal_munmap", buf, sz],
                                    ['call-void', "rt_w1s_io_err"],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'let',
                                [[totb, i64, ['and', ['+', ['+', 16, r], 7], -8]]],
                                [
                                    'if',
                                    ['==', ['tc-load', sandbox], 2],
                                    [
                                        'let*',
                                        [
                                            [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                            [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                                        ],
                                        [
                                            'if',
                                            ['or', ['u>', used_sb, mlft], ['u>', ['+', sz, totb], ['-', mlft, used_sb]]],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                                [call, "rt_pal_munmap", buf, sz],
                                                ['call-void', "rt_sandbox_mem_err"],
                                                [ret, [nil]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let*',
                                    [[raw, i64, [call, "rt_alloc", totb]], [pp, ptr, ['i64->ptr', raw]]],
                                    [store, i64, pp, 0, ['or', [shl, totb, 8], 248]],
                                    [store, i64, pp, 8, r],
                                    [
                                        'if',
                                        ['>', r, 0],
                                        [
                                            progn,
                                            [store, i64, pp, ['-', totb, 8], 0],
                                            [memcpy, ['i64->ptr', ['+', raw, 16]], ['i64->ptr', buf], r]
                                        ]
                                    ],
                                    [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                    [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                    [call, "rt_pal_munmap", buf, sz],
                                    [ret, ['i64->val', ['or', raw, 5]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_fd_write_bytes",
            [[fdv, val], [buf, val], [offv, val], [lenv, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [fd, i64, [call, "rt_val_to_raw_i64", fdv]],
                    [off, i64, [call, "rt_val_to_raw_i64", offv]],
                    [n, i64, [call, "rt_val_to_raw_i64", lenv]]
                ],
                ['call-void', "rt_w1s_chk_cap", ['if', ['u<=', fd, 2], 1, 5]],
                [
                    'if',
                    ['or', ['<', fd, 0], ['>', fd, 2147483647]],
                    [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [[w, i64, ['val->i64', buf]], [tg, i64, ['and', w, 7]], [obj, i64, 0]],
                    [
                        'if',
                        ['==', tg, 2],
                        ['set!', obj, ['-', w, 2]],
                        [
                            'if',
                            ['==', tg, 5],
                            [
                                'let',
                                [[o5, i64, ['-', w, 5]]],
                                [
                                    'if',
                                    ['==', ['and', [load, i64, ['i64->ptr', o5], 0], 248], 248],
                                    ['set!', obj, o5],
                                    [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                                ]
                            ],
                            [progn, ['call-void', "rt_err_type"], [ret, [nil]]]
                        ]
                    ],
                    [
                        'let',
                        [[blen, i64, [load, i64, ['i64->ptr', obj], 8]]],
                        [
                            'if',
                            ['or', ['<', off, 0], ['<', n, 0], ['>', off, blen], ['>', n, ['-', blen, off]]],
                            [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                        ],
                        [
                            'let',
                            [[sent, i64, 0]],
                            [
                                while,
                                ['<', sent, n],
                                [
                                    'let',
                                    [[wrc, i64, [call, "rt_pal_write", fd, ['+', ['+', obj, 16], ['+', off, sent]], ['-', n, sent]]]],
                                    ['if', ['==', wrc, -4], [continue]],
                                    ['if', ['<=', wrc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                    ['set!', sent, ['+', sent, wrc]]
                                ]
                            ],
                            [tailcall, "rt_i64_to_val", sent]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_sys_mkdir",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let',
                [[rc, i64, [sys, mkdirat, -100, ['+', ['-', ['val->i64', path], 2], 16], 493]]],
                [ret, ['if', ['or', ['==', rc, 0], ['==', rc, -17]], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_sys_rename",
            [[src, val], [dst, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            ['call-void', "rt_w1s_str_check_no_nul", src],
            ['call-void', "rt_w1s_str_check_no_nul", dst],
            [
                'let',
                [
                    [
                        rc,
                        i64,
                        [
                            sys,
                            renameat,
                            -100,
                            ['+', ['-', ['val->i64', src], 2], 16],
                            -100,
                            ['+', ['-', ['val->i64', dst], 2], 16]
                        ]
                    ]
                ],
                [ret, ['if', ['==', rc, 0], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_sys_unlink",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 4],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [
                'let',
                [[rc, i64, [sys, unlinkat, -100, ['+', ['-', ['val->i64', path], 2], 16], 0]]],
                [ret, ['if', ['==', rc, 0], [true], [nil]]]
            ]
        ],
        [
            routine,
            "rt_b_sys_readdir",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 2],
            ['call-void', "rt_w1s_str_check_no_nul", path],
            [impl, [apple, [tailcall, "rt_pal_dir_list", ['+', ['-', ['val->i64', path], 2], 16]]], [portable]],
            [
                'let*',
                [
                    [oflags, i64, ['if', ['==', ['arch-id'], 1], 540672, 589824]],
                    [fd, i64, [sys, openat, -100, ['+', ['-', ['val->i64', path], 2], 16], oflags, 0]]
                ],
                ['if', ['<', fd, 0], [ret, [nil]]],
                [
                    'let',
                    [[tc, i64, ['tc-load', base]], [buf_i, i64, ['ptr->i64', [alloca, 4096]]], [acc, val, [nil]]],
                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let',
                            [[nread, i64, [sys, getdents64, fd, buf_i, 4096]]],
                            ['if', ['==', nread, -4], [continue]],
                            ['if', ['<=', nread, 0], [break]],
                            [
                                'let',
                                [[pos, i64, 0]],
                                [
                                    while,
                                    ['<', pos, nread],
                                    [
                                        'let*',
                                        [
                                            [ent, i64, ['+', buf_i, pos]],
                                            [b0, i64, [zext, i64, [load, i8, ['i64->ptr', ent], 16]]],
                                            [b1, i64, [zext, i64, [load, i8, ['i64->ptr', ent], 17]]],
                                            [reclen, i64, ['or', b0, [shl, b1, 8]]]
                                        ],
                                        ['if', ['<=', reclen, 0], [break]],
                                        ['set!', pos, ['+', pos, reclen]],
                                        [
                                            'let*',
                                            [
                                                [name_p, i64, ['+', ent, 19]],
                                                [c0, i64, [zext, i64, [load, i8, ['i64->ptr', name_p], 0]]],
                                                [skip, i64, 0]
                                            ],
                                            [
                                                'if',
                                                ['==', c0, 46],
                                                [
                                                    'let',
                                                    [[c1, i64, [zext, i64, [load, i8, ['i64->ptr', name_p], 1]]]],
                                                    [
                                                        'if',
                                                        ['==', c1, 0],
                                                        ['set!', skip, 1],
                                                        [
                                                            'if',
                                                            ['and', ['==', c1, 46], ['==', [zext, i64, [load, i8, ['i64->ptr', name_p], 2]], 0]],
                                                            ['set!', skip, 1]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['==', skip, 0],
                                                [
                                                    'let',
                                                    [[s, val, [call, "rt_w1s_str_from_cstr", name_p]]],
                                                    ['set!', acc, [call, "rt_b_cons", s, acc]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                    ['sys-void', close, fd],
                    [ret, acc]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_close_gt2",
            [[fd, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['>', fd, 2], ['sys-void', close, fd]]
        ],
        [
            routine,
            "rt_w1s_exec_fail_p",
            [[rc, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'if',
                ['or', ['==', rc, -2], ['==', rc, -13], ['==', rc, -8], ['==', rc, -20], ['==', rc, -40]],
                [ret, 1]
            ],
            [
                'if',
                ['or', ['==', rc, -36], ['==', rc, -21], ['==', rc, -7], ['==', rc, -26], ['==', rc, -5]],
                [ret, 1]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_w1s_exec_fail_text",
            [[buf, i64], [cap, i64], [cmd0, i64]],
            '->',
            [i64],
            [attrs, noguard, 'no-tc'],
            [
                'let',
                [[clen, i64, 0], [has_slash, i64, 0], [n, i64, 0]],
                [
                    while,
                    ['<', clen, 4096],
                    [
                        'let',
                        [[c, i64, [zext, i64, [load, i8, ['i64->ptr', cmd0], clen]]]],
                        ['if', ['==', c, 0], [break]],
                        ['if', ['==', c, 47], ['set!', has_slash, 1]]
                    ],
                    ['set!', clen, ['+', clen, 1]]
                ],
                [
                    'let*',
                    [
                        [pre, i64, ['-', ['val->i64', [data, "rt_d_w1s_sexec_pre"]], 2]],
                        [
                            post,
                            i64,
                            [
                                '-',
                                [
                                    'val->i64',
                                    ['if', ['!=', has_slash, 0], [data, "rt_d_w1s_sexec_post2"], [data, "rt_d_w1s_sexec_post"]]
                                ],
                                2
                            ]
                        ],
                        [prel, i64, [load, i64, ['i64->ptr', pre], 8]],
                        [postl, i64, [load, i64, ['i64->ptr', post], 8]]
                    ],
                    ['if', ['>', ['+', ['+', prel, clen], ['+', postl, 1]], cap], [ret, 0]],
                    [memcpy, ['i64->ptr', buf], ['i64->ptr', ['+', pre, 16]], prel],
                    ['set!', n, prel],
                    [memcpy, ['i64->ptr', ['+', buf, n]], ['i64->ptr', cmd0], clen],
                    ['set!', n, ['+', n, clen]],
                    [memcpy, ['i64->ptr', ['+', buf, n]], ['i64->ptr', ['+', post, 16]], postl],
                    ['set!', n, ['+', n, postl]],
                    [store, i8, ['i64->ptr', ['+', buf, n]], 0, [trunc, i8, 10]],
                    [ret, ['+', n, 1]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_exec_try_pfx",
            [[pfx, val], [cmd_cstr, i64], [pbuf, i64], [av_ptr, i64], [envp, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let*',
                [
                    [po, i64, ['-', ['val->i64', pfx], 2]],
                    [plen, i64, [load, i64, ['i64->ptr', po], 8]],
                    [clen, i64, 0]
                ],
                [
                    while,
                    ['!=', [zext, i64, [load, i8, ['i64->ptr', cmd_cstr], clen]], 0],
                    ['set!', clen, ['+', clen, 1]]
                ],
                ['if', ['u>=', ['+', plen, clen, 1], 512], [ret]],
                [memcpy, ['i64->ptr', pbuf], ['i64->ptr', ['+', po, 16]], plen],
                [memcpy, ['i64->ptr', ['+', pbuf, plen]], ['i64->ptr', cmd_cstr], ['+', clen, 1]],
                ['sys-void', execve, pbuf, av_ptr, envp]
            ]
        ],
        [
            routine,
            "rt_b_sys_exec",
            [[argv, val], [stdin_str, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 16],
            [
                'if',
                ['!=', ['and', ['val->i64', stdin_str], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'if',
                ['!=', ['and', ['val->i64', argv], 7], 1],
                [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]
            ],
            [
                'let',
                [[av_buf, i64, ['ptr->i64', [alloca, 2064]]], [cur, val, argv], [argc, i64, 0]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['if', ['>=', argc, 256], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let',
                        [[elem, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                        ['call-void', "rt_w1s_str_check_no_nul", elem],
                        [storex, i64, ['i64->ptr', av_buf], argc, 8, 0, ['+', ['-', ['val->i64', elem], 2], 16]],
                        ['set!', argc, ['+', argc, 1]],
                        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                    ]
                ],
                ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
                [storex, i64, ['i64->ptr', av_buf], argc, 8, 0, 0],
                [
                    'let*',
                    [
                        [p1, i64, ['ptr->i64', [alloca, 8]]],
                        [p2, i64, ['ptr->i64', [alloca, 8]]],
                        [p3, i64, ['ptr->i64', [alloca, 8]]],
                        [r1, i64, [sys, pipe2, p1, 524288]]
                    ],
                    ['if', ['<', r1, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                    [
                        'let',
                        [[r2, i64, [sys, pipe2, p2, 524288]]],
                        [
                            'if',
                            ['<', r2, 0],
                            [
                                progn,
                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p1], 0]]],
                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p1], 4]]],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [[r3, i64, [sys, pipe2, p3, 524288]]],
                        [
                            'if',
                            ['<', r3, 0],
                            [
                                progn,
                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p1], 0]]],
                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p1], 4]]],
                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p2], 0]]],
                                ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p2], 4]]],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ]
                    ],
                    [
                        'let*',
                        [
                            [in_rd, i64, [sext, i64, [load, i32, ['i64->ptr', p1], 0]]],
                            [in_wr, i64, [sext, i64, [load, i32, ['i64->ptr', p1], 4]]],
                            [out_rd, i64, [sext, i64, [load, i32, ['i64->ptr', p2], 0]]],
                            [out_wr, i64, [sext, i64, [load, i32, ['i64->ptr', p2], 4]]],
                            [err_rd, i64, [sext, i64, [load, i32, ['i64->ptr', p3], 0]]],
                            [err_wr, i64, [sext, i64, [load, i32, ['i64->ptr', p3], 4]]],
                            [pid, i64, [sys, clone, 17, 0, 0, 0, 0]]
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
                                        err_wr
                                    ]
                                ],
                                [
                                    'if',
                                    ['!=', [call, "rt_w1s_exec_fail_p", pid], 0],
                                    [
                                        'let*',
                                        [
                                            [mb, i64, ['ptr->i64', [alloca, 4608]]],
                                            [ml, i64, [call, "rt_w1s_exec_fail_text", mb, 4608, [load, i64, ['i64->ptr', av_buf], 0]]]
                                        ],
                                        ['sys-void', close, in_rd],
                                        ['sys-void', close, in_wr],
                                        ['sys-void', close, out_rd],
                                        ['sys-void', close, out_wr],
                                        ['sys-void', close, err_rd],
                                        ['sys-void', close, err_wr],
                                        [
                                            'let*',
                                            [
                                                [err_s, val, [call, "rt_w1s_str_from_buf", mb, ml]],
                                                [l1, val, [call, "rt_b_cons", err_s, [nil]]],
                                                [l2, val, [call, "rt_b_cons", [data, "rt_d_empty"], l1]]
                                            ],
                                            [ret, [call, "rt_b_cons", ['fix-word', [shl, 127, 3]], l2]]
                                        ]
                                    ]
                                ]
                            ],
                            [portable]
                        ],
                        [
                            'if',
                            ['<', pid, 0],
                            [
                                progn,
                                ['sys-void', close, in_rd],
                                ['sys-void', close, in_wr],
                                ['sys-void', close, out_rd],
                                ['sys-void', close, out_wr],
                                ['sys-void', close, err_rd],
                                ['sys-void', close, err_wr],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'if',
                            ['==', pid, 0],
                            [
                                'let',
                                [
                                    [cmd0, i64, [load, i64, ['i64->ptr', av_buf], 0]],
                                    [envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]],
                                    [pbuf, i64, ['ptr->i64', [alloca, 512]]]
                                ],
                                ['call-void', "rt_w1s_sig_dfl_child"],
                                ['if', ['!=', in_rd, 0], ['sys-void', dup3, in_rd, 0, 0]],
                                ['if', ['!=', out_wr, 1], ['sys-void', dup3, out_wr, 1, 0]],
                                ['if', ['!=', err_wr, 2], ['sys-void', dup3, err_wr, 2, 0]],
                                ['call-void', "rt_w1s_close_gt2", in_rd],
                                ['call-void', "rt_w1s_close_gt2", in_wr],
                                ['call-void', "rt_w1s_close_gt2", out_rd],
                                ['call-void', "rt_w1s_close_gt2", out_wr],
                                ['call-void', "rt_w1s_close_gt2", err_rd],
                                ['call-void', "rt_w1s_close_gt2", err_wr],
                                [
                                    'let',
                                    [[has_slash, i64, 0], [clen, i64, 0]],
                                    [
                                        while,
                                        ['and', ['<', clen, 480], ['!=', [zext, i64, [load, i8, ['i64->ptr', cmd0], clen]], 0]],
                                        ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', cmd0], clen]], 47], ['set!', has_slash, 1]],
                                        ['set!', clen, ['+', clen, 1]]
                                    ],
                                    [
                                        'if',
                                        ['!=', has_slash, 0],
                                        ['sys-void', execve, cmd0, av_buf, envp],
                                        [
                                            'if',
                                            ['>', clen, 0],
                                            [
                                                progn,
                                                ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_usrbin"], cmd0, pbuf, av_buf, envp],
                                                ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_bin"], cmd0, pbuf, av_buf, envp],
                                                ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_usrlocbin"], cmd0, pbuf, av_buf, envp]
                                            ]
                                        ]
                                    ],
                                    ['call-void', "rt_write_cstr", 2, [data, "rt_d_w1s_sexec_pre"]],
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
                        ['sys-void', close, err_wr],
                        [
                            'let*',
                            [
                                [sobj0, i64, ['-', ['val->i64', stdin_str], 2]],
                                [sin_len, i64, [load, i64, ['i64->ptr', sobj0], 8]],
                                [sin_off, i64, 0],
                                [in_open, i64, 0],
                                [out_open, i64, 1],
                                [err_open, i64, 1],
                                [out_buf, i64, [call, "rt_w1s_mmap_anon", 65536, 0]],
                                [out_used, i64, 0],
                                [out_cap, i64, 65536],
                                [err_buf, i64, [call, "rt_w1s_mmap_anon", 65536, 0]],
                                [err_used, i64, 0],
                                [err_cap, i64, 65536],
                                [grow_rc, i64, 0],
                                [pfd, i64, ['ptr->i64', [alloca, 24]]],
                                [wst, i64, ['ptr->i64', [alloca, 8]]]
                            ],
                            [
                                'if',
                                ['>', sin_len, 0],
                                [progn, ['sys-void', fcntl, in_wr, 4, 2048], ['set!', in_open, 1]],
                                ['sys-void', close, in_wr]
                            ],
                            [
                                'if',
                                ['or', ['<=', out_buf, 0], ['<=', err_buf, 0]],
                                ['set!', grow_rc, -1],
                                [
                                    while,
                                    ['!=', ['or', out_open, err_open, in_open], 0],
                                    [store, i32, ['i64->ptr', pfd], 0, [trunc, i32, ['if', ['!=', out_open, 0], out_rd, -1]]],
                                    [store, i16, ['i64->ptr', pfd], 4, [trunc, i16, ['if', ['!=', out_open, 0], 1, 0]]],
                                    [store, i16, ['i64->ptr', pfd], 6, [trunc, i16, 0]],
                                    [store, i32, ['i64->ptr', pfd], 8, [trunc, i32, ['if', ['!=', err_open, 0], err_rd, -1]]],
                                    [store, i16, ['i64->ptr', pfd], 12, [trunc, i16, ['if', ['!=', err_open, 0], 1, 0]]],
                                    [store, i16, ['i64->ptr', pfd], 14, [trunc, i16, 0]],
                                    [store, i32, ['i64->ptr', pfd], 16, [trunc, i32, ['if', ['!=', in_open, 0], in_wr, -1]]],
                                    [store, i16, ['i64->ptr', pfd], 20, [trunc, i16, ['if', ['!=', in_open, 0], 4, 0]]],
                                    [store, i16, ['i64->ptr', pfd], 22, [trunc, i16, 0]],
                                    [
                                        'let',
                                        [[prc, i64, [sys, ppoll, pfd, 3, 0, 0, 8]]],
                                        ['if', ['==', prc, -4], [continue]],
                                        ['if', ['<', prc, 0], [break]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', in_open, 0],
                                                ['!=', ['and', [zext, i64, [load, i16, ['i64->ptr', pfd], 22]], 65535], 0]
                                            ],
                                            [
                                                'let',
                                                [[rem_in, i64, ['-', sin_len, sin_off]]],
                                                [
                                                    'if',
                                                    ['<=', rem_in, 0],
                                                    [progn, ['sys-void', close, in_wr], ['set!', in_open, 0]],
                                                    [
                                                        'let',
                                                        [[wrc, i64, [sys, write, in_wr, ['+', ['-', ['val->i64', stdin_str], 2], 16, sin_off], rem_in]]],
                                                        [
                                                            'if',
                                                            ['and', ['!=', wrc, -4], ['!=', wrc, -11]],
                                                            [
                                                                'if',
                                                                ['<=', wrc, 0],
                                                                [progn, ['sys-void', close, in_wr], ['set!', in_open, 0]],
                                                                [
                                                                    progn,
                                                                    ['set!', sin_off, ['+', sin_off, wrc]],
                                                                    ['if', ['u>=', sin_off, sin_len], [progn, ['sys-void', close, in_wr], ['set!', in_open, 0]]]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', out_open, 0],
                                                ['!=', ['and', [zext, i64, [load, i16, ['i64->ptr', pfd], 6]], 65535], 0]
                                            ],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['u>', ['+', out_used, 4096], out_cap],
                                                    [
                                                        'let',
                                                        [[nb, i64, [call, "rt_w1s_grow_buf", out_buf, out_used, out_cap, err_cap]]],
                                                        ['if', ['<=', nb, 0], [progn, ['set!', grow_rc, nb], [break]]],
                                                        ['set!', out_buf, nb],
                                                        ['set!', out_cap, [shl, out_cap, 1]]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[rrc, i64, [sys, read, out_rd, ['+', out_buf, out_used], 4096]]],
                                                    [
                                                        'if',
                                                        ['!=', rrc, -4],
                                                        [
                                                            'if',
                                                            ['<=', rrc, 0],
                                                            [progn, ['sys-void', close, out_rd], ['set!', out_open, 0]],
                                                            ['set!', out_used, ['+', out_used, rrc]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['!=', err_open, 0],
                                                ['!=', ['and', [zext, i64, [load, i16, ['i64->ptr', pfd], 14]], 65535], 0]
                                            ],
                                            [
                                                progn,
                                                [
                                                    'if',
                                                    ['u>', ['+', err_used, 4096], err_cap],
                                                    [
                                                        'let',
                                                        [[nb, i64, [call, "rt_w1s_grow_buf", err_buf, err_used, err_cap, out_cap]]],
                                                        ['if', ['<=', nb, 0], [progn, ['set!', grow_rc, nb], [break]]],
                                                        ['set!', err_buf, nb],
                                                        ['set!', err_cap, [shl, err_cap, 1]]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[rrc, i64, [sys, read, err_rd, ['+', err_buf, err_used], 4096]]],
                                                    [
                                                        'if',
                                                        ['!=', rrc, -4],
                                                        [
                                                            'if',
                                                            ['<=', rrc, 0],
                                                            [progn, ['sys-void', close, err_rd], ['set!', err_open, 0]],
                                                            ['set!', err_used, ['+', err_used, rrc]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            ['if', ['!=', in_open, 0], ['sys-void', close, in_wr]],
                            ['if', ['!=', out_open, 0], ['sys-void', close, out_rd]],
                            ['if', ['!=', err_open, 0], ['sys-void', close, err_rd]],
                            [
                                'if',
                                ['<', grow_rc, 0],
                                [
                                    progn,
                                    ['sys-void', kill, pid, 9],
                                    [while, ['==', [sys, wait4, pid, wst, 0, 0], -4], ['set!', grow_rc, grow_rc]],
                                    ['if', ['>', out_buf, 0], ['sys-void', munmap, out_buf, out_cap]],
                                    ['if', ['>', err_buf, 0], ['sys-void', munmap, err_buf, err_cap]],
                                    ['if', ['==', grow_rc, -2], ['call-void', "rt_w1s_fatal_sb_mem"], ['call-void', "rt_w1s_io_err"]],
                                    [ret, [nil]]
                                ]
                            ],
                            [store, i64, ['i64->ptr', wst], 0, 0],
                            [while, ['==', [sys, wait4, pid, wst, 0, 0], -4], ['set!', pid, pid]],
                            [
                                'let*',
                                [
                                    [status, i64, ['and', [sext, i64, [load, i32, ['i64->ptr', wst], 0]], 65535]],
                                    [sig, i64, ['and', status, 127]],
                                    [code, i64, ['if', ['==', sig, 0], ['and', [shr, status, 8], 255], ['-', 0, sig]]]
                                ],
                                [
                                    'if',
                                    ['or', ['u>', out_used, 536870880], ['u>', err_used, 536870880]],
                                    [
                                        progn,
                                        ['if', ['>', out_buf, 0], ['sys-void', munmap, out_buf, out_cap]],
                                        ['if', ['>', err_buf, 0], ['sys-void', munmap, err_buf, err_cap]],
                                        ['call-void', "rt_prim_oob"],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['==', ['tc-load', sandbox], 2],
                                    [
                                        'let*',
                                        [
                                            [tc, i64, ['tc-load', base]],
                                            [need, i64, ['+', out_used, err_used, 256]],
                                            [used_sb, i64, ['-', ['hp-get'], [load, i64, ['i64->ptr', ['+', tc, 408]], 0]]],
                                            [mlft, i64, [load, i64, ['i64->ptr', ['+', tc, 336]], 0]]
                                        ],
                                        [
                                            'if',
                                            ['or', ['u>', used_sb, mlft], ['u>', need, ['-', mlft, used_sb]]],
                                            [
                                                progn,
                                                ['if', ['>', out_buf, 0], ['sys-void', munmap, out_buf, out_cap]],
                                                ['if', ['>', err_buf, 0], ['sys-void', munmap, err_buf, err_cap]],
                                                ['call-void', "rt_w1s_fatal_sb_mem"],
                                                [ret, [nil]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[tc, i64, ['tc-load', base]]],
                                    [
                                        'if',
                                        ['and', ['==', err_used, 0], ['>', err_buf, 0]],
                                        [progn, ['sys-void', munmap, err_buf, err_cap], ['set!', err_buf, 0]]
                                    ],
                                    [
                                        'if',
                                        ['>', out_buf, 0],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, out_buf],
                                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, out_cap]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['>', err_buf, 0],
                                        [
                                            progn,
                                            [store, i64, ['i64->ptr', ['+', tc, 65504]], 0, err_buf],
                                            [store, i64, ['i64->ptr', ['+', tc, 65512]], 0, err_cap]
                                        ]
                                    ],
                                    [
                                        'let',
                                        [[out_s, val, [call, "rt_w1s_str_from_buf", out_buf, out_used]]],
                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                        ['if', ['>', out_buf, 0], ['sys-void', munmap, out_buf, out_cap]],
                                        [
                                            'let',
                                            [
                                                [
                                                    err_s,
                                                    val,
                                                    ['if', ['==', err_used, 0], [data, "rt_d_empty"], [call, "rt_w1s_str_from_buf", err_buf, err_used]]
                                                ]
                                            ],
                                            [store, i64, ['i64->ptr', ['+', tc, 65504]], 0, 0],
                                            [store, i64, ['i64->ptr', ['+', tc, 65512]], 0, 0],
                                            ['if', ['>', err_buf, 0], ['sys-void', munmap, err_buf, err_cap]],
                                            [
                                                'let*',
                                                [[l1, val, [call, "rt_b_cons", err_s, [nil]]], [l2, val, [call, "rt_b_cons", out_s, l1]]],
                                                [tailcall, "rt_b_cons", ['fix-word', [shl, code, 3]], l2]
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
    ].

%% Returns Wave 1 System Unix domain socket builtins (listen/connect/accept/read-line/write/close)
%% with a lock-protected FD table, capability checks, and ppoll-based bounded timeouts.
xa_air_rt_w1s_unix_routines() ->
    [
        [routine, "rt_w1s_ux_sb_chk", nil, '->', nil, [attrs, noguard], [tailcall, "rt_w1s_chk_cap", 8]],
        [
            routine,
            "rt_w1s_ux_lock",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [lp, ptr, ['i64->ptr', ['sym-addr', "rt_ux_fd_lock"]]],
                    [lkp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, lp, 0, 0, 1], ['if', ok, [break]]],
                    ['spin-hint']
                ],
                [store, i64, lkp, 0, ['or', [load, i64, lkp, 0], 16]]
            ]
        ],
        [
            routine,
            "rt_w1s_ux_unlock",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [[lkp, ptr, ['i64->ptr', ['+', ['tc-load', base], 432]]]],
                [store, i64, lkp, 0, ['and', [load, i64, lkp, 0], -17]],
                ['store-rel', i64, ['i64->ptr', ['sym-addr', "rt_ux_fd_lock"]], 0, 0]
            ]
        ],
        [
            routine,
            "rt_w1s_ux_fd_publish",
            [[fd, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'if',
                ['or', ['<', fd, 0], ['u>=', fd, 4096]],
                [progn, ['if', ['>=', fd, 0], ['sys-void', close, fd]], [ret, [nil]]]
            ],
            ['call-void', "rt_w1s_ux_lock"],
            [
                'let*',
                [[gp, ptr, ['i64->ptr', ['sym-addr', "rt_ux_fd_generation"]]], [gen, i64, [load, i64, gp, 0]]],
                [
                    'if',
                    ['u>=', gen, 281474976710655],
                    [progn, ['call-void', "rt_w1s_ux_unlock"], ['sys-void', close, fd], [ret, [nil]]]
                ],
                ['set!', gen, ['+', gen, 1]],
                [store, i64, gp, 0, gen],
                [
                    'let',
                    [[handle, i64, ['or', [shl, gen, 12], fd]]],
                    [storex, i64, ['i64->ptr', ['sym-addr', "rt_unix_fd_tab"]], fd, 8, 0, handle],
                    ['call-void', "rt_w1s_ux_unlock"],
                    [ret, ['fix-word', [shl, handle, 3]]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_ux_fd_get",
            [[handle_i, i64], [remove_p, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<', handle_i, 4096], [ret, -1]],
            [
                'let',
                [[fd, i64, ['and', handle_i, 4095]]],
                ['call-void', "rt_w1s_ux_lock"],
                [
                    'let*',
                    [[tab, ptr, ['i64->ptr', ['sym-addr', "rt_unix_fd_tab"]]], [cur, i64, [loadx, i64, tab, fd, 8, 0]]],
                    ['if', ['!=', cur, handle_i], [progn, ['call-void', "rt_w1s_ux_unlock"], [ret, -1]]],
                    [
                        'if',
                        ['!=', remove_p, 0],
                        [progn, [storex, i64, tab, fd, 8, 0, 0], ['call-void', "rt_w1s_ux_unlock"], [ret, fd]],
                        ['let', [[dupfd, i64, [sys, fcntl, fd, 1030, 0]]], ['call-void', "rt_w1s_ux_unlock"], [ret, dupfd]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_fill_sockaddr",
            [[addr, i64], [path, val]],
            '->',
            nil,
            [attrs, noguard],
            [memset, ['i64->ptr', addr], 0, 112],
            [store, i16, ['i64->ptr', addr], 0, [trunc, i16, 1]],
            [
                'let*',
                [[po, i64, ['-', ['val->i64', path], 2]], [slen, i64, [load, i64, ['i64->ptr', po], 8]]],
                ['if', ['>', slen, 0], [memcpy, ['i64->ptr', ['+', addr, 2]], ['i64->ptr', ['+', po, 16]], slen]]
            ]
        ],
        [
            routine,
            "rt_w1s_now_ns",
            nil,
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [[ts, ptr, [alloca, 16]], [rc, i64, [sys, clock_gettime, 1, ['ptr->i64', ts]]]],
                ['if', ['<', rc, 0], [ret, rc]],
                [ret, ['+', ['*', [load, i64, ts, 0], 1000000000], [load, i64, ts, 8]]]
            ]
        ],
        [
            routine,
            "rt_w1s_ppoll_fd",
            [[fd, i64], [events, i64], [tmo_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[pfd, ptr, [alloca, 8]], [ts, ptr, [alloca, 16]]],
                [store, i32, pfd, 0, [trunc, i32, fd]],
                [store, i16, pfd, 4, [trunc, i16, events]],
                [store, i16, pfd, 6, [trunc, i16, 0]],
                [store, i64, ts, 0, [sdiv, tmo_ns, 1000000000]],
                [store, i64, ts, 8, [srem, tmo_ns, 1000000000]],
                [ret, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]
            ]
        ],
        [
            routine,
            "rt_b_unix_listen",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[w, i64, ['val->i64', path]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', w, 2]], 8]]],
                    ['if', ['or', ['<', slen, 1], ['>', slen, 107]], [ret, [nil]]],
                    ['call-void', "rt_w1s_str_check_no_nul", path],
                    [
                        'let',
                        [[sfd, i64, [sys, socket, 1, 524289, 0]]],
                        ['if', ['<', sfd, 0], [ret, [nil]]],
                        ['if', ['u>=', sfd, 4096], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                        [
                            'let',
                            [
                                [sa, i64, ['ptr->i64', [alloca, 112]]],
                                [st, ptr, [alloca, 48]],
                                [path_cstr, i64, ['+', ['-', ['val->i64', path], 2], 16]]
                            ],
                            ['call-void', "rt_w1s_fill_sockaddr", sa, path],
                            ['if', ['<', [sys, bind, sfd, sa, 110], 0], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                            [
                                'if',
                                ['<', [call, "rt_w1s_stat_path", path_cstr, 1, st], 0],
                                [progn, ['sys-void', close, sfd], [ret, [nil]]]
                            ],
                            [
                                'let*',
                                [[mode, i64, [load, i64, st, 0]], [ino, i64, [load, i64, st, 24]], [dev, i64, [load, i64, st, 32]]],
                                ['if', ['!=', ['and', mode, 61440], 49152], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                                [
                                    'if',
                                    ['or', ['<', [sys, fchmodat, -100, path_cstr, 384, 0], 0], ['<', [sys, listen, sfd, 16], 0]],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['==', [call, "rt_w1s_stat_path", path_cstr, 1, st], 0],
                                            [
                                                'let',
                                                [
                                                    [cur_mode, i64, [load, i64, st, 0]],
                                                    [cur_ino, i64, [load, i64, st, 24]],
                                                    [cur_dev, i64, [load, i64, st, 32]]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['==', ['and', cur_mode, 61440], 49152], ['==', cur_ino, ino], ['==', cur_dev, dev]],
                                                    ['sys-void', unlinkat, -100, path_cstr, 0]
                                                ]
                                            ]
                                        ],
                                        ['sys-void', close, sfd],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[pub, val, [call, "rt_w1s_ux_fd_publish", sfd]]],
                                    [
                                        'if',
                                        ['==', ['val->i64', pub], 7],
                                        [
                                            'let',
                                            [[pc2, i64, ['+', ['-', ['val->i64', path], 2], 16]]],
                                            [
                                                'if',
                                                ['==', [call, "rt_w1s_stat_path", pc2, 1, st], 0],
                                                [
                                                    'let',
                                                    [
                                                        [cur_mode, i64, [load, i64, st, 0]],
                                                        [cur_ino, i64, [load, i64, st, 24]],
                                                        [cur_dev, i64, [load, i64, st, 32]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', ['and', cur_mode, 61440], 49152], ['==', cur_ino, ino], ['==', cur_dev, dev]],
                                                        ['sys-void', unlinkat, -100, pc2, 0]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [ret, pub]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_unix_connect",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[w, i64, ['val->i64', path]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', w, 2]], 8]]],
                    ['if', ['or', ['<', slen, 1], ['>', slen, 107]], [ret, [nil]]],
                    ['call-void', "rt_w1s_str_check_no_nul", path],
                    [
                        'let',
                        [[sfd, i64, [sys, socket, 1, 524289, 0]]],
                        ['if', ['<', sfd, 0], [ret, [nil]]],
                        ['if', ['u>=', sfd, 4096], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                        [
                            'let',
                            [[sa, i64, ['ptr->i64', [alloca, 112]]], [rc, i64, -4]],
                            ['call-void', "rt_w1s_fill_sockaddr", sa, path],
                            [while, ['==', rc, -4], ['set!', rc, [sys, connect, sfd, sa, 110]]],
                            ['if', ['<', rc, 0], [progn, ['sys-void', close, sfd], [ret, [nil]]]],
                            [tailcall, "rt_w1s_ux_fd_publish", sfd]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_unix_accept",
            [[h, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            ['call-void', "rt_w1s_helper_reap", 100],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[lfd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 0]]],
                    ['if', ['<', lfd, 0], [ret, [nil]]],
                    [
                        'let',
                        [[cfd, i64, -4]],
                        [while, ['==', cfd, -4], ['set!', cfd, [sys, accept4, lfd, 0, 0, 524288]]],
                        ['sys-void', close, lfd],
                        ['if', ['<', cfd, 0], [ret, [nil]]],
                        [tailcall, "rt_w1s_ux_fd_publish", cfd]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_ux_read_line_impl",
            [[h, val], [max_b, i64], [tmo_ms, i64]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[fd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 0]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    [
                        'let',
                        [[tc, i64, ['tc-load', base]], [deadline, i64, -1]],
                        [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, ['+', fd, 1]],
                        [
                            'if',
                            ['>=', tmo_ms, 0],
                            [
                                'let',
                                [[now, i64, [call, "rt_w1s_now_ns"]]],
                                [
                                    'if',
                                    ['<', now, 0],
                                    [progn, [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0], ['sys-void', close, fd], [ret, [nil]]]
                                ],
                                [
                                    'let-mv',
                                    [[dl, i64], [ovf, b1]],
                                    ['add-ovf', now, ['*', tmo_ms, 1000000]],
                                    [
                                        'if',
                                        ovf,
                                        [progn, [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0], ['sys-void', close, fd], [ret, [nil]]]
                                    ],
                                    ['set!', deadline, dl]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [cap, i64, ['if', ['>=', tmo_ms, 0], ['+', max_b, 1], max_b]],
                                [buf, i64, 0],
                                [sbuf, i64, ['ptr->i64', [alloca, 4096]]]
                            ],
                            [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                            [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                            [
                                'let',
                                [
                                    [n, i64, 0],
                                    [got, i64, 0],
                                    [failed, i64, 0],
                                    [peek_buf, i64, ['ptr->i64', [alloca, 4096]]],
                                    [pflags, i64, ['if', ['>=', deadline, 0], 66, 2]]
                                ],
                                [
                                    while,
                                    ['==', 1, 1],
                                    [
                                        'if',
                                        ['>=', deadline, 0],
                                        [
                                            'let',
                                            [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                            ['if', ['<=', left, 0], [progn, ['set!', failed, 1], [break]]]
                                        ]
                                    ],
                                    ['if', ['u>=', n, cap], [progn, ['set!', failed, 1], [break]]],
                                    [
                                        'let*',
                                        [
                                            [rem_cap, i64, ['-', cap, n]],
                                            [want, i64, ['if', ['>', rem_cap, 4096], 4096, rem_cap]],
                                            [rc, i64, [sys, recvfrom, fd, peek_buf, want, pflags, 0, 0]]
                                        ],
                                        ['if', ['==', rc, -4], [continue]],
                                        [
                                            'if',
                                            ['and', ['>=', deadline, 0], ['==', rc, -11]],
                                            [
                                                'let',
                                                [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                                ['if', ['<=', left, 0], [progn, ['set!', failed, 1], [break]]],
                                                [
                                                    'let',
                                                    [[prc, i64, [call, "rt_w1s_ppoll_fd", fd, 1, left]]],
                                                    ['if', ['or', ['==', prc, -4], ['>', prc, 0]], [continue]],
                                                    ['set!', failed, 1],
                                                    [break]
                                                ]
                                            ]
                                        ],
                                        ['if', ['<', rc, 0], [progn, ['set!', failed, 1], [break]]],
                                        ['if', ['==', rc, 0], [progn, ['if', ['>=', deadline, 0], ['set!', failed, 1]], [break]]],
                                        [
                                            'let',
                                            [[j, i64, 0], [found_nl, i64, 0]],
                                            [
                                                while,
                                                ['<', j, rc],
                                                [
                                                    'if',
                                                    ['==', [zext, i64, [load, i8, ['i64->ptr', peek_buf], j]], 10],
                                                    [progn, ['set!', found_nl, 1], [break]]
                                                ],
                                                ['set!', j, ['+', j, 1]]
                                            ],
                                            [
                                                'let',
                                                [
                                                    [consume, i64, ['if', ['!=', found_nl, 0], ['+', j, 1], rc]],
                                                    [cflags, i64, ['if', ['>=', deadline, 0], 64, 0]],
                                                    [off, i64, 0],
                                                    [c_err, i64, 0]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['==', buf, 0], ['>', ['+', n, consume], 4096]],
                                                    [
                                                        'let',
                                                        [[mb, i64, [call, "rt_w1s_mmap_anon", cap, 0]]],
                                                        ['if', ['<=', mb, 0], [progn, ['set!', failed, 1], [break]]],
                                                        ['set!', buf, mb],
                                                        [store, i64, ['i64->ptr', ['+', tc, 88]], 0, buf],
                                                        [store, i64, ['i64->ptr', ['+', tc, 312]], 0, cap],
                                                        [
                                                            'let',
                                                            [[ci, i64, 0]],
                                                            [
                                                                while,
                                                                ['<', ci, n],
                                                                [store, i8, ['i64->ptr', buf], ci, [load, i8, ['i64->ptr', sbuf], ci]],
                                                                ['set!', ci, ['+', ci, 1]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[dst, i64, ['if', ['!=', buf, 0], buf, sbuf]]],
                                                    [
                                                        while,
                                                        ['<', off, consume],
                                                        [
                                                            'let',
                                                            [[crc, i64, [sys, recvfrom, fd, ['+', ['+', dst, n], off], ['-', consume, off], cflags, 0, 0]]],
                                                            [
                                                                'if',
                                                                ['==', crc, -4],
                                                                [
                                                                    progn,
                                                                    [
                                                                        'if',
                                                                        ['and', ['>=', deadline, 0], ['<=', ['-', deadline, [call, "rt_w1s_now_ns"]], 0]],
                                                                        [progn, ['set!', c_err, 1], [break]]
                                                                    ],
                                                                    [continue]
                                                                ]
                                                            ],
                                                            [
                                                                'if',
                                                                ['and', ['>=', deadline, 0], ['==', crc, -11]],
                                                                [
                                                                    'let',
                                                                    [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                                                    ['if', ['<=', left, 0], [progn, ['set!', c_err, 1], [break]]],
                                                                    [
                                                                        'let',
                                                                        [[prc, i64, [call, "rt_w1s_ppoll_fd", fd, 1, left]]],
                                                                        ['if', ['or', ['==', prc, -4], ['>', prc, 0]], [continue]],
                                                                        ['set!', c_err, 1],
                                                                        [break]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['if', ['<=', crc, 0], [progn, ['set!', c_err, 1], [break]]],
                                                            ['set!', off, ['+', off, crc]]
                                                        ]
                                                    ]
                                                ],
                                                ['if', ['!=', c_err, 0], [progn, ['set!', failed, 1], [break]]],
                                                ['set!', got, 1],
                                                ['if', ['!=', found_nl, 0], [progn, ['set!', n, ['+', n, j]], [break]]],
                                                ['set!', n, ['+', n, consume]]
                                            ]
                                        ]
                                    ]
                                ],
                                [store, i64, ['i64->ptr', ['+', tc, 65520]], 0, 0],
                                ['sys-void', close, fd],
                                [
                                    'if',
                                    ['or', ['!=', failed, 0], ['==', got, 0]],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['!=', buf, 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                                ['sys-void', munmap, buf, cap]
                                            ]
                                        ],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[src, i64, ['if', ['!=', buf, 0], buf, sbuf]]],
                                    [
                                        'if',
                                        ['and', ['>', n, 0], ['==', [zext, i64, [load, i8, ['i64->ptr', src], ['-', n, 1]]], 13]],
                                        ['set!', n, ['-', n, 1]]
                                    ],
                                    [
                                        'let',
                                        [[s, val, [call, "rt_w1s_str_from_buf", src, n]]],
                                        [
                                            'if',
                                            ['!=', buf, 0],
                                            [
                                                progn,
                                                [store, i64, ['i64->ptr', ['+', tc, 88]], 0, 0],
                                                [store, i64, ['i64->ptr', ['+', tc, 312]], 0, 0],
                                                ['sys-void', munmap, buf, cap]
                                            ]
                                        ],
                                        [ret, s]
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
            "rt_b_unix_read_line",
            [[h, val]],
            '->',
            [val],
            [tailcall, "rt_w1s_ux_read_line_impl", h, 16777216, -1]
        ],
        [
            routine,
            "rt_b_unix_read_line_bounded",
            [[h, val], [max_bytes, val], [timeout_ms, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[mw, i64, ['val->i64', max_bytes]], [tw, i64, ['val->i64', timeout_ms]]],
                [
                    'if',
                    ['or', ['!=', ['and', mw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                [
                    'let',
                    [[mb, i64, [sar, mw, 3]], [tm, i64, [sar, tw, 3]]],
                    [
                        'if',
                        ['or', ['<', mb, 1], ['>', mb, 16777216], ['<', tm, 1], ['>', tm, 60000]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [tailcall, "rt_w1s_ux_read_line_impl", h, mb, tm]
                ]
            ]
        ],
        [
            routine,
            "rt_b_unix_write",
            [[h, val], [s, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]], [sw, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                ['if', ['!=', ['and', sw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[fd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 0]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    [
                        'let*',
                        [
                            [so, i64, ['-', sw, 2]],
                            [slen, i64, [load, i64, ['i64->ptr', so], 8]],
                            [p, i64, ['+', so, 16]],
                            ['rem', i64, slen],
                            [ok, i64, 1]
                        ],
                        [
                            while,
                            ['>', 'rem', 0],
                            [
                                'let',
                                [[rc, i64, [sys, sendto, fd, p, 'rem', 16384, 0, 0]]],
                                ['if', ['==', rc, -4], [continue]],
                                ['if', ['<=', rc, 0], [progn, ['set!', ok, 0], [break]]],
                                ['set!', p, ['+', p, rc]],
                                ['set!', 'rem', ['-', 'rem', rc]]
                            ]
                        ],
                        ['sys-void', close, fd],
                        [ret, ['if', ['!=', ok, 0], [true], [nil]]]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_unix_write_bounded",
            [[h, val], [s, val], [timeout_ms, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]], [sw, i64, ['val->i64', s]], [tw, i64, ['val->i64', timeout_ms]]],
                [
                    'if',
                    ['or', ['!=', ['and', hw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]
                ],
                ['if', ['!=', ['and', sw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[tm, i64, [sar, tw, 3]]],
                    ['if', ['or', ['<', tm, 1], ['>', tm, 60000]], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let',
                        [[fd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 0]]],
                        ['if', ['<', fd, 0], [ret, [nil]]],
                        [
                            'let',
                            [[now, i64, [call, "rt_w1s_now_ns"]]],
                            ['if', ['<', now, 0], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                            [
                                'let',
                                [[deadline, i64, 0]],
                                [
                                    'let-mv',
                                    [[dl, i64], [ovf, b1]],
                                    ['add-ovf', now, ['*', tm, 1000000]],
                                    ['if', ovf, [progn, ['sys-void', close, fd], [ret, [nil]]]],
                                    ['set!', deadline, dl]
                                ],
                                [
                                    'let*',
                                    [
                                        [so, i64, ['-', sw, 2]],
                                        ['rem', i64, [load, i64, ['i64->ptr', so], 8]],
                                        [p, i64, ['+', so, 16]],
                                        [ok, i64, 1]
                                    ],
                                    [
                                        while,
                                        ['>', 'rem', 0],
                                        [
                                            'let',
                                            [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                            ['if', ['<=', left, 0], [progn, ['set!', ok, 0], [break]]]
                                        ],
                                        [
                                            'let',
                                            [[rc, i64, [sys, sendto, fd, p, 'rem', 16448, 0, 0]]],
                                            ['if', ['==', rc, -4], [continue]],
                                            [
                                                'if',
                                                ['==', rc, -11],
                                                [
                                                    'let',
                                                    [[left, i64, ['-', deadline, [call, "rt_w1s_now_ns"]]]],
                                                    ['if', ['<=', left, 0], [progn, ['set!', ok, 0], [break]]],
                                                    [
                                                        'let',
                                                        [[prc, i64, [call, "rt_w1s_ppoll_fd", fd, 4, left]]],
                                                        ['if', ['or', ['==', prc, -4], ['>', prc, 0]], [continue]],
                                                        ['set!', ok, 0],
                                                        [break]
                                                    ]
                                                ]
                                            ],
                                            ['if', ['<=', rc, 0], [progn, ['set!', ok, 0], [break]]],
                                            ['set!', p, ['+', p, rc]],
                                            ['set!', 'rem', ['-', 'rem', rc]]
                                        ]
                                    ],
                                    ['sys-void', close, fd],
                                    [ret, ['if', ['!=', ok, 0], [true], [nil]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_unix_close",
            [[h, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_ux_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[fd, i64, [call, "rt_w1s_ux_fd_get", [sar, hw, 3], 1]]],
                    ['if', ['<', fd, 0], [ret, [nil]]],
                    ['sys-void', close, fd],
                    [ret, [true]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_shm_sb_chk",
            nil,
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_w1s_chk_cap", 8],
            ['if', ['==', ['tc-load', sandbox], 2], ['call-void', "rt_sb_cap_err"]]
        ],
        [
            routine,
            "rt_w1s_shm_unmap",
            [[base, i64], [sz, i64], [fd1, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['if', ['and', ['>', base, 0], ['>', sz, 0]], ['sys-void', munmap, base, sz]],
            ['if', ['>', fd1, 0], ['sys-void', close, ['-', fd1, 1]]]
        ],
        [
            routine,
            "rt_w1s_shm_peer_dead",
            [[fd1, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', fd1, 0], [ret, 0]],
            [
                impl,
                [apple, [ret, 0]],
                [
                    portable,
                    [
                        'let',
                        [[rc, i64, [sys, flock, ['-', fd1, 1], 5]]],
                        ['if', ['==', rc, 0], [progn, ['sys-void', flock, ['-', fd1, 1], 8], [ret, 1]]],
                        [ret, 0]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_shm_release",
            [[idx, i64], [poison, i64]],
            '->',
            nil,
            [attrs, noguard],
            ['call-void', "rt_w1s_ux_lock"],
            [
                'let*',
                [
                    [sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_shm_tab"], [shl, idx, 6]]]],
                    [st, i64, [load, i64, sp, 24]]
                ],
                [
                    'if',
                    ['!=', ['and', st, 1], 0],
                    [
                        'let',
                        [[base, i64, [load, i64, sp, 8]], [sz, i64, [load, i64, sp, 16]], [fd1, i64, [load, i64, sp, 48]]],
                        [memset, sp, 0, 64],
                        ['call-void', "rt_w1s_ux_unlock"],
                        ['call-void', "rt_w1s_shm_unmap", base, sz, fd1]
                    ],
                    [progn, [store, i64, sp, 24, ['if', ['!=', poison, 0], 4, 0]], ['call-void', "rt_w1s_ux_unlock"]]
                ]
            ]
        ],
        [
            routine,
            "rt_b_shm_ring_attach",
            [[path, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_shm_sb_chk"],
            [
                'let',
                [[w, i64, ['val->i64', path]]],
                ['if', ['!=', ['and', w, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', w, 2]], 8]]],
                    ['if', ['<', slen, 1], [ret, [nil]]],
                    ['call-void', "rt_w1s_str_check_no_nul", path],
                    [
                        impl,
                        [apple, [ret, [nil]]],
                        [
                            portable,
                            [
                                'let',
                                [
                                    [oflags, i64, ['if', ['==', ['arch-id'], 0], 655362, 557058]],
                                    [p_cstr, i64, ['+', ['-', ['val->i64', path], 2], 16]],
                                    [fd, i64, -4]
                                ],
                                [while, ['==', fd, -4], ['set!', fd, [sys, openat, -100, p_cstr, oflags, 0]]],
                                ['if', ['<', fd, 0], [ret, [nil]]],
                                [
                                    'let*',
                                    [[stb, ptr, [alloca, 48]], [src, i64, [call, "rt_w1s_stat_fd", fd, stb]]],
                                    ['if', ['<', src, 0], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                                    [
                                        'let',
                                        [[mode, i64, [load, i64, stb, 0]], [fsize, i64, [load, i64, stb, 8]]],
                                        [
                                            'if',
                                            ['or', ['!=', ['and', mode, 61440], 32768], ['<', fsize, 65536], ['>', fsize, 268435456]],
                                            [progn, ['sys-void', close, fd], [ret, [nil]]]
                                        ],
                                        [
                                            'let',
                                            [[base, i64, [sys, mmap, 0, fsize, 3, 1, fd, 0]]],
                                            ['if', ['or', ['<=', base, 0], ['u>', base, -4096]], [progn, ['sys-void', close, fd], [ret, [nil]]]],
                                            [
                                                'let*',
                                                [
                                                    [bp, ptr, ['i64->ptr', base]],
                                                    [m_lo, i64, [zext, i64, [load, i32, bp, 0]]],
                                                    [m_hi, i64, [zext, i64, [load, i32, bp, 4]]],
                                                    [ver, i64, [zext, i64, [load, i32, bp, 8]]],
                                                    [hflags, i64, [zext, i64, ['load-acq', i32, bp, 12]]],
                                                    [req_off, i64, [zext, i64, [load, i32, bp, 16]]],
                                                    [req_cap, i64, [zext, i64, [load, i32, bp, 20]]],
                                                    [resp_off, i64, [zext, i64, [load, i32, bp, 24]]],
                                                    [resp_cap, i64, [zext, i64, [load, i32, bp, 28]]],
                                                    [rq_seq, i64, [zext, i64, ['load-acq', i32, bp, 32]]],
                                                    [rs_seq, i64, [zext, i64, ['load-acq', i32, bp, 44]]],
                                                    [req_end, i64, ['+', req_off, req_cap]],
                                                    [resp_end, i64, ['+', resp_off, resp_cap]]
                                                ],
                                                [
                                                    'if',
                                                    [
                                                        'or',
                                                        ['!=', m_lo, 1313620312],
                                                        ['!=', m_hi, 827148371],
                                                        ['!=', ver, 2],
                                                        ['!=', ['and', hflags, 1], 0],
                                                        ['!=', rs_seq, rq_seq],
                                                        ['u>', rq_seq, 2147483647],
                                                        ['<', req_off, 64],
                                                        ['!=', ['and', req_off, 63], 0],
                                                        ['<', req_cap, 4096],
                                                        ['>', req_end, fsize],
                                                        ['<', resp_off, 64],
                                                        ['!=', ['and', resp_off, 63], 0],
                                                        ['<', resp_cap, 4096],
                                                        ['>', resp_end, fsize],
                                                        ['and', ['>', req_end, resp_off], ['>', resp_end, req_off]]
                                                    ],
                                                    [progn, ['sys-void', munmap, base, fsize], ['sys-void', close, fd], [ret, [nil]]]
                                                ],
                                                [
                                                    'let',
                                                    [[fd1, i64, 0]],
                                                    ['if', ['!=', ['and', hflags, 2], 0], ['set!', fd1, ['+', fd, 1]], ['sys-void', close, fd]],
                                                    [
                                                        'if',
                                                        ['!=', [call, "rt_w1s_shm_peer_dead", fd1], 0],
                                                        [progn, ['call-void', "rt_w1s_shm_unmap", base, fsize, fd1], [ret, [nil]]]
                                                    ],
                                                    ['call-void', "rt_w1s_ux_lock"],
                                                    [
                                                        'let',
                                                        [[tab, i64, ['sym-addr', "rt_shm_tab"]], [idx, i64, -1], [i, i64, 0]],
                                                        [
                                                            while,
                                                            ['<', i, 32],
                                                            [
                                                                'let',
                                                                [[ep, ptr, ['i64->ptr', ['+', tab, [shl, i, 6]]]]],
                                                                [
                                                                    'if',
                                                                    ['and', ['==', [load, i64, ep, 0], 0], ['==', [load, i64, ep, 24], 0]],
                                                                    [progn, ['set!', idx, i], [break]]
                                                                ]
                                                            ],
                                                            ['set!', i, ['+', i, 1]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['<', idx, 0],
                                                            [
                                                                progn,
                                                                ['call-void', "rt_w1s_ux_unlock"],
                                                                ['call-void', "rt_w1s_shm_unmap", base, fsize, fd1],
                                                                [ret, [nil]]
                                                            ]
                                                        ],
                                                        [
                                                            'let*',
                                                            [[gp, ptr, ['i64->ptr', ['sym-addr', "rt_shm_generation"]]], [gen, i64, [load, i64, gp, 0]]],
                                                            [
                                                                'if',
                                                                ['u>=', gen, 18014398509481983],
                                                                [
                                                                    progn,
                                                                    ['call-void', "rt_w1s_ux_unlock"],
                                                                    ['call-void', "rt_w1s_shm_unmap", base, fsize, fd1],
                                                                    [ret, [nil]]
                                                                ]
                                                            ],
                                                            ['set!', gen, ['+', gen, 1]],
                                                            [store, i64, gp, 0, gen],
                                                            [
                                                                'let',
                                                                [[handle, i64, ['or', [shl, gen, 5], idx]], [sp, ptr, ['i64->ptr', ['+', tab, [shl, idx, 6]]]]],
                                                                [store, i64, sp, 0, handle],
                                                                [store, i64, sp, 8, base],
                                                                [store, i64, sp, 16, fsize],
                                                                [store, i64, sp, 24, 0],
                                                                [store, i64, sp, 32, ['or', req_off, [shl, req_cap, 32]]],
                                                                [store, i64, sp, 40, ['or', resp_off, [shl, resp_cap, 32]]],
                                                                [store, i64, sp, 48, fd1],
                                                                [store, i64, sp, 56, 0],
                                                                ['call-void', "rt_w1s_ux_unlock"],
                                                                [ret, ['fix-word', [shl, handle, 3]]]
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
            "rt_w1s_shm_classify",
            [[bp, ptr], [want, i64], [rs, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', ['and', rs, 2147483647], want], [ret, 1]],
            ['if', ['!=', ['and', rs, 2147483648], 0], [ret, 2]],
            [
                'if',
                ['!=', ['and', [zext, i64, ['load-acq', i32, bp, 12]], 1], 0],
                [
                    'if',
                    ['==', ['and', [zext, i64, ['load-acq', i32, bp, 44]], 2147483647], want],
                    [ret, 1],
                    [ret, 2]
                ]
            ],
            [ret, 0]
        ],
        [
            routine,
            "rt_w1s_shm_deadline",
            [[tmo, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', tmo, 0], [ret, -1]],
            [
                'let',
                [[now, i64, [call, "rt_w1s_now_ns"]]],
                ['if', ['<', now, 0], [ret, -1]],
                [ret, ['+', now, ['*', tmo, 1000000]]]
            ]
        ],
        [
            routine,
            "rt_w1s_shm_call_begin",
            [[h, val], [req, val], [timeout_ms, val]],
            '->',
            [i64],
            ['call-void', "rt_w1s_shm_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]], [rw, i64, ['val->i64', req]], [tw, i64, ['val->i64', timeout_ms]]],
                [
                    'if',
                    ['or', ['!=', ['and', hw, 7], 0], ['!=', ['and', tw, 7], 0]],
                    [progn, ['call-void', "rt_err_not_num"], [ret, -1]]
                ],
                ['if', ['!=', ['and', rw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, -1]]],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]], [tmo, i64, [sar, tw, 3]], [ro, i64, ['-', rw, 2]]],
                    ['if', ['or', ['<', hi, 32], ['<', tmo, 0], ['>', tmo, 3600000]], [ret, -1]],
                    [
                        'let',
                        [
                            [idx, i64, ['and', hi, 31]],
                            [rlen, i64, [load, i64, ['i64->ptr', ro], 8]],
                            [base, i64, 0],
                            [reqw, i64, 0]
                        ],
                        ['call-void', "rt_w1s_ux_lock"],
                        [
                            'let',
                            [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_shm_tab"], [shl, idx, 6]]]]],
                            [
                                'if',
                                ['or', ['!=', [load, i64, sp, 0], hi], ['!=', [load, i64, sp, 24], 0]],
                                [progn, ['call-void', "rt_w1s_ux_unlock"], [ret, -1]]
                            ],
                            ['set!', reqw, [load, i64, sp, 32]],
                            ['if', ['u>', rlen, [shr, reqw, 32]], [progn, ['call-void', "rt_w1s_ux_unlock"], [ret, -1]]],
                            [store, i64, sp, 24, 2],
                            ['set!', base, [load, i64, sp, 8]],
                            ['call-void', "rt_w1s_ux_unlock"],
                            [
                                'let*',
                                [
                                    [bp, ptr, ['i64->ptr', base]],
                                    [cur_req, i64, [zext, i64, ['load-acq', i32, bp, 32]]],
                                    [rs, i64, [zext, i64, ['load-acq', i32, bp, 44]]]
                                ],
                                [
                                    'if',
                                    [
                                        'or',
                                        ['!=', ['and', [zext, i64, ['load-acq', i32, bp, 12]], 1], 0],
                                        ['u>', cur_req, 2147483647],
                                        ['!=', rs, cur_req]
                                    ],
                                    [progn, ['call-void', "rt_w1s_shm_release", idx, 1], [ret, -1]]
                                ],
                                [
                                    'if',
                                    ['>', rlen, 0],
                                    [memcpy, ['i64->ptr', ['+', base, ['and', reqw, 4294967295]]], ['i64->ptr', ['+', ro, 16]], rlen]
                                ],
                                ['store-rel', i32, bp, 36, [trunc, i32, rlen]],
                                [
                                    'let',
                                    [[new_req, i64, ['and', ['+', cur_req, 1], 2147483647]]],
                                    [store, i64, sp, 56, new_req],
                                    ['store-rel', i32, bp, 32, [trunc, i32, new_req]],
                                    [fence],
                                    [
                                        'if',
                                        ['!=', [zext, i64, ['load-acq', i32, bp, 40]], 0],
                                        ['sys-void', futex, ['+', base, 32], 1, 1, 0, 0, 0]
                                    ],
                                    [ret, idx]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_shm_call_wait",
            [[idx, i64], [spin_iters, i64], [deadline_ns, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_shm_tab"], [shl, idx, 6]]]],
                    [base, i64, [load, i64, sp, 8]],
                    [fd1, i64, [load, i64, sp, 48]],
                    [want, i64, [load, i64, sp, 56]],
                    [bp, ptr, ['i64->ptr', base]],
                    [ts, ptr, [alloca, 16]],
                    [spin, i64, 0]
                ],
                [
                    while,
                    ['<', spin, spin_iters],
                    [
                        'let',
                        [[s0, i64, [call, "rt_w1s_shm_classify", bp, want, [zext, i64, ['load-acq', i32, bp, 44]]]]],
                        ['if', ['!=', s0, 0], [ret, s0]]
                    ],
                    ['spin-hint'],
                    ['set!', spin, ['+', spin, 1]]
                ],
                [
                    'let',
                    [[s1, i64, [call, "rt_w1s_shm_classify", bp, want, [zext, i64, ['load-acq', i32, bp, 44]]]]],
                    ['if', ['or', ['!=', s1, 0], ['<', deadline_ns, 0]], [ret, s1]]
                ],
                [
                    while,
                    ['==', 1, 1],
                    ['store-rel', i32, bp, 52, [trunc, i32, 1]],
                    [fence],
                    [
                        'let*',
                        [
                            [rs, i64, [zext, i64, ['load-acq', i32, bp, 44]]],
                            [s2, i64, [call, "rt_w1s_shm_classify", bp, want, rs]]
                        ],
                        ['if', ['!=', s2, 0], [progn, ['store-rel', i32, bp, 52, [trunc, i32, 0]], [ret, s2]]],
                        [
                            'let',
                            [[now, i64, [call, "rt_w1s_now_ns"]]],
                            [
                                'if',
                                ['or', ['<', now, 0], ['>=', now, deadline_ns]],
                                [progn, ['store-rel', i32, bp, 52, [trunc, i32, 0]], [ret, 0]]
                            ],
                            [
                                'let',
                                [[slice, i64, ['-', deadline_ns, now]]],
                                ['if', ['>', slice, 100000000], ['set!', slice, 100000000]],
                                [store, i64, ts, 0, [sdiv, slice, 1000000000]],
                                [store, i64, ts, 8, [srem, slice, 1000000000]],
                                ['sys-void', futex, ['+', base, 44], 0, rs, ['ptr->i64', ts], 0, 0],
                                ['store-rel', i32, bp, 52, [trunc, i32, 0]],
                                [
                                    'let',
                                    [[s3, i64, [call, "rt_w1s_shm_classify", bp, want, [zext, i64, ['load-acq', i32, bp, 44]]]]],
                                    ['if', ['!=', s3, 0], [ret, s3]]
                                ],
                                ['if', ['!=', [call, "rt_w1s_shm_peer_dead", fd1], 0], [ret, 3]]
                            ]
                        ]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w1s_shm_call_finish",
            [[hi, i64], [idx, i64], [st, i64]],
            '->',
            [val],
            [attrs, noguard],
            ['if', ['!=', st, 1], [progn, ['call-void', "rt_w1s_shm_release", idx, 1], [ret, [nil]]]],
            [
                'let*',
                [
                    [ent, i64, ['+', ['sym-addr', "rt_shm_tab"], [shl, idx, 6]]],
                    [base, i64, [load, i64, ['i64->ptr', ent], 8]],
                    [want, i64, [load, i64, ['i64->ptr', ent], 56]],
                    [respw, i64, [load, i64, ['i64->ptr', ent], 40]],
                    [rlen, i64, [zext, i64, ['load-acq', i32, ['i64->ptr', base], 48]]]
                ],
                [
                    'if',
                    ['u>', rlen, [shr, respw, 32]],
                    [progn, ['call-void', "rt_w1s_shm_release", idx, 1], [ret, [nil]]]
                ],
                ['call-void', "rt_w1s_shm_release", idx, 0],
                ['if', ['==', rlen, 0], [ret, [data, "rt_d_empty"]]],
                [
                    'let*',
                    [
                        [
                            out,
                            val,
                            [
                                'if',
                                ['u>', rlen, 67108864],
                                [call, "rt_w1s_str_alloc_large", rlen, 0],
                                [call, "rt_str_alloc", rlen]
                            ]
                        ],
                        [sp, ptr, ['i64->ptr', ent]],
                        [bp, ptr, ['i64->ptr', base]]
                    ],
                    ['call-void', "rt_w1s_ux_lock"],
                    [
                        'if',
                        ['or', ['!=', [load, i64, sp, 0], hi], ['!=', [load, i64, sp, 24], 0]],
                        [progn, ['call-void', "rt_w1s_ux_unlock"], [ret, [nil]]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['!=', [zext, i64, ['load-acq', i32, bp, 32]], want],
                            ['!=', ['and', [zext, i64, ['load-acq', i32, bp, 44]], 2147483647], want]
                        ],
                        [progn, ['call-void', "rt_w1s_ux_unlock"], [ret, [nil]]]
                    ],
                    [store, i64, sp, 24, 2],
                    ['call-void', "rt_w1s_ux_unlock"],
                    [
                        memcpy,
                        ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16]],
                        ['i64->ptr', ['+', base, ['and', respw, 4294967295]]],
                        rlen
                    ],
                    ['call-void', "rt_w1s_shm_release", idx, 0],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_b_shm_ring_call",
            [[h, val], [req, val], [timeout_ms, val]],
            '->',
            [val],
            [
                'let',
                [[idx, i64, [call, "rt_w1s_shm_call_begin", h, req, timeout_ms]]],
                ['if', ['<', idx, 0], [ret, [nil]]],
                [
                    'let*',
                    [
                        [dl, i64, [call, "rt_w1s_shm_deadline", [sar, ['val->i64', timeout_ms], 3]]],
                        [st, i64, [call, "rt_w1s_shm_call_wait", idx, 4000, dl]]
                    ],
                    [tailcall, "rt_w1s_shm_call_finish", [sar, ['val->i64', h], 3], idx, st]
                ]
            ]
        ],
        [
            routine,
            "rt_b_shm_ring_close",
            [[h, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_shm_sb_chk"],
            [
                'let',
                [[hw, i64, ['val->i64', h]]],
                ['if', ['!=', ['and', hw, 7], 0], [progn, ['call-void', "rt_err_not_num"], [ret, [nil]]]],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]]],
                    ['if', ['<', hi, 32], [ret, [nil]]],
                    [
                        'let',
                        [[idx, i64, ['and', hi, 31]]],
                        ['call-void', "rt_w1s_ux_lock"],
                        [
                            'let*',
                            [
                                [sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_shm_tab"], [shl, idx, 6]]]],
                                [cur, i64, [load, i64, sp, 0]],
                                [st, i64, [load, i64, sp, 24]]
                            ],
                            [
                                'if',
                                ['or', ['!=', cur, hi], ['!=', ['and', st, 1], 0]],
                                [progn, ['call-void', "rt_w1s_ux_unlock"], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['!=', ['and', st, 2], 0],
                                [
                                    progn,
                                    [store, i64, sp, 0, 0],
                                    [store, i64, sp, 24, ['or', st, 1]],
                                    ['call-void', "rt_w1s_ux_unlock"],
                                    [ret, [true]]
                                ],
                                [
                                    'let',
                                    [[base, i64, [load, i64, sp, 8]], [sz, i64, [load, i64, sp, 16]], [fd1, i64, [load, i64, sp, 48]]],
                                    [memset, sp, 0, 64],
                                    ['call-void', "rt_w1s_ux_unlock"],
                                    ['call-void', "rt_w1s_shm_unmap", base, sz, fd1],
                                    [ret, [true]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Returns Wave 1 System native parse-lisp reader (|...| symbols, dotted pairs, #(...) vectors)
%% and 88-column format-program S-expression pretty-printer routines.
xa_air_rt_w1s_lisp_io_routines() ->
    [
        [
            routine,
            "rt_w1s_str_join_rev",
            [[rchunks, val]],
            '->',
            [val],
            ['if', ['==', ['val->i64', rchunks], 7], [ret, [data, "rt_d_empty"]]],
            [
                'let',
                [[tot, i64, 0], [cnt, i64, 0], [cur, val, rchunks]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    [
                        'let',
                        [[s, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                        ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', s], 2]], 8]]],
                        ['set!', cnt, ['+', cnt, 1]],
                        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                    ]
                ],
                ['if', ['==', cnt, 1], [ret, [load, val, ['i64->ptr', ['-', ['val->i64', rchunks], 1]], 8]]],
                ['if', ['<=', tot, 0], [ret, [data, "rt_d_empty"]]],
                [
                    'let',
                    [[out, val, [call, "rt_str_alloc", tot]], [wp, i64, tot], [c2, val, rchunks]],
                    [
                        while,
                        ['==', ['and', ['val->i64', c2], 7], 1],
                        [
                            'let*',
                            [
                                [s, val, [load, val, ['i64->ptr', ['-', ['val->i64', c2], 1]], 8]],
                                [so, i64, ['-', ['val->i64', s], 2]],
                                [slen, i64, [load, i64, ['i64->ptr', so], 8]]
                            ],
                            ['set!', wp, ['-', wp, slen]],
                            [
                                'if',
                                ['>', slen, 0],
                                [
                                    memcpy,
                                    ['i64->ptr', ['+', ['-', ['val->i64', out], 2], 16, wp]],
                                    ['i64->ptr', ['+', so, 16]],
                                    slen
                                ]
                            ],
                            ['set!', c2, [load, val, ['i64->ptr', ['-', ['val->i64', c2], 1]], 16]]
                        ]
                    ],
                    [ret, out]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_pl_unesc",
            [[src, val], [beg, i64], [end_i, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [raw_len, i64, ['-', end_i, beg]],
                    [out, val, [call, "rt_str_alloc", raw_len]],
                    [si, i64, ['+', ['-', ['val->i64', src], 2], 16]],
                    [di, i64, ['+', ['-', ['val->i64', out], 2], 16]],
                    [i, i64, beg],
                    [wp, i64, 0]
                ],
                [
                    while,
                    ['<', i, end_i],
                    [
                        'let',
                        [[c, i64, [zext, i64, [load, i8, ['i64->ptr', si], i]]]],
                        ['set!', i, ['+', i, 1]],
                        [
                            'if',
                            ['and', ['==', c, 92], ['<', i, end_i]],
                            [
                                'let',
                                [[ec, i64, [zext, i64, [load, i8, ['i64->ptr', si], i]]]],
                                ['set!', i, ['+', i, 1]],
                                [
                                    'if',
                                    ['==', ec, 110],
                                    ['set!', c, 10],
                                    ['if', ['==', ec, 116], ['set!', c, 9], ['if', ['==', ec, 114], ['set!', c, 13], ['set!', c, ec]]]
                                ]
                            ]
                        ],
                        [store, i8, ['i64->ptr', di], wp, [trunc, i8, c]],
                        ['set!', wp, ['+', wp, 1]]
                    ]
                ],
                [
                    'let',
                    [[oo, i64, ['-', ['val->i64', out], 2]]],
                    [store, i64, ['i64->ptr', oo], 8, wp],
                    [store, i8, ['i64->ptr', ['+', oo, 16]], wp, [trunc, i8, 0]]
                ],
                [ret, out]
            ]
        ],
        [
            routine,
            "rt_w1s_pl_is_fl",
            [[buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['<=', n, 0], [ret, 0]],
            [
                'let',
                [[i, i64, 0], [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], 0]]], [has_dot_exp, i64, 0]],
                ['if', ['or', ['==', c0, 45], ['==', c0, 43]], ['set!', i, 1]],
                [
                    'let',
                    [[d0, i64, i]],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let',
                            [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', buf], i]], 48]]],
                            ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    ['if', ['==', i, d0], [ret, 0]],
                    [
                        'if',
                        ['and', ['<', i, n], ['==', [zext, i64, [load, i8, ['i64->ptr', buf], i]], 46]],
                        [
                            progn,
                            ['set!', i, ['+', i, 1]],
                            [
                                'let',
                                [[d1, i64, i]],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'let',
                                        [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', buf], i]], 48]]],
                                        ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                ['if', ['==', i, d1], [ret, 0]],
                                ['set!', has_dot_exp, 1]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['and', ['<', i, n], ['==', ['or', [zext, i64, [load, i8, ['i64->ptr', buf], i]], 32], 101]],
                        [
                            progn,
                            ['set!', i, ['+', i, 1]],
                            ['if', ['>=', i, n], [ret, 0]],
                            [
                                'let',
                                [[ec, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]]],
                                ['if', ['or', ['==', ec, 45], ['==', ec, 43]], ['set!', i, ['+', i, 1]]]
                            ],
                            [
                                'let',
                                [[d2, i64, i]],
                                [
                                    while,
                                    ['<', i, n],
                                    [
                                        'let',
                                        [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', buf], i]], 48]]],
                                        ['if', ['or', ['<', d, 0], ['>', d, 9]], [break]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ],
                                ['if', ['==', i, d2], [ret, 0]],
                                ['set!', has_dot_exp, 1]
                            ]
                        ]
                    ],
                    ['if', ['and', ['==', i, n], ['!=', has_dot_exp, 0]], [ret, 1], [ret, 0]]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_pl_cache_syms",
            [[tc, i64]],
            '->',
            nil,
            [
                'let*',
                [
                    [s0, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_quote"]]],
                    [s1, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_qq"]]],
                    [s2, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_unq"]]],
                    [s3, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_unqs"]]],
                    [s4, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_dot"]]],
                    [s5, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_veclit"]]]
                ],
                [store, val, ['i64->ptr', ['+', tc, 69752]], 0, s0],
                [store, val, ['i64->ptr', ['+', tc, 69760]], 0, s1],
                [store, val, ['i64->ptr', ['+', tc, 69768]], 0, s2],
                [store, val, ['i64->ptr', ['+', tc, 69776]], 0, s3],
                [store, val, ['i64->ptr', ['+', tc, 69784]], 0, s4],
                [store, val, ['i64->ptr', ['+', tc, 69792]], 0, s5]
            ]
        ],
        [
            routine,
            "rt_w1s_pl_err",
            [[msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [[av, ptr, [alloca, 8]]],
                [store, val, av, 0, msg],
                ['call-void', "rt_b_error", 1, av],
                [ret]
            ]
        ],
        [
            routine,
            "rt_w1s_pl_err_suffix",
            [[src, val], [idx_in, i64], [slen, i64], [msg, val]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [
                    [idx, i64, idx_in],
                    [delim_p, i64, ['val->i64', [data, "rt_d_w1s_pl_delim"]]],
                    [is_sb, b1, ['==', ['tc-load', sandbox], 2]]
                ],
                [
                    while,
                    ['<', idx, slen],
                    ['if', is_sb, ['call-void', "rt_w1s_sb_tick"]],
                    [
                        'let*',
                        [
                            [base_p, i64, ['+', ['-', ['val->i64', src], 2], 16]],
                            [c, i64, [zext, i64, [load, i8, ['i64->ptr', base_p], idx]]]
                        ],
                        [
                            'if',
                            ['==', c, 59],
                            [
                                'let',
                                [
                                    [
                                        nl,
                                        i64,
                                        [
                                            sar,
                                            ['val->i64', [call, "rt_w1d_find_byte_short", ['i64->ptr', base_p], ['+', idx, 1], slen, 10]],
                                            3
                                        ]
                                    ]
                                ],
                                ['set!', idx, ['if', ['<', nl, 0], slen, ['+', nl, 1]]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['or', ['==', c, 34], ['==', c, 124]],
                            [
                                'let',
                                [[term, i64, c], [j, i64, ['+', idx, 1]]],
                                [
                                    while,
                                    ['<', j, slen],
                                    [
                                        'let',
                                        [[ch, i64, [zext, i64, [load, i8, ['i64->ptr', base_p], j]]]],
                                        ['if', ['==', ch, term], [break]],
                                        ['if', ['==', ch, 92], ['set!', j, ['+', j, 2]], ['set!', j, ['+', j, 1]]]
                                    ]
                                ],
                                [
                                    'if',
                                    ['>=', j, slen],
                                    [
                                        progn,
                                        [
                                            'if',
                                            ['==', term, 34],
                                            ['call-void', "rt_w1s_pl_err", [data, "rt_d_w1s_pl_ustr"]],
                                            ['call-void', "rt_w1s_pl_err", [data, "rt_d_w1s_pl_ubar"]]
                                        ],
                                        [ret]
                                    ]
                                ],
                                ['set!', idx, ['+', j, 1]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            [
                                'and',
                                ['==', c, 44],
                                ['<', ['+', idx, 1], slen],
                                ['==', [zext, i64, [load, i8, ['i64->ptr', base_p], ['+', idx, 1]]], 64]
                            ],
                            [progn, ['set!', idx, ['+', idx, 2]], [continue]]
                        ],
                        [
                            'if',
                            ['!=', [zext, i64, [load, i8, ['i64->ptr', delim_p], c]], 0],
                            [progn, ['set!', idx, ['+', idx, 1]], [continue]]
                        ],
                        ['set!', idx, ['+', idx, 1]],
                        [
                            while,
                            ['<', idx, slen],
                            [
                                'let',
                                [[ch, i64, [zext, i64, [load, i8, ['i64->ptr', base_p], idx]]]],
                                ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', delim_p], ch]], 0], [break]],
                                ['set!', idx, ['+', idx, 1]]
                            ]
                        ]
                    ]
                ],
                ['call-void', "rt_w1s_pl_err", msg],
                [ret]
            ]
        ],
        [
            routine,
            "rt_w1s_parse_lisp_core",
            [[src, val], [as_val, i64]],
            '->',
            [val],
            [
                'if',
                ['!=', ['and', ['val->i64', src], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
            ],
            [
                'let',
                [
                    [slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', src], 2]], 8]],
                    [tc, i64, ['tc-load', base]],
                    [is_sb, b1, ['==', ['tc-load', sandbox], 2]]
                ],
                [
                    'if',
                    is_sb,
                    [
                        'let',
                        [[slim, i64, [load, i64, ['i64->ptr', ['+', tc, 504]], 0]]],
                        ['if', ['and', ['!=', slim, 0], ['u<=', ['fp-get'], slim]], ['call-void', "rt_sb_stack_err"]],
                        [
                            'let',
                            [[f, i64, ['-', [load, i64, ['i64->ptr', ['+', tc, 328]], 0], ['+', slen, 1]]]],
                            [store, i64, ['i64->ptr', ['+', tc, 328]], 0, f],
                            ['if', ['<', f, 0], ['call-void', "rt_sandbox_fuel_err"]]
                        ]
                    ]
                ],
                [
                    'if',
                    [
                        'and',
                        ['==', [load, i64, ['i64->ptr', ['+', tc, 69752]], 0], 0],
                        ['==', ['tc-load', 'arena-depth'], 0]
                    ],
                    ['call-void', "rt_w1s_pl_cache_syms", tc]
                ],
                [
                    'let*',
                    [
                        [has_cache, b1, ['!=', [load, i64, ['i64->ptr', ['+', tc, 69752]], 0], 0]],
                        [
                            sym_q,
                            val,
                            [
                                'if',
                                has_cache,
                                [load, val, ['i64->ptr', ['+', tc, 69752]], 0],
                                [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_quote"]]
                            ]
                        ],
                        [
                            sym_qq,
                            val,
                            [
                                'if',
                                has_cache,
                                [load, val, ['i64->ptr', ['+', tc, 69760]], 0],
                                [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_qq"]]
                            ]
                        ],
                        [
                            sym_unq,
                            val,
                            [
                                'if',
                                has_cache,
                                [load, val, ['i64->ptr', ['+', tc, 69768]], 0],
                                [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_unq"]]
                            ]
                        ],
                        [
                            sym_unqs,
                            val,
                            [
                                'if',
                                has_cache,
                                [load, val, ['i64->ptr', ['+', tc, 69776]], 0],
                                [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_unqs"]]
                            ]
                        ],
                        [
                            sym_dot,
                            val,
                            [
                                'if',
                                has_cache,
                                [load, val, ['i64->ptr', ['+', tc, 69784]], 0],
                                [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_dot"]]
                            ]
                        ],
                        [
                            sym_veclit,
                            val,
                            [
                                'if',
                                has_cache,
                                [load, val, ['i64->ptr', ['+', tc, 69792]], 0],
                                [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_veclit"]]
                            ]
                        ],
                        [delim_p, i64, ['val->i64', [data, "rt_d_w1s_pl_delim"]]],
                        [kbuf_i, i64, ['ptr->i64', [alloca, 4096]]],
                        [kstk_ovf, val, [nil]],
                        [depth, i64, 0],
                        [cur_k, i64, 0],
                        [stk, val, [nil]],
                        [cur_items, val, [nil]],
                        [qstk, val, [nil]],
                        [cur_q, val, [nil]],
                        [idx, i64, 0]
                    ],
                    [
                        'if',
                        ['>=', slen, 2],
                        [
                            'let',
                            [[sb_p, i64, ['+', ['-', ['val->i64', src], 2], 16]]],
                            [
                                'if',
                                [
                                    'and',
                                    ['==', [zext, i64, [load, i8, ['i64->ptr', sb_p], 0]], 35],
                                    ['==', [zext, i64, [load, i8, ['i64->ptr', sb_p], 1]], 33]
                                ],
                                [
                                    progn,
                                    ['set!', idx, 2],
                                    [
                                        while,
                                        ['<', idx, slen],
                                        [
                                            'let',
                                            [[ch, i64, [zext, i64, [load, i8, ['i64->ptr', sb_p], idx]]]],
                                            ['set!', idx, ['+', idx, 1]],
                                            ['if', ['==', ch, 10], [break]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        while,
                        ['<', idx, slen],
                        ['if', is_sb, ['call-void', "rt_w1s_sb_tick"]],
                        [
                            'let',
                            [[base_p, i64, ['+', ['-', ['val->i64', src], 2], 16]]],
                            [
                                while,
                                ['<', idx, slen],
                                [
                                    'let',
                                    [[wc, i64, [zext, i64, [load, i8, ['i64->ptr', base_p], idx]]]],
                                    [
                                        'if',
                                        ['==', [zext, i64, [load, i8, ['i64->ptr', delim_p], wc]], 2],
                                        ['set!', idx, ['+', idx, 1]],
                                        [break]
                                    ]
                                ]
                            ],
                            ['if', ['>=', idx, slen], [break]],
                            [
                                'let',
                                [[c, i64, [zext, i64, [load, i8, ['i64->ptr', base_p], idx]]]],
                                [
                                    'if',
                                    ['==', c, 59],
                                    [
                                        'let',
                                        [
                                            [
                                                nl,
                                                i64,
                                                [
                                                    sar,
                                                    ['val->i64', [call, "rt_w1d_find_byte_short", ['i64->ptr', base_p], ['+', idx, 1], slen, 10]],
                                                    3
                                                ]
                                            ]
                                        ],
                                        ['set!', idx, ['if', ['<', nl, 0], slen, ['+', nl, 1]]],
                                        [continue]
                                    ]
                                ],
                                [
                                    'if',
                                    ['or', ['==', c, 39], ['==', c, 96], ['==', c, 44]],
                                    [
                                        'let',
                                        [[qsym, val, ['if', ['==', c, 39], sym_q, ['if', ['==', c, 96], sym_qq, sym_unq]]]],
                                        ['set!', idx, ['+', idx, 1]],
                                        [
                                            'if',
                                            [
                                                'and',
                                                ['==', c, 44],
                                                ['<', idx, slen],
                                                ['==', [zext, i64, [load, i8, ['i64->ptr', base_p], idx]], 64]
                                            ],
                                            [progn, ['set!', qsym, sym_unqs], ['set!', idx, ['+', idx, 1]]]
                                        ],
                                        ['set!', cur_q, [call, "rt_b_cons", qsym, cur_q]],
                                        [continue]
                                    ]
                                ],
                                [
                                    'let',
                                    [
                                        [
                                            is_vec_open,
                                            b1,
                                            [
                                                'and',
                                                ['==', c, 35],
                                                ['<', ['+', idx, 1], slen],
                                                ['==', [zext, i64, [load, i8, ['i64->ptr', base_p], ['+', idx, 1]]], 40]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['or', ['==', c, 40], is_vec_open],
                                        [
                                            progn,
                                            ['set!', idx, ['+', idx, ['if', is_vec_open, 2, 1]]],
                                            ['set!', stk, [call, "rt_b_cons", cur_items, stk]],
                                            ['set!', cur_items, [nil]],
                                            [
                                                'if',
                                                ['<', depth, 512],
                                                [storex, i64, ['i64->ptr', kbuf_i], depth, 8, 0, cur_k],
                                                ['set!', kstk_ovf, [call, "rt_b_cons", ['fix-word', [shl, cur_k, 3]], kstk_ovf]]
                                            ],
                                            ['set!', depth, ['+', depth, 1]],
                                            ['set!', cur_k, ['if', is_vec_open, 2, 1]],
                                            ['set!', qstk, [call, "rt_b_cons", cur_q, qstk]],
                                            ['set!', cur_q, [nil]],
                                            [continue]
                                        ]
                                    ]
                                ],
                                [
                                    'let',
                                    [[item, val, [nil]], [is_dot, i64, 0], [have_item, i64, 0]],
                                    [
                                        'if',
                                        ['==', c, 41],
                                        [
                                            progn,
                                            ['set!', idx, ['+', idx, 1]],
                                            [
                                                'if',
                                                ['==', depth, 0],
                                                [
                                                    progn,
                                                    ['call-void', "rt_w1s_pl_err_suffix", src, idx, slen, [data, "rt_d_w1s_pl_unexp"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['!=', ['val->i64', cur_q], 7],
                                                [
                                                    progn,
                                                    ['call-void', "rt_w1s_pl_err_suffix", src, idx, slen, [data, "rt_d_w1s_pl_dang"]],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            [
                                                'let*',
                                                [
                                                    [fl, i64, cur_k],
                                                    [fkind, i64, ['and', fl, 3]],
                                                    [dot_penult, b1, ['!=', ['and', fl, 8], 0]],
                                                    [ritems, val, cur_items]
                                                ],
                                                ['set!', cur_items, [call, "rt_b_car", stk]],
                                                ['set!', stk, [call, "rt_b_cdr", stk]],
                                                ['set!', depth, ['-', depth, 1]],
                                                [
                                                    'if',
                                                    ['<', depth, 512],
                                                    ['set!', cur_k, [loadx, i64, ['i64->ptr', kbuf_i], depth, 8, 0]],
                                                    [
                                                        progn,
                                                        ['set!', cur_k, [sar, ['val->i64', [call, "rt_b_car", kstk_ovf]], 3]],
                                                        ['set!', kstk_ovf, [call, "rt_b_cdr", kstk_ovf]]
                                                    ]
                                                ],
                                                ['set!', cur_q, [call, "rt_b_car", qstk]],
                                                ['set!', qstk, [call, "rt_b_cdr", qstk]],
                                                [
                                                    'if',
                                                    ['==', fkind, 2],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            dot_penult,
                                                            [
                                                                progn,
                                                                ['call-void', "rt_w1s_pl_err_suffix", src, idx, slen, [data, "rt_d_w1s_pl_vdot"]],
                                                                [ret, [nil]]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', as_val, 0],
                                                            [
                                                                'let',
                                                                [[rev, val, [call, "rt_fbip_reverse", ritems]]],
                                                                ['set!', item, [call, "rt_b_cons", sym_veclit, rev]]
                                                            ],
                                                            [
                                                                'let',
                                                                [[vcnt, i64, 0], [vc, val, ritems]],
                                                                [
                                                                    while,
                                                                    ['==', ['and', ['val->i64', vc], 7], 1],
                                                                    ['set!', vcnt, ['+', vcnt, 1]],
                                                                    ['set!', vc, [load, val, ['i64->ptr', ['-', ['val->i64', vc], 1]], 16]]
                                                                ],
                                                                [
                                                                    'let*',
                                                                    [
                                                                        [totb, i64, ['+', 16, ['*', vcnt, 8]]],
                                                                        [vp, i64, [call, "rt_alloc", totb]],
                                                                        [vi, i64, ['-', vcnt, 1]],
                                                                        [vr, val, ritems]
                                                                    ],
                                                                    [store, i64, ['i64->ptr', vp], 0, ['or', [shl, totb, 8], 104]],
                                                                    [store, i64, ['i64->ptr', vp], 8, vcnt],
                                                                    [
                                                                        while,
                                                                        ['>=', vi, 0],
                                                                        [
                                                                            storex,
                                                                            val,
                                                                            ['i64->ptr', ['+', vp, 16]],
                                                                            vi,
                                                                            8,
                                                                            0,
                                                                            [load, val, ['i64->ptr', ['-', ['val->i64', vr], 1]], 8]
                                                                        ],
                                                                        ['set!', vr, [load, val, ['i64->ptr', ['-', ['val->i64', vr], 1]], 16]],
                                                                        ['set!', vi, ['-', vi, 1]]
                                                                    ],
                                                                    ['set!', item, ['i64->val', ['or', vp, 5]]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            dot_penult,
                                                            ['==', ['and', ['val->i64', ritems], 7], 1],
                                                            ['==', ['and', ['val->i64', [call, "rt_b_cdr", ritems]], 7], 1],
                                                            ['==', ['and', ['val->i64', [call, "rt_b_cddr", ritems]], 7], 1],
                                                            ['==', ['val->i64', [call, "rt_b_cadr", ritems]], ['val->i64', sym_dot]]
                                                        ],
                                                        [
                                                            'let',
                                                            [[acc, val, [call, "rt_b_car", ritems]], [rc, val, [call, "rt_b_cddr", ritems]]],
                                                            [
                                                                while,
                                                                ['==', ['and', ['val->i64', rc], 7], 1],
                                                                ['set!', acc, [call, "rt_b_cons", [call, "rt_b_car", rc], acc]],
                                                                ['set!', rc, [call, "rt_b_cdr", rc]]
                                                            ],
                                                            ['set!', item, acc]
                                                        ],
                                                        ['set!', item, [call, "rt_fbip_reverse", ritems]]
                                                    ]
                                                ],
                                                ['set!', have_item, 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['and', ['==', have_item, 0], ['or', ['==', c, 34], ['==', c, 124]]],
                                        [
                                            'let',
                                            [[term, i64, c], [has_esc, i64, 0], [beg, i64, ['+', idx, 1]], [j, i64, ['+', idx, 1]]],
                                            [
                                                while,
                                                ['<', j, slen],
                                                [
                                                    'let',
                                                    [[ch, i64, [zext, i64, [load, i8, ['i64->ptr', base_p], j]]]],
                                                    ['if', ['==', ch, term], [break]],
                                                    [
                                                        'if',
                                                        ['==', ch, 92],
                                                        [progn, ['set!', has_esc, 1], ['set!', j, ['+', j, 2]]],
                                                        ['set!', j, ['+', j, 1]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                'if',
                                                ['>=', j, slen],
                                                [
                                                    progn,
                                                    [
                                                        'if',
                                                        ['==', term, 34],
                                                        ['call-void', "rt_w1s_pl_err", [data, "rt_d_w1s_pl_ustr"]],
                                                        ['call-void', "rt_w1s_pl_err", [data, "rt_d_w1s_pl_ubar"]]
                                                    ],
                                                    [ret, [nil]]
                                                ]
                                            ],
                                            ['set!', idx, ['+', j, 1]],
                                            [
                                                'if',
                                                ['and', ['==', term, 124], ['==', has_esc, 0], ['<=', ['-', j, beg], 512]],
                                                ['set!', item, [call, "rt_intern_buf_ptr", ['+', base_p, beg], ['-', j, beg]]],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            sv,
                                                            val,
                                                            [
                                                                'if',
                                                                ['==', has_esc, 0],
                                                                [call, "rt_b_substring", src, ['fix-word', [shl, beg, 3]], ['fix-word', [shl, j, 3]]],
                                                                [call, "rt_w1s_pl_unesc", src, beg, j]
                                                            ]
                                                        ]
                                                    ],
                                                    ['if', ['==', term, 34], ['set!', item, sv], ['set!', item, [call, "rt_b_string_to_symbol", sv]]]
                                                ]
                                            ],
                                            ['set!', have_item, 1]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', have_item, 0],
                                        [
                                            'let',
                                            [[beg, i64, idx], [j, i64, ['+', idx, 1]]],
                                            [
                                                while,
                                                ['<', j, slen],
                                                [
                                                    'let',
                                                    [[ch, i64, [zext, i64, [load, i8, ['i64->ptr', base_p], j]]]],
                                                    ['if', ['!=', [zext, i64, [load, i8, ['i64->ptr', delim_p], ch]], 0], [break]],
                                                    ['set!', j, ['+', j, 1]]
                                                ]
                                            ],
                                            ['set!', idx, j],
                                            [
                                                'let*',
                                                [[alen, i64, ['-', j, beg]], [ap, i64, ['+', base_p, beg]], [c0, i64, c]],
                                                [
                                                    'if',
                                                    ['and', ['==', alen, 1], ['==', ['or', c0, 32], 116]],
                                                    [progn, ['set!', item, [true]], ['set!', have_item, 1]]
                                                ],
                                                [
                                                    'if',
                                                    [
                                                        'and',
                                                        ['==', have_item, 0],
                                                        ['==', alen, 3],
                                                        ['==', ['or', c0, 32], 110],
                                                        ['==', ['or', [zext, i64, [load, i8, ['i64->ptr', ap], 1]], 32], 105],
                                                        ['==', ['or', [zext, i64, [load, i8, ['i64->ptr', ap], 2]], 32], 108]
                                                    ],
                                                    [progn, ['set!', item, [nil]], ['set!', have_item, 1]]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['==', have_item, 0], ['==', alen, 1], ['==', c0, 46]],
                                                    [progn, ['set!', item, sym_dot], ['set!', is_dot, 1], ['set!', have_item, 1]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', have_item, 0],
                                                    [
                                                        'let',
                                                        [[ni, i64, 0], [neg, i64, 0], [is_int, i64, 1]],
                                                        [
                                                            'if',
                                                            ['==', c0, 45],
                                                            ['if', ['<=', alen, 1], ['set!', is_int, 0], [progn, ['set!', neg, 1], ['set!', ni, 1]]]
                                                        ],
                                                        [
                                                            'if',
                                                            ['!=', is_int, 0],
                                                            [
                                                                'let',
                                                                [[acc, i64, 0]],
                                                                [
                                                                    while,
                                                                    ['<', ni, alen],
                                                                    [
                                                                        'let',
                                                                        [[d, i64, ['-', [zext, i64, [load, i8, ['i64->ptr', ap], ni]], 48]]],
                                                                        ['if', ['or', ['<', d, 0], ['>', d, 9]], [progn, ['set!', is_int, 0], [break]]],
                                                                        ['set!', acc, ['+', ['*', acc, 10], d]],
                                                                        ['set!', ni, ['+', ni, 1]]
                                                                    ]
                                                                ],
                                                                [
                                                                    'if',
                                                                    ['!=', is_int, 0],
                                                                    [
                                                                        'if',
                                                                        ['<=', alen, 18],
                                                                        [
                                                                            progn,
                                                                            ['if', ['!=', neg, 0], ['set!', acc, ['-', 0, acc]]],
                                                                            ['set!', item, ['fix-word', [shl, acc, 3]]],
                                                                            ['set!', have_item, 1]
                                                                        ],
                                                                        [
                                                                            'let',
                                                                            [[sub, val, [call, "rt_b_substring", src, ['fix-word', [shl, beg, 3]], ['fix-word', [shl, j, 3]]]]],
                                                                            ['set!', item, [call, "rt_b_string_to_number", sub]],
                                                                            ['set!', have_item, 1]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            [
                                                                'and',
                                                                ['==', have_item, 0],
                                                                ['or', ['u<=', ['-', c0, 48], 9], ['==', c0, 45], ['==', c0, 43], ['==', c0, 46]],
                                                                ['!=', [call, "rt_w1s_pl_is_fl", ap, alen], 0]
                                                            ],
                                                            [
                                                                'let',
                                                                [[sub, val, [call, "rt_b_substring", src, ['fix-word', [shl, beg, 3]], ['fix-word', [shl, j, 3]]]]],
                                                                ['set!', item, ['call-rt', "rt_b_f64", sub]],
                                                                ['set!', have_item, 1]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', have_item, 0],
                                                            [
                                                                progn,
                                                                [
                                                                    'if',
                                                                    ['<=', alen, 512],
                                                                    ['set!', item, [call, "rt_intern_buf_ptr", ap, alen]],
                                                                    [
                                                                        'let',
                                                                        [[sub, val, [call, "rt_b_substring", src, ['fix-word', [shl, beg, 3]], ['fix-word', [shl, j, 3]]]]],
                                                                        ['set!', item, [call, "rt_b_string_to_symbol", sub]]
                                                                    ]
                                                                ],
                                                                ['set!', have_item, 1]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['!=', ['val->i64', cur_q], 7],
                                        [
                                            'let',
                                            [[qc, val, cur_q]],
                                            ['set!', is_dot, 0],
                                            [
                                                while,
                                                ['==', ['and', ['val->i64', qc], 7], 1],
                                                [
                                                    'let',
                                                    [[qhead, val, [call, "rt_b_car", qc]], [wrap, val, [call, "rt_b_cons", item, [nil]]]],
                                                    ['set!', item, [call, "rt_b_cons", qhead, wrap]],
                                                    ['set!', qc, [call, "rt_b_cdr", qc]]
                                                ]
                                            ],
                                            ['set!', cur_q, [nil]]
                                        ]
                                    ],
                                    [
                                        'let*',
                                        [
                                            [b8, i64, ['if', ['!=', ['and', cur_k, 4], 0], 8, 0]],
                                            [b4, i64, ['if', ['and', ['!=', is_dot, 0], ['!=', ['and', cur_k, 64], 0]], 4, 0]]
                                        ],
                                        ['set!', cur_k, ['or', ['and', cur_k, 67], b8, b4, 64]]
                                    ],
                                    ['set!', cur_items, [call, "rt_b_cons", item, cur_items]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['!=', depth, 0], ['!=', ['val->i64', cur_q], 7]],
                        [progn, ['call-void', "rt_w1s_pl_err", [data, "rt_d_w1s_pl_uncl"]], [ret, [nil]]]
                    ],
                    [tailcall, "rt_fbip_reverse", cur_items]
                ]
            ]
        ],
        [
            routine,
            "rt_b_parse_lisp",
            [[s, val]],
            '->',
            [val],
            [attrs, [entry, "rt_parse_lisp_val"]],
            [tailcall, "rt_w1s_parse_lisp_core", s, 1]
        ],
        [routine, "rt_parse_lisp", [[s, val]], '->', [val], [tailcall, "rt_w1s_parse_lisp_core", s, 0]],
        [
            routine,
            "rt_w1s_spaces",
            [[n, i64]],
            '->',
            [val],
            ['if', ['<=', n, 0], [ret, [data, "rt_d_empty"]]],
            [
                'let',
                [[s, val, [call, "rt_str_alloc", n]]],
                [memset, ['i64->ptr', ['+', ['-', ['val->i64', s], 2], 16]], 32, n],
                [ret, s]
            ]
        ],
        [
            routine,
            "rt_w1s_list_len",
            [[v, val]],
            '->',
            [i64],
            [
                'let',
                [[cur, i64, ['val->i64', v]], [n, i64, 0]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    ['set!', n, ['+', n, 1]],
                    ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]]
                ],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_w1s_proper_list_p",
            [[v, val]],
            '->',
            [i64],
            [
                'let',
                [[cur, i64, ['val->i64', v]]],
                [
                    while,
                    ['==', ['and', cur, 7], 1],
                    ['set!', cur, ['val->i64', [load, val, ['i64->ptr', ['-', cur, 1]], 16]]]
                ],
                [ret, ['if', ['==', cur, 7], 1, 0]]
            ]
        ],
        [
            routine,
            "rt_cli_args_list",
            [[forms, val]],
            '->',
            [val],
            ['if', ['==', ['val->i64', forms], 7], [ret, [nil]]],
            [
                'let',
                [[args, val, [call, "rt_b_car", forms]], [rest, val, [call, "rt_b_cdr", forms]]],
                [
                    'if',
                    ['or', ['!=', ['val->i64', rest], 7], ['==', [call, "rt_w1s_proper_list_p", args], 0]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_cli_args"]], [ret, [nil]]]
                ],
                [ret, args]
            ]
        ],
        [
            routine,
            "rt_w1s_fmt_prog_push_rev",
            [[items, val], [ind, i64], [sep, val], [stk, val]],
            '->',
            [val],
            [
                'let',
                [[r, val, [call, "rt_b_reverse", items]], [acc, val, stk]],
                [
                    while,
                    ['==', ['and', ['val->i64', r], 7], 1],
                    [
                        'let*',
                        [
                            [itm, val, [call, "rt_b_car", r]],
                            [job_val, val, [call, "rt_b_cons", itm, ['fix-word', [shl, ind, 3]]]],
                            [job, val, [call, "rt_b_cons", ['i64->val', 8], job_val]],
                            [sep_val, val, [call, "rt_b_cons", sep, ['i64->val', 0]]],
                            [sep_job, val, [call, "rt_b_cons", ['i64->val', 0], sep_val]]
                        ],
                        ['set!', acc, [call, "rt_b_cons", sep_job, [call, "rt_b_cons", job, acc]]],
                        ['set!', r, [call, "rt_b_cdr", r]]
                    ]
                ],
                [ret, acc]
            ]
        ],
        [
            routine,
            "rt_w1s_fmt_flat_list",
            [[xs, val]],
            '->',
            [val],
            [
                'let',
                [[acc, val, [nil]], [cur, val, xs]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    [
                        'let*',
                        [
                            [el, val, [call, "rt_b_car", cur]],
                            [s, val, ['call-rt', "rt_b_format_sexp", el]],
                            [nxt, val, [call, "rt_b_cdr", cur]]
                        ],
                        ['set!', acc, [call, "rt_b_cons", s, acc]],
                        [
                            'if',
                            ['==', ['and', ['val->i64', nxt], 7], 1],
                            ['set!', acc, [call, "rt_b_cons", [data, "rt_d_sp"], acc]]
                        ],
                        ['set!', cur, nxt]
                    ]
                ],
                [tailcall, "rt_w1s_str_join_rev", acc]
            ]
        ],
        [
            routine,
            "rt_w1s_fmt_one_form",
            [[form, val]],
            '->',
            [val],
            [
                'let*',
                [
                    [k_defun, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_defun_k"]]],
                    [k_let, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_let_k"]]],
                    [k_if, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_if_k"]]],
                    [k_list, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_list_k"]]],
                    [k_catch, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_catch_k"]]],
                    [k_while, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_while_k"]]],
                    [k_progn, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_progn_k"]]],
                    [k_and, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_and_k"]]],
                    [k_or, val, [call, "rt_b_string_to_symbol", [data, "rt_d_w1s_or_k"]]],
                    [init_pair, val, [call, "rt_b_cons", form, ['i64->val', 0]]],
                    [init_job, val, [call, "rt_b_cons", ['i64->val', 8], init_pair]],
                    [stk, val, [call, "rt_b_cons", init_job, [nil]]],
                    [out, val, [nil]]
                ],
                [
                    while,
                    ['==', ['and', ['val->i64', stk], 7], 1],
                    ['call-void', "rt_w1s_sb_tick"],
                    [
                        'let*',
                        [
                            [top, val, [call, "rt_b_car", stk]],
                            ['rem', val, [call, "rt_b_cdr", stk]],
                            [tag, i64, [sar, ['val->i64', [call, "rt_b_car", top]], 3]],
                            [payload, val, [call, "rt_b_cdr", top]],
                            [v, val, [call, "rt_b_car", payload]],
                            [ind, i64, [sar, ['val->i64', [call, "rt_b_cdr", payload]], 3]]
                        ],
                        ['set!', stk, 'rem'],
                        [
                            'if',
                            ['==', tag, 0],
                            ['set!', out, [call, "rt_b_cons", v, out]],
                            [
                                'if',
                                ['or', ['!=', ['and', ['val->i64', v], 7], 1], ['==', [call, "rt_w1s_proper_list_p", v], 0]],
                                ['set!', out, [call, "rt_b_cons", ['call-rt', "rt_b_format_sexp", v], out]],
                                [
                                    'let*',
                                    [[hd, val, [call, "rt_b_car", v]], [n, i64, [call, "rt_w1s_list_len", v]], [handled, i64, 0]],
                                    [
                                        'if',
                                        ['and', ['==', ['val->i64', hd], ['val->i64', k_defun]], ['>=', n, 4]],
                                        [
                                            'let*',
                                            [
                                                [nm, val, ['call-rt', "rt_b_format_sexp", [call, "rt_b_cadr", v]]],
                                                [ps, val, [call, "rt_b_cadr", [call, "rt_b_cdr", v]]],
                                                [body, val, [call, "rt_b_cddr", [call, "rt_b_cdr", v]]],
                                                [
                                                    pstr,
                                                    val,
                                                    [
                                                        'if',
                                                        ['==', ['val->i64', ps], 7],
                                                        [data, "rt_d_w1s_fp_empty_p"],
                                                        ['call-rt', "rt_b_format_sexp", ps]
                                                    ]
                                                ],
                                                [
                                                    hdr,
                                                    val,
                                                    [
                                                        call,
                                                        "rt_str_append2",
                                                        [call, "rt_str_append2", [data, "rt_d_lparen"], [data, "rt_d_w1s_fp_defun_p"]],
                                                        [call, "rt_str_append2", nm, [call, "rt_str_append2", [data, "rt_d_sp"], pstr]]
                                                    ]
                                                ],
                                                [bflat, val, [call, "rt_w1s_fmt_flat_list", body]],
                                                [
                                                    flat,
                                                    val,
                                                    [
                                                        call,
                                                        "rt_str_append2",
                                                        hdr,
                                                        [call, "rt_str_append2", [data, "rt_d_sp"], [call, "rt_str_append2", bflat, [data, "rt_d_rparen"]]]
                                                    ]
                                                ],
                                                [flen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', flat], 2]], 8]]
                                            ],
                                            [
                                                'if',
                                                ['<=', ['+', flen, ind], 88],
                                                ['set!', out, [call, "rt_b_cons", flat, out]],
                                                [
                                                    'let*',
                                                    [
                                                        [nind, i64, ['+', ind, 2]],
                                                        [pad, val, [call, "rt_str_append2", [data, "rt_d_nl"], [call, "rt_w1s_spaces", nind]]],
                                                        [
                                                            rp_job,
                                                            val,
                                                            [call, "rt_b_cons", ['i64->val', 0], [call, "rt_b_cons", [data, "rt_d_rparen"], ['i64->val', 0]]]
                                                        ]
                                                    ],
                                                    ['set!', stk, [call, "rt_w1s_fmt_prog_push_rev", body, nind, pad, [call, "rt_b_cons", rp_job, stk]]],
                                                    ['set!', out, [call, "rt_b_cons", hdr, out]]
                                                ]
                                            ],
                                            ['set!', handled, 1]
                                        ]
                                    ],
                                    [
                                        'if',
                                        ['==', handled, 0],
                                        [
                                            'let*',
                                            [
                                                [flat, val, ['call-rt', "rt_b_format_sexp", v]],
                                                [flen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', flat], 2]], 8]]
                                            ],
                                            [
                                                'if',
                                                ['<=', ['+', flen, ind], 88],
                                                ['set!', out, [call, "rt_b_cons", flat, out]],
                                                [
                                                    'let',
                                                    [
                                                        [
                                                            rp_job,
                                                            val,
                                                            [call, "rt_b_cons", ['i64->val', 0], [call, "rt_b_cons", [data, "rt_d_rparen"], ['i64->val', 0]]]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['==', ['val->i64', hd], ['val->i64', k_let]],
                                                            ['>=', n, 3],
                                                            ['==', ['and', ['val->i64', [call, "rt_b_cadr", v]], 7], 1]
                                                        ],
                                                        [
                                                            'let*',
                                                            [
                                                                [bnds, val, [call, "rt_b_cadr", v]],
                                                                [body, val, [call, "rt_b_cddr", v]],
                                                                [bindind, i64, ['+', ind, 6]],
                                                                [bodyind, i64, ['+', ind, 2]],
                                                                [bpad, val, [call, "rt_str_append2", [data, "rt_d_nl"], [call, "rt_w1s_spaces", bindind]]],
                                                                [pad, val, [call, "rt_str_append2", [data, "rt_d_nl"], [call, "rt_w1s_spaces", bodyind]]],
                                                                [s1, val, [call, "rt_b_cons", rp_job, stk]],
                                                                [s2, val, [call, "rt_w1s_fmt_prog_push_rev", body, bodyind, pad, s1]],
                                                                [s3, val, [call, "rt_b_cons", rp_job, s2]],
                                                                [s4, val, [call, "rt_w1s_fmt_prog_push_rev", [call, "rt_b_cdr", bnds], bindind, bpad, s3]],
                                                                [b0, val, [call, "rt_b_cons", [call, "rt_b_car", bnds], ['fix-word', [shl, bindind, 3]]]],
                                                                [b0_job, val, [call, "rt_b_cons", ['i64->val', 8], b0]]
                                                            ],
                                                            ['set!', stk, [call, "rt_b_cons", b0_job, s4]],
                                                            [
                                                                'set!',
                                                                out,
                                                                [
                                                                    call,
                                                                    "rt_b_cons",
                                                                    [call, "rt_str_append2", [data, "rt_d_lparen"], [data, "rt_d_w1s_fp_let_p"]],
                                                                    out
                                                                ]
                                                            ],
                                                            ['set!', handled, 1]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        [
                                                            'and',
                                                            ['==', handled, 0],
                                                            ['==', ['val->i64', hd], ['val->i64', k_if]],
                                                            ['or', ['==', n, 3], ['==', n, 4]]
                                                        ],
                                                        [
                                                            'let*',
                                                            [
                                                                [tst, val, [call, "rt_b_cadr", v]],
                                                                [thn, val, [call, "rt_b_cadr", [call, "rt_b_cdr", v]]],
                                                                [r3, val, [call, "rt_b_cddr", [call, "rt_b_cdr", v]]],
                                                                [pad, val, [call, "rt_str_append2", [data, "rt_d_nl"], [call, "rt_w1s_spaces", ['+', ind, 2]]]],
                                                                [s1, val, [call, "rt_b_cons", rp_job, stk]],
                                                                [s2, val, s1]
                                                            ],
                                                            [
                                                                'if',
                                                                ['==', ['and', ['val->i64', r3], 7], 1],
                                                                [
                                                                    'let*',
                                                                    [
                                                                        [
                                                                            alt_job,
                                                                            val,
                                                                            [
                                                                                call,
                                                                                "rt_b_cons",
                                                                                ['i64->val', 8],
                                                                                [call, "rt_b_cons", [call, "rt_b_car", r3], ['fix-word', [shl, ['+', ind, 2], 3]]]
                                                                            ]
                                                                        ],
                                                                        [pad_job, val, [call, "rt_b_cons", ['i64->val', 0], [call, "rt_b_cons", pad, ['i64->val', 0]]]]
                                                                    ],
                                                                    ['set!', s2, [call, "rt_b_cons", pad_job, [call, "rt_b_cons", alt_job, s1]]]
                                                                ]
                                                            ],
                                                            [
                                                                'let*',
                                                                [
                                                                    [
                                                                        thn_job,
                                                                        val,
                                                                        [
                                                                            call,
                                                                            "rt_b_cons",
                                                                            ['i64->val', 8],
                                                                            [call, "rt_b_cons", thn, ['fix-word', [shl, ['+', ind, 2], 3]]]
                                                                        ]
                                                                    ],
                                                                    [pad_job, val, [call, "rt_b_cons", ['i64->val', 0], [call, "rt_b_cons", pad, ['i64->val', 0]]]],
                                                                    [
                                                                        tst_job,
                                                                        val,
                                                                        [
                                                                            call,
                                                                            "rt_b_cons",
                                                                            ['i64->val', 8],
                                                                            [call, "rt_b_cons", tst, ['fix-word', [shl, ['+', ind, 4], 3]]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    'set!',
                                                                    stk,
                                                                    [call, "rt_b_cons", tst_job, [call, "rt_b_cons", pad_job, [call, "rt_b_cons", thn_job, s2]]]
                                                                ],
                                                                [
                                                                    'set!',
                                                                    out,
                                                                    [
                                                                        call,
                                                                        "rt_b_cons",
                                                                        [call, "rt_str_append2", [data, "rt_d_lparen"], [data, "rt_d_w1s_fp_if_p"]],
                                                                        out
                                                                    ]
                                                                ],
                                                                ['set!', handled, 1]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['and', ['==', handled, 0], ['==', ['val->i64', hd], ['val->i64', k_while]], ['>=', n, 3]],
                                                        [
                                                            'let*',
                                                            [
                                                                [wcond, val, [call, "rt_b_cadr", v]],
                                                                [body, val, [call, "rt_b_cddr", v]],
                                                                [nind, i64, ['+', ind, 2]],
                                                                [pad, val, [call, "rt_str_append2", [data, "rt_d_nl"], [call, "rt_w1s_spaces", nind]]],
                                                                [s1, val, [call, "rt_b_cons", rp_job, stk]],
                                                                [s2, val, [call, "rt_w1s_fmt_prog_push_rev", body, nind, pad, s1]],
                                                                [
                                                                    cjob,
                                                                    val,
                                                                    [
                                                                        call,
                                                                        "rt_b_cons",
                                                                        ['i64->val', 8],
                                                                        [call, "rt_b_cons", wcond, ['fix-word', [shl, ['+', ind, 7], 3]]]
                                                                    ]
                                                                ]
                                                            ],
                                                            ['set!', stk, [call, "rt_b_cons", cjob, s2]],
                                                            [
                                                                'set!',
                                                                out,
                                                                [
                                                                    call,
                                                                    "rt_b_cons",
                                                                    [call, "rt_str_append2", [data, "rt_d_lparen"], [data, "rt_d_w1s_fp_while_p"]],
                                                                    out
                                                                ]
                                                            ],
                                                            ['set!', handled, 1]
                                                        ]
                                                    ],
                                                    [
                                                        'if',
                                                        ['==', handled, 0],
                                                        [
                                                            'let',
                                                            [[is_blk, i64, 0]],
                                                            [
                                                                'if',
                                                                [
                                                                    'or',
                                                                    ['and', ['==', ['val->i64', hd], ['val->i64', k_list]], ['>=', n, 4]],
                                                                    ['and', ['==', ['val->i64', hd], ['val->i64', k_catch]], ['>=', n, 2]],
                                                                    ['and', ['==', ['val->i64', hd], ['val->i64', k_progn]], ['>=', n, 2]],
                                                                    ['and', ['==', ['val->i64', hd], ['val->i64', k_and]], ['>=', n, 3]],
                                                                    ['and', ['==', ['val->i64', hd], ['val->i64', k_or]], ['>=', n, 3]]
                                                                ],
                                                                ['set!', is_blk, 1]
                                                            ],
                                                            [
                                                                'if',
                                                                ['!=', is_blk, 0],
                                                                [
                                                                    'let*',
                                                                    [
                                                                        [nind, i64, ['+', ind, 2]],
                                                                        [pad, val, [call, "rt_str_append2", [data, "rt_d_nl"], [call, "rt_w1s_spaces", nind]]],
                                                                        [s1, val, [call, "rt_b_cons", rp_job, stk]],
                                                                        [bname, val, [call, "rt_b_symbol_to_string", hd]]
                                                                    ],
                                                                    ['set!', stk, [call, "rt_w1s_fmt_prog_push_rev", [call, "rt_b_cdr", v], nind, pad, s1]],
                                                                    ['set!', out, [call, "rt_b_cons", [call, "rt_str_append2", [data, "rt_d_lparen"], bname], out]]
                                                                ],
                                                                ['set!', out, [call, "rt_b_cons", flat, out]]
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
                [tailcall, "rt_w1s_str_join_rev", out]
            ]
        ],
        [
            routine,
            "rt_b_format_program",
            [[forms, val]],
            '->',
            [val],
            [
                'if',
                ['==', ['tc-load', sandbox], 2],
                [
                    'let',
                    [[slim, i64, ['tc-load', 'stack-limit']]],
                    ['if', ['and', ['!=', slim, 0], ['u<=', ['fp-get'], slim]], ['call-void', "rt_sb_stack_err"]]
                ]
            ],
            ['call-void', "rt_w1s_sb_tick"],
            ['if', ['==', ['val->i64', forms], 7], [ret, [data, "rt_d_empty"]]],
            [
                'let',
                [[cur, val, forms], [acc, val, [nil]]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['call-void', "rt_w1s_sb_tick"],
                    [
                        'let*',
                        [
                            [f, val, [call, "rt_b_car", cur]],
                            [nxt, val, [call, "rt_b_cdr", cur]],
                            [fstr, val, [call, "rt_w1s_fmt_one_form", f]]
                        ],
                        ['set!', acc, [call, "rt_b_cons", fstr, acc]],
                        [
                            'if',
                            ['==', ['and', ['val->i64', nxt], 7], 1],
                            ['set!', acc, [call, "rt_b_cons", [data, "rt_d_w1s_fp_nl2"], acc]]
                        ],
                        ['set!', cur, nxt]
                    ]
                ],
                ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
                ['set!', acc, [call, "rt_b_cons", [data, "rt_d_w1s_fp_nl"], acc]],
                [tailcall, "rt_w1s_str_join_rev", acc]
            ]
        ]
    ].

%% Returns Wave 1 System CLI entry helpers for loading file/source arguments and emitting
%% formatted S-exp, raw string, binary ELF, or hex-decoded ELF outputs.
xa_air_rt_w1s_cli_routines() ->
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
                    [slen, i64, [load, i64, ['i64->ptr', ['-', ['val->i64', content], 2]], 8]],
                    [pos, i64, 0],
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
                        [
                            while,
                            ['and', ['<', eol, slen], ['!=', [zext, i64, [load, i8, bp, eol]], 10]],
                            ['set!', eol, ['+', eol, 1]]
                        ],
                        [
                            'let',
                            [[ls, i64, pos], [le, i64, eol]],
                            ['set!', pos, ['if', ['<', eol, slen], ['+', eol, 1], eol]],
                            [
                                while,
                                ['<', ls, le],
                                [
                                    'let',
                                    [[c, i64, [zext, i64, [load, i8, bp, ls]]]],
                                    ['if', ['or', ['==', c, 32], ['==', c, 9], ['==', c, 13]], ['set!', ls, ['+', ls, 1]], [break]]
                                ]
                            ],
                            [
                                while,
                                ['>', le, ls],
                                [
                                    'let',
                                    [[c, i64, [zext, i64, [load, i8, bp, ['-', le, 1]]]]],
                                    ['if', ['or', ['==', c, 32], ['==', c, 9], ['==', c, 13]], ['set!', le, ['-', le, 1]], [break]]
                                ]
                            ],
                            [
                                'if',
                                ['and', ['<', ls, le], ['!=', [zext, i64, [load, i8, bp, ls]], 35]],
                                [
                                    'let*',
                                    [
                                        [
                                            fname,
                                            val,
                                            [call, "rt_b_substring", content, ['fix-word', [shl, ls, 3]], ['fix-word', [shl, le, 3]]]
                                        ],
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
                                            ['set!', forms, tl],
                                            ['set!', acc, [call, "rt_b_cons", hd, acc]]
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
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', cstr, 0], [ret, 0]],
            [
                'let*',
                [
                    [sobj, i64, ['-', ['val->i64', s], 2]],
                    [slen, i64, [load, i64, ['i64->ptr', sobj], 8]],
                    [sp, ptr, ['i64->ptr', ['+', sobj, 16]]],
                    [cp, ptr, ['i64->ptr', cstr]],
                    [i, i64, 0]
                ],
                [
                    while,
                    ['<', i, slen],
                    [
                        'let',
                        [[cc, i64, [zext, i64, [load, i8, cp, i]]]],
                        ['if', ['!=', cc, [zext, i64, [load, i8, sp, i]]], [ret, 0]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                ['if', ['==', [zext, i64, [load, i8, cp, slen]], 0], [ret, 1], [ret, 0]]
            ]
        ],
        [
            routine,
            "rt_cli_validate_u64",
            [[val_cstr, i64], [max_v, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', val_cstr, 0], [ret, 0]],
            [
                'let',
                [[p, ptr, ['i64->ptr', val_cstr]], [acc, i64, 0], [n, i64, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[c, i64, [zext, i64, [load, i8, p, n]]]],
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
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['==', val_cstr, 0], [ret, 0]],
            [
                'let',
                [[p, ptr, ['i64->ptr', val_cstr]], [i, i64, 0]],
                [
                    'let',
                    [[c0, i64, [zext, i64, [load, i8, p, 0]]]],
                    ['if', ['or', ['==', c0, 45], ['==', c0, 43]], ['set!', i, 1]]
                ],
                [
                    'let',
                    [[start, i64, i]],
                    [
                        while,
                        ['==', 1, 1],
                        [
                            'let',
                            [[c, i64, [zext, i64, [load, i8, p, i]]]],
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
            [[flag_cstr, i64], [val_cstr, i64], [detail, val]],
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
        ],
        [
            routine,
            "rt_cli_is_val_flag",
            [[arg, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_call"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_arg"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_args"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_filearg"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_filearg2"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_alnfile"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_alnman"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_out"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_outelf"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_outhex"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_jitaln"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_rinit"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_rstep"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_rreply"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_tsep"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_sfile"]], 0], [ret, 1]],
            [ret, 0]
        ],
        [
            routine,
            "rt_cli_is_bool_flag",
            [[arg, i64]],
            '->',
            [i64],
            [attrs, noguard],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_raw"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_fmtp"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_gcst"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_prof"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_profj"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_sbw"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_compd"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_notc"]], 0], [ret, 1]],
            ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_strict"]], 0], [ret, 1]],
            [ret, 0]
        ],
        [
            routine,
            "rt_cli_validate_flags",
            nil,
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [argc, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argc"]], 0]],
                    [argv, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_argv"]], 0]],
                    [i, i64, 1]
                ],
                ['if', ['==', argv, 0], [ret]],
                [
                    while,
                    ['<', i, argc],
                    [
                        'let',
                        [[arg, i64, [loadx, i64, ['i64->ptr', argv], i, 8, 0]]],
                        ['if', ['==', arg, 0], [break]],
                        ['if', ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_dd"]], 0], [ret]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_gcsz"]], 0],
                                ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_gcth"]], 0]
                            ],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                [
                                    'let',
                                    [[v, i64, [loadx, i64, ['i64->ptr', argv], i, 8, 0]]],
                                    [
                                        'if',
                                        ['==', [call, "rt_cli_validate_u64", v, 4294967296], 0],
                                        ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invgc"]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_s"]], 0],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                [
                                    'let',
                                    [[v, i64, [loadx, i64, ['i64->ptr', argv], i, 8, 0]]],
                                    [
                                        'if',
                                        ['==', [call, "rt_cli_validate_u64", v, 1099511627776], 0],
                                        ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invs"]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_bench"]], 0],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                [
                                    'let',
                                    [[v, i64, [loadx, i64, ['i64->ptr', argv], i, 8, 0]]],
                                    [
                                        'if',
                                        ['==', [call, "rt_cli_validate_u64", v, 4294967295], 0],
                                        ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invb"]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['!=', [call, "rt_cli_cstr_eq_str", arg, [data, "rt_d_w1s_fl_intarg"]], 0],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                [
                                    'let',
                                    [[v, i64, [loadx, i64, ['i64->ptr', argv], i, 8, 0]]],
                                    [
                                        'if',
                                        ['==', [call, "rt_cli_validate_int", v], 0],
                                        ['call-void', "rt_cli_vcf_die_invalid", arg, v, [data, "rt_d_w1s_vcf_invint"]]
                                    ]
                                ],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        [
                            'if',
                            ['!=', [call, "rt_cli_is_val_flag", arg], 0],
                            [
                                progn,
                                ['set!', i, ['+', i, 1]],
                                ['if', ['>=', i, argc], ['call-void', "rt_cli_vcf_die_missing", arg]],
                                ['set!', i, ['+', i, 1]],
                                [continue]
                            ]
                        ],
                        ['if', ['!=', [call, "rt_cli_is_bool_flag", arg], 0], [progn, ['set!', i, ['+', i, 1]], [continue]]],
                        ['call-void', "rt_cli_vcf_die_unknown", arg],
                        [break]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_cli_repl_cstr_eq",
            [[a, i64], [b, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[pa, ptr, ['i64->ptr', a]], [pb, ptr, ['i64->ptr', b]], [i, i64, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[ca, i64, [zext, i64, [load, i8, pa, i]]], [cb, i64, [zext, i64, [load, i8, pb, i]]]],
                        ['if', ['!=', ca, cb], [ret, 0]],
                        ['if', ['==', ca, 0], [ret, 1]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_cli_repl_readline",
            [[fd, i64], [line_buf, i64], [in_buf, i64], [st_ptr, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [
                    [lp, ptr, ['i64->ptr', line_buf]],
                    [ip, ptr, ['i64->ptr', in_buf]],
                    [sp, ptr, ['i64->ptr', st_ptr]],
                    [n, i64, 0],
                    [got, i64, 0]
                ],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[pos, i64, [load, i64, sp, 0]], [end_i, i64, [load, i64, sp, 8]], [ch, i64, -1]],
                        [
                            'if',
                            ['<', pos, end_i],
                            [progn, ['set!', ch, [zext, i64, [load, i8, ip, pos]]], [store, i64, sp, 0, ['+', pos, 1]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[rc, i64, [sys, read, fd, in_buf, 65536]]],
                                    ['if', ['==', rc, -4], [continue]],
                                    ['if', ['<=', rc, 0], [break]],
                                    [store, i64, sp, 8, rc],
                                    ['set!', ch, [zext, i64, [load, i8, ip, 0]]],
                                    [store, i64, sp, 0, 1],
                                    [break]
                                ]
                            ]
                        ],
                        ['if', ['<', ch, 0], ['if', ['==', got, 0], [ret, -1], [break]]],
                        ['set!', got, 1],
                        ['if', ['==', ch, 10], [break]],
                        ['if', ['<', n, 65534], [progn, [store, i8, lp, n, [trunc, i8, ch]], ['set!', n, ['+', n, 1]]]]
                    ]
                ],
                [
                    'if',
                    ['and', ['>', n, 0], ['==', [zext, i64, [load, i8, lp, ['-', n, 1]]], 13]],
                    ['set!', n, ['-', n, 1]]
                ],
                [store, i8, lp, n, [trunc, i8, 0]],
                [ret, n]
            ]
        ],
        [
            routine,
            "rt_cli_run_repl",
            [
                [init_cstr, i64],
                [step_cstr, i64],
                [reply_cstr, i64],
                [tsep_cstr, i64],
                [sfile_cstr, i64],
                [raw_flag, i64]
            ],
            '->',
            nil,
            [
                'let',
                [[etab, i64, ['sym-addr', "xa_exports_table"]]],
                [
                    'if',
                    ['or', ['==', init_cstr, 0], ['==', step_cstr, 0]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_bad_call"]], [ret]]
                ],
                [
                    'let',
                    [
                        [init_clo, val, [call, "rt_find_export", etab, init_cstr]],
                        [step_clo, val, [call, "rt_find_export", etab, step_cstr]],
                        [reply_clo, val, ['if', ['!=', reply_cstr, 0], [call, "rt_find_export", etab, reply_cstr], [nil]]]
                    ],
                    [
                        'if',
                        [
                            'or',
                            ['==', ['val->i64', init_clo], 0],
                            ['==', ['val->i64', step_clo], 0],
                            ['and', ['!=', reply_cstr, 0], ['==', ['val->i64', reply_clo], 0]]
                        ],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_bad_call"]], [ret]]
                    ],
                    [
                        'let*',
                        [[state, val, [call, "rt_apply_list", init_clo, [nil]]], [fd, i64, 0]],
                        [
                            'if',
                            ['!=', sfile_cstr, 0],
                            [
                                progn,
                                ['set!', fd, [sys, openat, -100, sfile_cstr, 0, 0]],
                                ['if', ['<', fd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret]]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [line_buf, i64, [call, "rt_w1s_mmap_anon", 65536, 0]],
                                [turn_buf, i64, [call, "rt_w1s_mmap_anon", 1048576, 0]],
                                [in_buf, i64, [call, "rt_w1s_mmap_anon", 65536, 0]],
                                [rb_st_addr, i64, ['ptr->i64', [alloca, 16]]],
                                [turn_num, i64, 0],
                                [eof_flag, i64, 0]
                            ],
                            [
                                'if',
                                ['or', ['<=', line_buf, 0], ['<=', turn_buf, 0], ['<=', in_buf, 0]],
                                [
                                    progn,
                                    ['if', ['>', line_buf, 0], ['sys-void', munmap, line_buf, 65536]],
                                    ['if', ['>', turn_buf, 0], ['sys-void', munmap, turn_buf, 1048576]],
                                    ['if', ['>', in_buf, 0], ['sys-void', munmap, in_buf, 65536]],
                                    ['if', ['and', ['!=', sfile_cstr, 0], ['>=', fd, 0]], ['sys-void', close, fd]],
                                    ['call-void', "rt_w1s_io_err"],
                                    [ret]
                                ]
                            ],
                            [store, i64, ['i64->ptr', rb_st_addr], 0, 0],
                            [store, i64, ['i64->ptr', rb_st_addr], 8, 0],
                            [
                                while,
                                ['==', eof_flag, 0],
                                [
                                    'let',
                                    [[tlen, i64, 0]],
                                    [
                                        'if',
                                        ['!=', tsep_cstr, 0],
                                        [
                                            while,
                                            ['==', 1, 1],
                                            [
                                                'let',
                                                [[rlen, i64, [call, "rt_cli_repl_readline", fd, line_buf, in_buf, rb_st_addr]]],
                                                ['if', ['<', rlen, 0], [progn, ['set!', eof_flag, 1], [break]]],
                                                ['if', ['!=', [call, "rt_cli_repl_cstr_eq", line_buf, tsep_cstr], 0], [break]],
                                                [
                                                    'if',
                                                    ['>', tlen, 0],
                                                    [
                                                        'if',
                                                        ['<', tlen, 1048570],
                                                        [progn, [store, i8, ['i64->ptr', turn_buf], tlen, [trunc, i8, 10]], ['set!', tlen, ['+', tlen, 1]]]
                                                    ]
                                                ],
                                                [
                                                    'if',
                                                    ['and', ['>', rlen, 0], ['<', ['+', tlen, rlen], 1048570]],
                                                    [
                                                        progn,
                                                        [memcpy, ['i64->ptr', ['+', turn_buf, tlen]], ['i64->ptr', line_buf], rlen],
                                                        ['set!', tlen, ['+', tlen, rlen]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'let',
                                            [[rlen, i64, [call, "rt_cli_repl_readline", fd, line_buf, in_buf, rb_st_addr]]],
                                            ['if', ['<', rlen, 0], [break]],
                                            [
                                                'if',
                                                ['>', rlen, 0],
                                                [progn, [memcpy, ['i64->ptr', turn_buf], ['i64->ptr', line_buf], rlen], ['set!', tlen, rlen]]
                                            ]
                                        ]
                                    ],
                                    ['if', ['and', ['!=', eof_flag, 0], ['==', tlen, 0]], [break]],
                                    [
                                        'let',
                                        [[tp, ptr, ['i64->ptr', turn_buf]], [s, i64, 0], [e, i64, tlen]],
                                        [
                                            while,
                                            ['<', s, e],
                                            [
                                                'let',
                                                [[c, i64, [zext, i64, [load, i8, tp, s]]]],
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
                                                'let',
                                                [[c, i64, [zext, i64, [load, i8, tp, ['-', e, 1]]]]],
                                                [
                                                    'if',
                                                    ['or', ['==', c, 32], ['==', c, 9], ['==', c, 10], ['==', c, 13]],
                                                    ['set!', e, ['-', e, 1]],
                                                    [break]
                                                ]
                                            ]
                                        ],
                                        ['if', ['>=', s, e], [continue]],
                                        ['if', ['and', ['==', tsep_cstr, 0], ['==', [zext, i64, [load, i8, tp, s]], 35]], [continue]],
                                        [
                                            'if',
                                            ['==', ['-', e, s], 4],
                                            [
                                                'let',
                                                [
                                                    [c0, i64, ['or', [zext, i64, [load, i8, tp, s]], 32]],
                                                    [c1, i64, ['or', [zext, i64, [load, i8, tp, ['+', s, 1]]], 32]],
                                                    [c2, i64, ['or', [zext, i64, [load, i8, tp, ['+', s, 2]]], 32]],
                                                    [c3, i64, ['or', [zext, i64, [load, i8, tp, ['+', s, 3]]], 32]]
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
                                                        [
                                                            'if',
                                                            ['!=', reply_cstr, 0],
                                                            [call, "rt_apply_list", reply_clo, [call, "rt_b_cons", state, [nil]]],
                                                            state
                                                        ]
                                                    ],
                                                    [
                                                        outs,
                                                        val,
                                                        ['if', ['==', ['and', ['val->i64', outv], 7], 2], outv, [call, "rt_b_format_sexp", outv]]
                                                    ]
                                                ],
                                                ['set!', turn_num, ['+', turn_num, 1]],
                                                [
                                                    'if',
                                                    ['!=', raw_flag, 0],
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
                    ]
                ]
            ]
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
                    'if',
                    ['or', ['==', ['val->i64', pfx_clo], 0], ['==', ['val->i64', comp_clo], 0]],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_bad_call"]], [ret]]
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
                                'let*',
                                [[lobj, i64, ['-', ['val->i64', line], 2]], [slen, i64, [load, i64, ['i64->ptr', lobj], 8]]],
                                ['if', ['<=', slen, 0], [continue]],
                                [
                                    'let*',
                                    [[lp, ptr, ['i64->ptr', ['+', lobj, 16]]], [b0, i64, [zext, i64, [load, i8, lp, 0]]]],
                                    ['if', ['==', b0, 113], [break]],
                                    [
                                        'let',
                                        [[is_man, i64, ['if', ['==', b0, 109], 1, 0]], [p1, i64, 0]],
                                        [
                                            while,
                                            ['<', p1, slen],
                                            [
                                                'let',
                                                [[c, i64, [zext, i64, [load, i8, lp, p1]]]],
                                                ['if', ['or', ['==', c, 9], ['==', c, 32]], [break]],
                                                ['set!', p1, ['+', p1, 1]]
                                            ]
                                        ],
                                        ['if', ['>=', p1, slen], [continue]],
                                        [
                                            'let',
                                            [[p2, i64, ['+', p1, 1]]],
                                            [
                                                while,
                                                ['<', p2, slen],
                                                [
                                                    'let',
                                                    [[c, i64, [zext, i64, [load, i8, lp, p2]]]],
                                                    ['if', ['or', ['==', c, 9], ['==', c, 32]], [break]],
                                                    ['set!', p2, ['+', p2, 1]]
                                                ]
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
                                                            'if',
                                                            ['!=', is_man, 0],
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
            "rt_cli_write_elf_hex",
            [[path, val], [hex_str, val]],
            '->',
            nil,
            [
                'if',
                ['!=', ['and', ['val->i64', hex_str], 7], 2],
                [progn, ['call-void', "rt_err_not_str"], [ret]]
            ],
            [
                'let*',
                [[ho0, i64, ['-', ['val->i64', hex_str], 2]], [slen, i64, [load, i64, ['i64->ptr', ho0], 8]]],
                ['if', ['!=', ['and', slen, 1], 0], [progn, ['call-void', "rt_err_type"], [ret]]],
                [
                    'let*',
                    [[nbytes, i64, [shr, slen, 1]], [raw, val, [call, "rt_w1s_str_alloc_large", nbytes, 0]]],
                    [
                        'if',
                        ['>', nbytes, 0],
                        [
                            'let',
                            [
                                [hp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', hex_str], 2], 16]]],
                                [dp, ptr, ['i64->ptr', ['+', ['-', ['val->i64', raw], 2], 16]]],
                                [i, i64, 0]
                            ],
                            [
                                while,
                                ['<', i, nbytes],
                                [
                                    'let*',
                                    [
                                        [j, i64, [shl, i, 1]],
                                        [c0, i64, [zext, i64, [load, i8, hp, j]]],
                                        [c1, i64, [zext, i64, [load, i8, hp, ['+', j, 1]]]],
                                        [l0, i64, ['or', c0, 32]],
                                        [l1, i64, ['or', c1, 32]],
                                        [
                                            h0,
                                            i64,
                                            [
                                                'if',
                                                ['and', ['>=', c0, 48], ['<=', c0, 57]],
                                                ['-', c0, 48],
                                                ['if', ['and', ['>=', l0, 97], ['<=', l0, 102]], ['-', l0, 87], -1]
                                            ]
                                        ],
                                        [
                                            h1,
                                            i64,
                                            [
                                                'if',
                                                ['and', ['>=', c1, 48], ['<=', c1, 57]],
                                                ['-', c1, 48],
                                                ['if', ['and', ['>=', l1, 97], ['<=', l1, 102]], ['-', l1, 87], -1]
                                            ]
                                        ]
                                    ],
                                    ['if', ['or', ['<', h0, 0], ['<', h1, 0]], [progn, ['call-void', "rt_err_type"], [ret]]],
                                    [store, i8, dp, i, [trunc, i8, ['or', [shl, h0, 4], h1]]],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ]
                        ]
                    ],
                    [
                        'let',
                        [['_wr', val, [call, "rt_b_bytes_write_file", raw, path, ['fix-word', [shl, 493, 3]]]]],
                        [ret]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_w1s_env_flag1",
            [[pfx, val], [plen, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]], [idx, i64, 0]],
                ['if', ['==', envp, 0], [ret, 0]],
                [
                    while,
                    ['==', 1, 1],
                    [
                        'let',
                        [[ent, i64, [loadx, i64, ['i64->ptr', envp], idx, 8, 0]]],
                        ['if', ['==', ent, 0], [break]],
                        ['if', ['!=', [call, "rt_cli_env_prefix_eq1", ent, pfx, plen], 0], [ret, 1]],
                        ['set!', idx, ['+', idx, 1]]
                    ]
                ],
                [ret, 0]
            ]
        ],
        [
            routine,
            "rt_w1s_helper_spawn",
            [[kind, i64], [start, i64], ['end', i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    static,
                    ['if', ['and', ['==', kind, 1], ['u>=', start, 'end']], [ret, -1]],
                    [
                        'let',
                        [[m, i64, [sys, mmap, 0, 131072, 3, 34, -1, 0]]],
                        ['if', ['or', ['<=', m, 0], ['u>', m, -4096]], [ret, -1]],
                        [
                            'let*',
                            [
                                [stk, i64, ['and', ['+', m, 65535], -65536]],
                                [tail, i64, ['-', ['+', m, 131072], ['+', stk, 65536]]],
                                [sp, i64, ['+', stk, 65464]]
                            ],
                            ['if', ['u>', stk, m], ['sys-void', munmap, m, ['-', stk, m]]],
                            ['if', ['>', tail, 0], ['sys-void', munmap, ['+', stk, 65536], tail]],
                            [impl, [aarch64, ['set!', sp, ['+', stk, 65472]]]],
                            [store, i64, ['i64->ptr', sp], 0, [sys, getpid]],
                            [store, i64, ['i64->ptr', sp], 8, kind],
                            [store, i64, ['i64->ptr', sp], 16, start],
                            [store, i64, ['i64->ptr', sp], 24, 'end'],
                            [
                                'let',
                                [[pid, i64, [call, "rt_w1s_helper_fork", sp]]],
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
            '->',
            [i64],
            [attrs, noguard],
            [
                impl,
                [
                    static,
                    [
                        'let',
                        [[pid, i64, [sys, clone, 256, sp, 0, 0, 0]]],
                        ['if', ['==', pid, 0], [tailcall, "rt_w1s_helper_main"]],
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
                        [[ts, ptr, [alloca, 16]], [n, i64, 0], [waited, i64, 0]],
                        [store, i64, ts, 0, 0],
                        [store, i64, ts, 8, 1000000],
                        [
                            while,
                            ['<', n, 64],
                            [
                                'let',
                                [[rc, i64, [sys, wait4, -1, 0, 2147483649, 0]]],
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
            [[sig, i64], [info, i64], [uc, i64]],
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
        ],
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
                        [[ts, ptr, [alloca, 16]], [sa, ptr, [alloca, 32]], [mb, i64, ['+', ['fp-get'], 8]], [sig, i64, 1]],
                        [impl, [aarch64, ['set!', mb, ['+', ['fp-get'], 16]]]],
                        [
                            'if',
                            ['<', [sys, close_range, 0, 4294967295, 0], 0],
                            [
                                'let',
                                [[fd, i64, 0]],
                                [while, ['<=', fd, 1024], ['sys-void', close, fd], ['set!', fd, ['+', fd, 1]]]
                            ]
                        ],
                        [store, i64, sa, 0, 1],
                        [store, i64, sa, 8, 0],
                        [store, i64, sa, 16, 0],
                        [store, i64, sa, 24, 0],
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
                        [store, i64, sa, 0, ['sym-addr', "rt_w1s_helper_fault"]],
                        [store, i64, sa, 8, 67108864],
                        [store, i64, sa, 16, ['sym-addr', "rt_w1s_helper_fault"]],
                        ['sys-void', rt_sigaction, 11, ['ptr->i64', sa], 0, 8],
                        ['sys-void', rt_sigaction, 7, ['ptr->i64', sa], 0, 8],
                        [
                            'let',
                            [
                                [ppid, i64, [load, i64, ['i64->ptr', mb], 0]],
                                [kind, i64, [load, i64, ['i64->ptr', mb], 8]],
                                [p, i64, [load, i64, ['i64->ptr', mb], 16]],
                                ['end', i64, [load, i64, ['i64->ptr', mb], 24]],
                                [n, i64, 0]
                            ],
                            [
                                'if',
                                ['==', kind, 1],
                                [
                                    while,
                                    ['u<', p, 'end'],
                                    ['if', ['==', ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_base"]], 0], 0], [break]],
                                    ['if', ['and', ['==', ['and', p, 1048575], 0], ['!=', [sys, getppid], ppid]], [break]],
                                    ['let-mv', [[old, i64], [ok, b1]], [cas, i64, ['i64->ptr', p], 0, 0, 0], ['set!', n, ['+', n, 1]]],
                                    ['set!', p, ['+', p, 4096]]
                                ]
                            ],
                            [
                                'if',
                                ['==', kind, 2],
                                [
                                    progn,
                                    [store, i64, ts, 0, 0],
                                    [store, i64, ts, 8, 100000],
                                    [
                                        while,
                                        ['and', ['<', n, 20000], ['==', [sys, getppid], ppid]],
                                        ['sys-void', nanosleep, ['ptr->i64', ts], 0],
                                        ['set!', n, ['+', n, 1]]
                                    ],
                                    [store, i64, ts, 8, 2000000],
                                    ['sys-void', nanosleep, ['ptr->i64', ts], 0]
                                ]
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
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[span, i64, ['-', ['sym-addr', "rt_static_roots_start"], ['sym-addr', "xa_init_program"]]]],
                [ret, ['if', ['and', ['u>=', span, 2097152], ['u<', span, 268435456]], span, 0]]
            ]
        ],
        [
            routine,
            "rt_w1s_prefault_init",
            [[base, i64], [sz, i64]],
            '->',
            nil,
            [attrs, noguard],
            [
                'let',
                [
                    [span, i64, [call, "rt_w1s_init_code_span"]],
                    [re, i64, ['load-acq', i64, ['i64->ptr', ['sym-addr', "rt_nur_rsv_end"]], 0]]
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
                [
                    'let*',
                    [
                        [start, i64, ['+', base, 524288]],
                        [end0, i64, ['+', base, ['+', ['+', span, [shr, span, 1]], sz]]],
                        [end1, i64, ['if', ['u<', end0, re], end0, re]],
                        ['end', i64, ['if', ['u<', ['+', start, 67108864], end1], ['+', start, 67108864], end1]]
                    ],
                    ['if', ['u>=', start, 'end'], [ret]],
                    ['let', [['_pid', i64, [call, "rt_w1s_helper_spawn", 1, start, 'end']]], [ret]]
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
            [
                'let*',
                [
                    [start, i64, ['+', ['tc-load', 'nursery-start'], 262144]],
                    [ne, i64, ['tc-load', 'nursery-end']],
                    ['end', i64, ['if', ['u<', ['+', start, 67108864], ne], ['+', start, 67108864], ne]],
                    ['_pid', i64, [call, "rt_w1s_helper_spawn", 1, start, 'end']]
                ],
                [ret]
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
                'let*',
                [
                    [ns, i64, ['tc-load', 'nursery-start']],
                    [cur, i64, ['hp-get']],
                    [
                        used,
                        i64,
                        [
                            '+',
                            ['tc-load', 'gc-bytes-alloc'],
                            ['if', ['and', ['!=', ns, 0], ['u>', cur, ns]], ['-', cur, ns], 0]
                        ]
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
            ['if', ['!=', [call, "rt_w1s_env_flag1", [data, "rt_d_w1s_env_syncexit"], 16], 0], [ret]],
            ['let', [['_pid', i64, [call, "rt_w1s_helper_spawn", 2, 0, 0]]], [ret]]
        ],
        [
            routine,
            "rt_cli_emit_result",
            [[res, val], [raw_flag, i64], [out_cstr, i64], [outelf_cstr, i64], [outelfhex_cstr, i64]],
            '->',
            nil,
            [
                'if',
                ['!=', outelf_cstr, 0],
                [
                    'let*',
                    [[path, val, [call, "rt_w1s_str_from_cstr", outelf_cstr]], [tg, i64, ['and', ['val->i64', res], 7]]],
                    [
                        'if',
                        ['==', tg, 1],
                        [
                            'let',
                            [['_w', val, [call, "rt_b_write_elf_raw", path, res]]],
                            ['call-void', "rt_w1s_exit_detach"],
                            [ret]
                        ],
                        [
                            'if',
                            ['==', tg, 2],
                            [
                                'let',
                                [['_w', val, [call, "rt_b_bytes_write_file", res, path, ['fix-word', [shl, 493, 3]]]]],
                                ['call-void', "rt_w1s_exit_detach"],
                                [ret]
                            ],
                            [progn, ['call-void', "rt_err_type"], [ret]]
                        ]
                    ]
                ]
            ],
            [
                'if',
                ['!=', outelfhex_cstr, 0],
                [
                    'let',
                    [[path, val, [call, "rt_w1s_str_from_cstr", outelfhex_cstr]]],
                    ['call-void', "rt_cli_write_elf_hex", path, res],
                    ['call-void', "rt_w1s_exit_detach"],
                    [ret]
                ]
            ],
            [
                'if',
                ['!=', out_cstr, 0],
                [
                    'let*',
                    [
                        [path, val, [call, "rt_w1s_str_from_cstr", out_cstr]],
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
                        ],
                        ['_w', val, [call, "rt_b_bytes_write_file", s, path, ['fix-word', [shl, 420, 3]]]]
                    ],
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

%% Returns Wave 1 System streaming subprocess pipe builtins (proc-spawn/write/read-line/wait)
%% backed by a 64-slot generation-pinned process table and the shared dynamic line reader.
xa_air_rt_w1s_proc_routines() ->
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
        ],
        [
            routine,
            "rt_b_proc_spawn",
            [[argv, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 16],
            [
                'if',
                ['!=', ['and', ['val->i64', argv], 7], 1],
                [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]
            ],
            [
                'let',
                [[av_buf, i64, ['ptr->i64', [alloca, 2064]]], [cur, val, argv], [argc, i64, 0]],
                [
                    while,
                    ['==', ['and', ['val->i64', cur], 7], 1],
                    ['if', ['>=', argc, 256], [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]],
                    [
                        'let',
                        [[elem, val, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 8]]],
                        ['call-void', "rt_w1s_str_check_no_nul", elem],
                        [storex, i64, ['i64->ptr', av_buf], argc, 8, 0, ['+', ['-', ['val->i64', elem], 2], 16]],
                        ['set!', argc, ['+', argc, 1]],
                        ['set!', cur, [load, val, ['i64->ptr', ['-', ['val->i64', cur], 1]], 16]]
                    ]
                ],
                ['if', ['!=', ['val->i64', cur], 7], [progn, ['call-void', "rt_err_pair"], [ret, [nil]]]],
                [storex, i64, ['i64->ptr', av_buf], argc, 8, 0, 0],
                [
                    'let',
                    [[slot_idx, i64, -1], [handle_i, i64, 0], [tab, i64, ['sym-addr', "rt_proc_tab"]]],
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
                        'if',
                        ['<', slot_idx, 0],
                        [
                            progn,
                            ['call-void', "rt_w1s_proc_unlock"],
                            ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_full"]],
                            [ret, [nil]]
                        ]
                    ],
                    [
                        'let*',
                        [[gp, ptr, ['i64->ptr', ['sym-addr', "rt_proc_generation"]]], [gen, i64, [load, i64, gp, 0]]],
                        [
                            'if',
                            ['u>=', gen, 281474976710655],
                            [
                                progn,
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_full"]],
                                [ret, [nil]]
                            ]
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
                        'let*',
                        [
                            [p_in, i64, ['ptr->i64', [alloca, 8]]],
                            [p_out, i64, ['ptr->i64', [alloca, 8]]],
                            [r1, i64, [sys, pipe2, p_in, 524288]]
                        ],
                        [
                            'if',
                            ['<', r1, 0],
                            [
                                progn,
                                ['call-void', "rt_w1s_proc_lock"],
                                [store, i64, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]], 0, 0],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_w1s_io_err"],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [[r2, i64, [sys, pipe2, p_out, 524288]]],
                            [
                                'if',
                                ['<', r2, 0],
                                [
                                    progn,
                                    ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p_in], 0]]],
                                    ['sys-void', close, [sext, i64, [load, i32, ['i64->ptr', p_in], 4]]],
                                    ['call-void', "rt_w1s_proc_lock"],
                                    [store, i64, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]], 0, 0],
                                    ['call-void', "rt_w1s_proc_unlock"],
                                    ['call-void', "rt_w1s_io_err"],
                                    [ret, [nil]]
                                ]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [in_rd, i64, [sext, i64, [load, i32, ['i64->ptr', p_in], 0]]],
                                [in_wr, i64, [sext, i64, [load, i32, ['i64->ptr', p_in], 4]]],
                                [out_rd, i64, [sext, i64, [load, i32, ['i64->ptr', p_out], 0]]],
                                [out_wr, i64, [sext, i64, [load, i32, ['i64->ptr', p_out], 4]]],
                                [pid, i64, [sys, clone, 17, 0, 0, 0, 0]]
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
                                'if',
                                ['<', pid, 0],
                                [
                                    progn,
                                    ['sys-void', close, in_rd],
                                    ['sys-void', close, in_wr],
                                    ['sys-void', close, out_rd],
                                    ['sys-void', close, out_wr],
                                    ['call-void', "rt_w1s_proc_lock"],
                                    [store, i64, ['i64->ptr', ['+', tab, [shl, slot_idx, 5]]], 0, 0],
                                    ['call-void', "rt_w1s_proc_unlock"],
                                    ['call-void', "rt_w1s_io_err"],
                                    [ret, [nil]]
                                ]
                            ],
                            [
                                'if',
                                ['==', pid, 0],
                                [
                                    'let',
                                    [
                                        [cmd0, i64, [load, i64, ['i64->ptr', av_buf], 0]],
                                        [envp, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_cli_envp"]], 0]],
                                        [pbuf, i64, ['ptr->i64', [alloca, 512]]]
                                    ],
                                    ['call-void', "rt_w1s_sig_dfl_child"],
                                    ['if', ['==', in_rd, 0], ['sys-void', fcntl, 0, 2, 0], ['sys-void', dup3, in_rd, 0, 0]],
                                    ['if', ['==', out_wr, 1], ['sys-void', fcntl, 1, 2, 0], ['sys-void', dup3, out_wr, 1, 0]],
                                    ['call-void', "rt_w1s_close_gt2", in_rd],
                                    ['call-void', "rt_w1s_close_gt2", in_wr],
                                    ['call-void', "rt_w1s_close_gt2", out_rd],
                                    ['call-void', "rt_w1s_close_gt2", out_wr],
                                    [
                                        'let',
                                        [[has_slash, i64, 0], [clen, i64, 0]],
                                        [
                                            while,
                                            ['and', ['<', clen, 480], ['!=', [zext, i64, [load, i8, ['i64->ptr', cmd0], clen]], 0]],
                                            ['if', ['==', [zext, i64, [load, i8, ['i64->ptr', cmd0], clen]], 47], ['set!', has_slash, 1]],
                                            ['set!', clen, ['+', clen, 1]]
                                        ],
                                        [
                                            'if',
                                            ['!=', has_slash, 0],
                                            ['sys-void', execve, cmd0, av_buf, envp],
                                            [
                                                'if',
                                                ['>', clen, 0],
                                                [
                                                    progn,
                                                    ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_usrbin"], cmd0, pbuf, av_buf, envp],
                                                    ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_bin"], cmd0, pbuf, av_buf, envp],
                                                    ['call-void', "rt_w1s_exec_try_pfx", [data, "rt_d_w1s_usrlocbin"], cmd0, pbuf, av_buf, envp]
                                                ]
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
                                [store, i64, sp, 8, pid],
                                [store, i64, sp, 16, in_wr],
                                [store, i64, sp, 24, out_rd],
                                [store, i64, sp, 0, handle_i]
                            ],
                            ['call-void', "rt_w1s_proc_unlock"],
                            [ret, ['fix-word', [shl, handle_i, 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_b_proc_write",
            [[h, val], [data, val]],
            '->',
            [val],
            ['call-void', "rt_w1s_chk_cap", 16],
            [
                'let',
                [[hw, i64, ['val->i64', h]], [dw, i64, ['val->i64', data]]],
                [
                    'if',
                    ['!=', ['and', hw, 7], 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]]],
                    [
                        'if',
                        ['<', hi, 64],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_proc_tab"], [shl, ['and', hi, 63], 5]]]]],
                        [
                            'if',
                            ['==', dw, 7],
                            [
                                progn,
                                ['call-void', "rt_w1s_proc_lock"],
                                [
                                    'if',
                                    ['!=', [load, i64, sp, 0], hi],
                                    [
                                        progn,
                                        ['call-void', "rt_w1s_proc_unlock"],
                                        ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                                        [ret, [nil]]
                                    ]
                                ],
                                [
                                    'let',
                                    [[old_fd, i64, [load, i64, sp, 16]]],
                                    [store, i64, sp, 16, -1],
                                    ['call-void', "rt_w1s_proc_unlock"],
                                    ['if', ['>=', old_fd, 0], ['sys-void', close, old_fd]],
                                    [ret, [true]]
                                ]
                            ]
                        ],
                        ['if', ['!=', ['and', dw, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                        ['call-void', "rt_w1s_proc_lock"],
                        [
                            'if',
                            ['!=', [load, i64, sp, 0], hi],
                            [
                                progn,
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [[fd, i64, [load, i64, sp, 16]]],
                            [
                                'if',
                                ['<', fd, 0],
                                [progn, ['call-void', "rt_w1s_proc_unlock"], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                            ],
                            [
                                'let',
                                [[dupfd, i64, [sys, fcntl, fd, 1030, 0]]],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['if', ['<', dupfd, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                [
                                    'let*',
                                    [
                                        [so, i64, ['-', dw, 2]],
                                        [slen, i64, [load, i64, ['i64->ptr', so], 8]],
                                        [rc, i64, [call, "rt_w1s_write_all_chk", dupfd, ['+', so, 16], slen]]
                                    ],
                                    ['sys-void', close, dupfd],
                                    ['if', ['<', rc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                    [ret, [true]]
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
                    'if',
                    ['!=', ['and', hw, 7], 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]]],
                    [
                        'if',
                        ['<', hi, 64],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_proc_tab"], [shl, ['and', hi, 63], 5]]]]],
                        ['call-void', "rt_w1s_proc_lock"],
                        [
                            'if',
                            ['!=', [load, i64, sp, 0], hi],
                            [
                                progn,
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let',
                            [[fd, i64, [load, i64, sp, 24]]],
                            [
                                'if',
                                ['<', fd, 0],
                                [progn, ['call-void', "rt_w1s_proc_unlock"], ['call-void', "rt_w1s_io_err"], [ret, [nil]]]
                            ],
                            [
                                'if',
                                ['!=', [shr, fd, 32], 0],
                                [
                                    progn,
                                    ['call-void', "rt_w1s_proc_unlock"],
                                    ['call-void', "rt_fatal_str", [data, "rt_d_w1s_rl_toolarge"]],
                                    [ret, [nil]]
                                ]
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
        ],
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
                    'if',
                    ['!=', ['and', hw, 7], 0],
                    [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]]
                ],
                [
                    'let',
                    [[hi, i64, [sar, hw, 3]]],
                    [
                        'if',
                        ['<', hi, 64],
                        [progn, ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[sp, ptr, ['i64->ptr', ['+', ['sym-addr', "rt_proc_tab"], [shl, ['and', hi, 63], 5]]]]],
                        ['call-void', "rt_w1s_proc_lock"],
                        [
                            'if',
                            ['!=', [load, i64, sp, 0], hi],
                            [
                                progn,
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['call-void', "rt_fatal_str", [data, "rt_d_w1s_proc_handle"]],
                                [ret, [nil]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [pid, i64, [load, i64, sp, 8]],
                                [in_w, i64, [load, i64, sp, 16]],
                                [out_raw, i64, [load, i64, sp, 24]],
                                [out_r, i64, ['if', ['<', out_raw, 0], -1, ['and', out_raw, 2147483647]]]
                            ],
                            [store, i64, sp, 0, -1],
                            [store, i64, sp, 8, 0],
                            [store, i64, sp, 16, -1],
                            [store, i64, sp, 24, -1],
                            ['call-void', "rt_w1s_proc_unlock"],
                            ['if', ['>=', in_w, 0], ['sys-void', close, in_w]],
                            [
                                'let',
                                [[wst, i64, ['ptr->i64', [alloca, 8]]], [wrc, i64, 0], [reaped, i64, 0]],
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
                                            ['if', ['!=', wrc, 0], [progn, ['set!', reaped, 1], [break]]],
                                            [store, i32, pfd, 0, [trunc, i32, out_r]],
                                            [store, i16, pfd, 4, [trunc, i16, 1]],
                                            [store, i16, pfd, 6, [trunc, i16, 0]],
                                            [store, i64, ts, 0, 0],
                                            [store, i64, ts, 8, ['*', poll_ms, 1000000]],
                                            [
                                                'let',
                                                [[prc, i64, [sys, ppoll, ['ptr->i64', pfd], 1, ['ptr->i64', ts], 0, 8]]],
                                                ['if', ['==', prc, -4], [continue]],
                                                ['if', ['<', prc, 0], [break]],
                                                [
                                                    'if',
                                                    ['==', prc, 0],
                                                    [
                                                        progn,
                                                        [
                                                            'if',
                                                            ['<', poll_ms, 50],
                                                            [
                                                                progn,
                                                                ['set!', poll_ms, ['+', poll_ms, poll_ms]],
                                                                ['if', ['>', poll_ms, 50], ['set!', poll_ms, 50]]
                                                            ]
                                                        ],
                                                        [continue]
                                                    ]
                                                ],
                                                [
                                                    'let',
                                                    [[rev, i64, ['and', [sext, i64, [load, i16, pfd, 6]], 65535]]],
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
                                    'if',
                                    ['==', reaped, 0],
                                    [while, ['==', 1, 1], ['set!', wrc, [sys, wait4, pid, wst, 0, 0]], ['if', ['!=', wrc, -4], [break]]]
                                ],
                                ['call-void', "rt_w1s_proc_lock"],
                                [store, i64, sp, 0, 0],
                                ['call-void', "rt_w1s_proc_unlock"],
                                ['if', ['<', wrc, 0], [progn, ['call-void', "rt_w1s_io_err"], [ret, [nil]]]],
                                [
                                    'let*',
                                    [
                                        [status, i64, ['and', [sext, i64, [load, i32, ['i64->ptr', wst], 0]], 65535]],
                                        [sig, i64, ['and', status, 127]],
                                        [code, i64, ['if', ['==', sig, 0], ['and', [shr, status, 8], 255], ['+', 128, sig]]]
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
        xa_air_rt_w1s_cli_routines()
    ).

%% Alien semantics helpers

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

