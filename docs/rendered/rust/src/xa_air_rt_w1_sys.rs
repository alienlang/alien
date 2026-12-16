// [Alien pure view (rust) | 32 fns, 0 structs | 0 effectful]

/// Classifies an ASCII byte as S-expression whitespace (2), delimiter (1), or atom byte (0).
pub fn xa_air_rt_w1s_delim_code(b: Val) -> Val {
    if ((b == 32) || (b == 9) || (b == 10) || (b == 13)) {
        2
    } else if ((b == 40) || (b == 41) || (b == 59) || (b == 34) || (b == 39) || (b == 44) || (b == 96)) {
        1
    } else {
        0
    }
}

/// Builds the 256-byte parse-lisp delimiter classification LUT (rt_d_w1s_pl_delim) from 255 down to 0.
pub fn xa_air_rt_w1s_delim_bytes_rev(b: Val, acc: Val) -> Val {
    if (b < 0) {
        acc
    } else {
        xa_air_rt_w1s_delim_bytes_rev((b - 1), cons(xa_air_rt_w1s_delim_code(b), acc))
    }
}

/// Public export returning Wave 1 System static (data ...) forms: reader delimiter table,
/// parser/formatter keyword strings, and arena/apply/OS/exec error messages.
pub fn xa_air_rt_w1s_data() -> Val {
    cons(
        vec![sym("data"), "rt_d_w1s_pl_delim", "raw", xa_air_rt_w1s_delim_bytes_rev(255, None)],
        xa_air_rt_unpack_sdata(
            "w1s_arena_depth@with-arena nesting depth exceeded~w1s_ap_pre@Arity mismatch: apply of ~w1s_ap_post@ with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n~w1s_io@File I/O error\n~w1s_sb_mmap@mmap-file not allowed in sandbox~w1s_mmf_notreg@mmap-file: not a regular file\n~w1s_rf_toolarge@read-file: input exceeds 67108864-byte limit~w1s_sb_mem@Sandbox memory limit exceeded~w1s_sexec_pre@sys-exec: cannot execute '~w1s_pspawn_pre@proc-spawn: cannot execute '~w1s_rl_toolarge@read-line exceeded 16 MiB limit\n~w1s_proc_handle@proc: invalid or closed handle\n~w1s_proc_full@proc-spawn: process table full\n~w1s_argv_big@sys-exec/proc-spawn: argv exceeds 1048576 entries\n~w1s_argv_bytes@sys-exec/proc-spawn: argv exceeds 16777216 bytes\n~w1s_sexec_post@' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)~w1s_sexec_post2@'~w1s_usrbin@/usr/bin/~w1s_bin@/bin/~w1s_usrlocbin@/usr/local/bin/~w1s_quote@quote~w1s_qq@quasiquote~w1s_unq@unquote~w1s_unqs@unquote-splicing~w1s_dot@.~w1s_veclit@__xa_vec_lit~w1s_pl_ubar@Unterminated |symbol|~w1s_pl_ustr@Unterminated string literal~w1s_pl_unexp@Unexpected ')'~w1s_pl_dang@Dangling quote before ')'~w1s_pl_uncl@Unclosed '(' or '#(' or dangling quote~w1s_pl_vdot@Dotted pair syntax not allowed inside vector literal~w1s_cli_args@invalid --args: expected exactly one proper list~w1s_fp_sp8@        ~w1s_fp_nl@\n~w1s_fp_nl2@\n\n~w1s_fp_defun_p@defun ~w1s_fp_let_p@let (~w1s_fp_if_p@if ~w1s_fp_while_p@while ~w1s_fp_empty_p@()~w1s_defun_k@defun~w1s_let_k@let~w1s_if_k@if~w1s_list_k@list~w1s_catch_k@catch-return~w1s_while_k@while~w1s_progn_k@progn~w1s_and_k@and~w1s_or_k@or~w1s_turn_h1@===TURN ~w1s_turn_h2@===\n~w1s_turn_e1@\n===END_TURN ~w1s_ok_pfx@OK ~w1s_bad_call@Unknown exported function~w1s_dmn_pfx@xa-daemon-prefix~w1s_dmn_comp@xa-daemon-compile~w1s_vcf_err@error: ~w1s_vcf_unk@unknown option '~w1s_vcf_unk2@'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n~w1s_vcf_miss@missing value for '~w1s_vcf_miss2@'\n~w1s_vcf_inv@invalid value '~w1s_vcf_inv2@' for '~w1s_vcf_invgc@': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n~w1s_vcf_invb@': expected a decimal integer from 0 to 4294967295\n~w1s_vcf_invs@': expected a decimal integer from 0 to 1099511627776 (sizes below 65536 use the 65536-byte minimum)\n~w1s_vcf_invint@': expected an optional sign followed by decimal digits (e.g. -42)\n~w1s_fl_dd@--~w1s_fl_gcsz@--gc-size~w1s_fl_gcth@--gc-thresh~w1s_fl_s@-s~w1s_fl_bench@--bench~w1s_fl_intarg@--int-arg~w1s_fl_outelf@--out-elf~w1s_fl_outhex@--out-elf-hex~w1s_fl_call@--call~w1s_val_flags@--call --arg --args --file-arg --file-arg2 --aln-file-arg --aln-manifest --out --out-elf --out-elf-hex --jit-aln --repl-init --repl-step --repl-reply --turn-sep --script-file~w1s_bool_flags@--raw --format-program --gc-stats --profile --profile-json --sandbox-worker --compile-daemon --no-typecheck --strict-types~w1s_env_syncexit@ALIEN_SYNC_EXIT=~w1s_env_noprefault@ALIEN_NO_PREFAULT=",
            None
        )
    )
}

/// Part 1 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 6 routines.
// local
fn xa_air_rt_w1s_hof_routines_part_01() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_alloc_clo",
            vec![vec![sym("$x7"), sym("fn_ptr"), sym("arity"), sym("nenv")], vec![sym("self_val"), sym("val")]],
            sym("val"),
            vec![
                sym("$x16"),
                vec![sym("u>"), sym("nenv"), 67108859],
                "rt_w1s_alloc_clo_slow",
                sym("fn_ptr"),
                sym("arity"),
                sym("nenv"),
                sym("self_val")
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("totb"),
                    vec![sym("+"), 40, vec![sym("shl"), sym("nenv"), 3]],
                    sym("p"),
                    vec![sym("hp-get")],
                    sym("nxt"),
                    vec![sym("+"), sym("p"), sym("totb")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("u<"), sym("nxt"), sym("p")],
                        vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                    ],
                    "rt_w1s_alloc_clo_slow",
                    sym("fn_ptr"),
                    sym("arity"),
                    sym("nenv"),
                    sym("self_val")
                ],
                vec![sym("hp-set"), sym("nxt")],
                vec![
                    sym("let"),
                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]],
                    vec![
                        sym("$x3"),
                        sym("pp"),
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 32],
                        8,
                        sym("fn_ptr"),
                        16,
                        sym("arity"),
                        24,
                        sym("nenv")
                    ],
                    vec![sym("store"), sym("val"), sym("pp"), 32, sym("self_val")],
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("nenv")],
                            vec![sym("storex"), sym("val"), sym("pp"), sym("i"), 8, 40, vec![None]],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 4]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_alloc_clo_slow",
            vec![vec![sym("$x7"), sym("fn_ptr"), sym("arity"), sym("nenv")], vec![sym("self_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("nenv"), 0], vec![sym(">"), sym("nenv"), 67108864]],
                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("totb"),
                        vec![sym("+"), 40, vec![sym("*"), sym("nenv"), 8]],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![
                    sym("$x3"),
                    sym("pp"),
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 32],
                    8,
                    sym("fn_ptr"),
                    16,
                    sym("arity"),
                    24,
                    sym("nenv")
                ],
                vec![sym("store"), sym("val"), sym("pp"), 32, sym("self_val")],
                vec![
                    sym("let"),
                    vec![vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("nenv")],
                        vec![sym("storex"), sym("val"), sym("pp"), sym("i"), 8, 40, vec![None]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 4]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_err_arity_val",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_err_arity"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_b_funcall",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("val"),
            vec![sym("$x16"), vec![sym("<"), sym("argc"), 1], "rt_w1s_err_arity_val"],
            vec![
                sym("let"),
                vec![vec![sym("clo"), sym("val"), vec![sym("load"), sym("val"), sym("argv"), 0]]],
                vec![
                    sym("tailcall"),
                    "rt_call_clo",
                    sym("clo"),
                    vec![sym("-"), sym("argc"), 1],
                    vec![sym("+"), vec![sym("ptr->i64"), sym("argv")], 8]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_apply",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("val"),
            vec![sym("$x16"), vec![sym("<"), sym("argc"), 2], "rt_w1s_err_arity_val"],
            vec![
                sym("let*"),
                vec![
                    vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]],
                    vec![sym("clo"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("av")], 0]],
                    vec![
                        sym("tail"),
                        sym("val"),
                        vec![
                            sym("loadx"),
                            sym("val"),
                            vec![sym("i64->ptr"), sym("av")],
                            vec![sym("-"), sym("argc"), 1],
                            8,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1s_apply",
                    sym("clo"),
                    sym("tail"),
                    vec![sym("-"), sym("argc"), 2],
                    vec![sym("+"), sym("av"), 8],
                    1
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_large_apply_kind",
            vec![vec![sym("clo"), sym("val")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("cw"), sym("i64"), vec![sym("val->i64"), sym("clo")]]],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("cw"), 7], 4],
                    vec![sym("call-void"), "rt_err_notfn"],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("entry"), vec![sym("$x6"), vec![sym("-"), sym("cw"), 4], 8]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("entry"), vec![sym("sym-addr"), "rt_b_add"]],
                        vec![sym("ret"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("entry"), vec![sym("sym-addr"), "rt_b_mul"]],
                        vec![sym("ret"), 2]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("entry"), vec![sym("sym-addr"), "rt_b_list"]],
                        vec![sym("ret"), 3]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("entry"), vec![sym("sym-addr"), "rt_b_vec"]],
                        vec![sym("ret"), 4]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("entry"), vec![sym("sym-addr"), "rt_b_append"]],
                        vec![sym("ret"), 5]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("entry"), vec![sym("sym-addr"), "rt_b_string_append"]],
                        vec![sym("ret"), 6]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nm"), sym("val"), vec![sym("call"), "rt_clo_name", sym("clo")]],
                            vec![
                                sym("m1"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", vec![sym("data"), "rt_d_w1s_ap_pre"], sym("nm")]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_fatal_str",
                            vec![sym("call"), "rt_str_append2", sym("m1"), vec![sym("data"), "rt_d_w1s_ap_post"]]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_apply",
            vec![
                vec![sym("clo"), sym("val")],
                vec![sym("tail"), sym("val")],
                vec![sym("$x7"), sym("npfx"), sym("prefix"), sym("tick_p")]
            ],
            sym("val"),
            vec![
                sym("let"),
                vec![vec![sym("cw"), sym("i64"), vec![sym("val->i64"), sym("clo")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("=="), vec![sym("and"), sym("cw"), 7], 4],
                        vec![sym("u<="), sym("npfx"), 16]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("arity"), vec![sym("$x6"), vec![sym("-"), sym("cw"), 4], 16]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("arity"), 0],
                                vec![sym("<="), sym("arity"), 16],
                                vec![sym("<="), sym("npfx"), sym("arity")]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("buf_i"), sym("i64"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69800]],
                                    vec![sym("buf"), sym("ptr"), vec![sym("i64->ptr"), sym("buf_i")]],
                                    vec![sym("$x2"), sym("i"), 0, sym("cur"), vec![sym("val->i64"), sym("tail")]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("npfx")],
                                    vec![
                                        sym("storex"),
                                        sym("val"),
                                        sym("buf"),
                                        sym("i"),
                                        8,
                                        0,
                                        vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("prefix")], sym("i"), 8, 0]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                                        vec![sym("<"), sym("i"), sym("arity")]
                                    ],
                                    vec![sym("storex"), sym("i64"), sym("buf"), sym("i"), 8, 0, vec![sym("$x6"), sym("cur"), 7]],
                                    vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 15]],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![
                                    sym("$x16"),
                                    vec![sym("and"), vec![sym("=="), sym("cur"), 7], vec![sym("=="), sym("i"), sym("arity")]],
                                    "rt_call_clo",
                                    sym("clo"),
                                    sym("arity"),
                                    sym("buf_i")
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("tailcall"),
                "rt_w1s_apply_slow",
                sym("clo"),
                sym("tail"),
                sym("npfx"),
                sym("prefix"),
                sym("tick_p")
            ]
        ]
    ]
}

/// Part 2 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 5 routines.
// local
fn xa_air_rt_w1s_hof_routines_part_02() -> Val {
    vec![vec![sym("routine"), "rt_w1s_apply_slow", vec![
        vec![sym("clo"), sym("val")],
        vec![sym("tail"), sym("val")],
        vec![sym("$x7"), sym("npfx"), sym("prefix"), sym("tick_p")]
    ], sym("->"), vec![sym("val")], vec![
        sym("let"),
        vec![
            vec![sym("cnt"), sym("i64"), sym("npfx")],
            vec![sym("cur"), sym("val"), sym("tail")],
            vec![sym("kind"), sym("i64"), 0],
            vec![
                sym("do_tick"),
                sym("b1"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("tick_p"), 0],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ]
            ]
        ],
        vec![
            sym("$x15"),
            vec![sym("u>"), sym("cnt"), 1030],
            sym("kind"),
            vec![sym("call"), "rt_w1s_large_apply_kind", sym("clo")]
        ],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("not"), sym("do_tick")], vec![sym("u<="), sym("cnt"), 1030]],
            vec![
                sym("$x9"),
                vec![sym("c"), vec![sym("val->i64"), sym("cur")]],
                vec![
                    sym("while"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), sym("c"), 7], 1],
                        vec![sym("<"), sym("cnt"), 1030]
                    ],
                    vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                    vec![sym("set!"), sym("c"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 15]]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("i64->val"), sym("c")]]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
            vec![sym("if"), sym("do_tick"), vec![sym("call-void"), "rt_w1s_sb_tick"]],
            vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
            vec![
                sym("$x15"),
                vec![sym("=="), sym("cnt"), 1031],
                sym("kind"),
                vec![sym("call"), "rt_w1s_large_apply_kind", sym("clo")]
            ],
            vec![
                sym("set!"),
                sym("cur"),
                vec![
                    sym("load"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                    16
                ]
            ]
        ],
        vec![
            sym("$x11"),
            vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
            vec![
                sym("call-void"),
                "rt_err_expects",
                vec![sym("data"), "rt_d_ef_aplist"],
                vec![sym("val->i64"), sym("cur")]
            ],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("if"),
            vec![sym("u>"), sym("cnt"), 33554432],
            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let"),
            vec![vec![sym("cw"), sym("i64"), vec![sym("val->i64"), sym("clo")]]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), vec![sym("and"), sym("cw"), 7], 4],
                    vec![sym("<="), sym("cnt"), 16]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("arity"), vec![sym("$x6"), vec![sym("-"), sym("cw"), 4], 16]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym(">="), sym("arity"), 0], vec![sym("=="), sym("arity"), sym("cnt")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("buf_i"), sym("i64"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69800]],
                                vec![sym("buf"), sym("ptr"), vec![sym("i64->ptr"), sym("buf_i")]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("npfx")],
                                vec![
                                    sym("storex"),
                                    sym("val"),
                                    sym("buf"),
                                    sym("i"),
                                    8,
                                    0,
                                    vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("prefix")], sym("i"), 8, 0]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![sym("set!"), sym("cur"), sym("tail")],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("cnt")],
                                vec![
                                    sym("storex"),
                                    sym("val"),
                                    sym("buf"),
                                    sym("i"),
                                    8,
                                    0,
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        8
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("cur"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        16
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![sym("tailcall"), "rt_call_clo", sym("clo"), sym("cnt"), sym("buf_i")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("totb"),
                    vec![sym("+"), 16, vec![sym("*"), sym("cnt"), 8]],
                    sym("p"),
                    vec![sym("call"), "rt_alloc", sym("totb")]
                ],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                vec![sym("vec"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]],
                vec![
                    sym("$x2"),
                    sym("ns"),
                    vec![sym("tc-load"), sym("nursery-start")],
                    sym("ne"),
                    vec![sym("tc-load"), sym("nursery-end")],
                    sym("i"),
                    0
                ]
            ],
            vec![
                sym("$x3"),
                sym("pp"),
                0,
                vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 104],
                8,
                sym("cnt")
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                    vec![sym("u<"), vec![sym("-"), sym("p"), sym("ns")], vec![sym("-"), sym("ne"), sym("ns")]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("dst"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]],
                        vec![sym("c"), sym("i64"), vec![sym("val->i64"), sym("tail")]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("npfx")],
                        vec![
                            sym("storex"),
                            sym("val"),
                            sym("dst"),
                            sym("i"),
                            8,
                            0,
                            vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("prefix")], sym("i"), 8, 0]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("cnt")],
                        vec![sym("storex"), sym("i64"), sym("dst"), sym("i"), 8, 0, vec![sym("$x6"), sym("c"), 7]],
                        vec![sym("set!"), sym("c"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 15]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("npfx")],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), vec![sym("+"), sym("p"), 16], vec![sym("*"), sym("i"), 8]],
                            vec![
                                sym("val->i64"),
                                vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("prefix")], sym("i"), 8, 0]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("set!"), sym("cur"), sym("tail")],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("cnt")],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), vec![sym("+"), sym("p"), 16], vec![sym("*"), sym("i"), 8]],
                            vec![
                                sym("val->i64"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                16
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ],
            vec![sym("$x16"), vec![sym("=="), sym("kind"), 1], "rt_variadic_add", sym("vec"), sym("cnt"), 0],
            vec![sym("$x16"), vec![sym("=="), sym("kind"), 2], "rt_variadic_mul", sym("vec"), sym("cnt"), 0],
            vec![sym("$x16"), vec![sym("=="), sym("kind"), 3], "rt_variadic_list", sym("vec"), sym("cnt"), 0],
            vec![sym("$x14"), vec![sym("=="), sym("kind"), 4], sym("vec")],
            vec![sym("$x16"), vec![sym("=="), sym("kind"), 5], "rt_variadic_append", sym("vec"), sym("cnt"), 0],
            vec![
                sym("$x16"),
                vec![sym("=="), sym("kind"), 6],
                "rt_variadic_string_append",
                sym("vec"),
                sym("cnt"),
                0
            ],
            vec![sym("tailcall"), "rt_call_clo_vec", sym("clo"), sym("vec")]
        ]
    ]], vec![
        sym("routine"),
        "rt_apply_tp",
        vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
        sym("val"),
        vec![sym("tailcall"), "rt_b_apply", sym("argc"), sym("argv")]
    ], vec![
        sym("routine"),
        "rt_b_caar",
        vec![vec![sym("p"), sym("val")]],
        sym("val"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
            vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
            vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 1], "rt_b_car", sym("p")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("inner"),
                        sym("val"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 1]], 8]
                    ],
                    vec![sym("w2"), sym("i64"), vec![sym("val->i64"), sym("inner")]]
                ],
                vec![sym("if"), vec![sym("=="), sym("w2"), 7], vec![sym("ret"), vec![None]]],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1], "rt_b_car", sym("inner")],
                vec![
                    sym("ret"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 8]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_cadr",
        vec![vec![sym("p"), sym("val")]],
        sym("val"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
            vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
            vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 1], "rt_b_cdr", sym("p")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("inner"),
                        sym("val"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 1]], 16]
                    ],
                    vec![sym("w2"), sym("i64"), vec![sym("val->i64"), sym("inner")]]
                ],
                vec![sym("if"), vec![sym("=="), sym("w2"), 7], vec![sym("ret"), vec![None]]],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1], "rt_b_car", sym("inner")],
                vec![
                    sym("ret"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 8]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_cdar",
        vec![vec![sym("p"), sym("val")]],
        sym("val"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
            vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
            vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 1], "rt_b_car", sym("p")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("inner"),
                        sym("val"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 1]], 8]
                    ],
                    vec![sym("w2"), sym("i64"), vec![sym("val->i64"), sym("inner")]]
                ],
                vec![sym("if"), vec![sym("=="), sym("w2"), 7], vec![sym("ret"), vec![None]]],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1], "rt_b_cdr", sym("inner")],
                vec![
                    sym("ret"),
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 16]
                ]
            ]
        ]
    ]]
}

/// Part 3 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 7 routines.
// local
fn xa_air_rt_w1s_hof_routines_part_03() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_cddr",
            vec![vec![sym("p"), sym("val")]],
            sym("val"),
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 1], "rt_b_cdr", sym("p")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("inner"),
                            sym("val"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 1]], 16]
                        ],
                        vec![sym("w2"), sym("i64"), vec![sym("val->i64"), sym("inner")]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("w2"), 7], vec![sym("ret"), vec![None]]],
                    vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1], "rt_b_cdr", sym("inner")],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 16]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_member_slow",
            vec![vec![sym("x"), sym("val")], vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("val"), sym("lst")],
                    vec![sym("is_sb"), sym("b1"), vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("if"), sym("is_sb"), vec![sym("call-void"), "rt_w1s_sb_tick"]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("call"), "rt_w1d_key_eq", sym("x"), sym("hd")],
                            vec![sym("ret"), sym("cur")]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![
                            sym("load"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                            16
                        ]
                    ]
                ],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_member",
            vec![vec![sym("x"), sym("val")], vec![sym("lst"), sym("val")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![sym("xw"), vec![sym("val->i64"), sym("x")], sym("tg"), vec![sym("and"), sym("xw"), 7]],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("tg"), 3],
                            vec![sym("and"), vec![sym("!="), sym("tg"), 0], vec![sym("!="), sym("tg"), 7]]
                        ]
                    ],
                    "rt_w1s_member_slow",
                    sym("x"),
                    sym("lst")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("lst")]]],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), vec![sym("-"), sym("cur"), 1], 7], 0],
                        vec![
                            sym("$x14"),
                            vec![
                                sym("=="),
                                vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cur")], 7]],
                                sym("xw")
                            ],
                            vec![sym("i64->val"), sym("cur")]
                        ],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cur")], 15]]
                        ]
                    ],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_assoc_slow",
            vec![vec![sym("key"), sym("val")], vec![sym("alist"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("val"), sym("alist")],
                    vec![sym("is_sb"), sym("b1"), vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("if"), sym("is_sb"), vec![sym("call-void"), "rt_w1s_sb_tick"]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("entry"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("entry")], 7], 1],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ek"),
                                        sym("val"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("entry")], 1]],
                                            8
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x12"),
                                    vec![sym("call"), "rt_w1d_key_eq", sym("key"), sym("ek")],
                                    vec![sym("ret"), sym("entry")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![
                            sym("load"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                            16
                        ]
                    ]
                ],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_assoc",
            vec![vec![sym("key"), sym("val")], vec![sym("alist"), sym("val")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![sym("kw"), vec![sym("val->i64"), sym("key")], sym("tg"), vec![sym("and"), sym("kw"), 7]],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("tg"), 3],
                            vec![sym("and"), vec![sym("!="), sym("tg"), 0], vec![sym("!="), sym("tg"), 7]]
                        ]
                    ],
                    "rt_w1s_assoc_slow",
                    sym("key"),
                    sym("alist")
                ],
                vec![
                    sym("$x9"),
                    vec![sym("cur"), vec![sym("val->i64"), sym("alist")]],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), vec![sym("-"), sym("cur"), 1], 7], 0],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ew"),
                                vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cur")], 7]]
                            ],
                            vec![
                                sym("$x13"),
                                vec![sym("and"), vec![sym("-"), sym("ew"), 1], 7],
                                vec![
                                    sym("$x14"),
                                    vec![
                                        sym("=="),
                                        vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("ew")], 7]],
                                        sym("kw")
                                    ],
                                    vec![sym("i64->val"), sym("ew")]
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("cur")], 15]]
                        ]
                    ],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_rev_copy_slow",
            vec![vec![sym("lst"), sym("val")], vec![sym("acc_in"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("val"), sym("lst")],
                    vec![sym("acc"), sym("val"), sym("acc_in")],
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sb"), 2],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_sandbox_tick"],
                        vec![
                            sym("while"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                            vec![sym("call-void"), "rt_sandbox_tick"],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("hd"),
                                        sym("val"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                            8
                                        ]
                                    ],
                                    vec![
                                        sym("tl"),
                                        sym("val"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                            16
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x10"),
                                    sym("acc"),
                                    vec![sym("call"), "rt_b_cons", sym("hd"), sym("acc")],
                                    sym("cur"),
                                    sym("tl")
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("acc")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ],
                            vec![
                                sym("tl"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    16
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("hd"), sym("acc")]],
                        vec![sym("tailcall"), "rt_w1s_rev_copy", sym("tl"), sym("acc")]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_rev_copy",
            vec![vec![sym("lst"), sym("val")], vec![sym("acc_in"), sym("val")]],
            sym("val"),
            vec![
                sym("$x16"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                "rt_w1s_rev_copy_slow",
                sym("lst"),
                sym("acc_in")
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("cur"),
                    vec![sym("val->i64"), sym("lst")],
                    sym("acc"),
                    vec![sym("val->i64"), sym("acc_in")],
                    sym("wp"),
                    vec![sym("hp-get")],
                    sym("lim"),
                    vec![sym("hl-get")]
                ],
                vec![
                    sym("$x16"),
                    vec![sym("u<"), sym("lim"), 24],
                    "rt_w1s_rev_copy_slow",
                    sym("lst"),
                    sym("acc_in")
                ],
                vec![
                    sym("$x9"),
                    vec![sym("slim"), vec![sym("-"), sym("lim"), 24]],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                        vec![
                            sym("$x11"),
                            vec![sym("u>"), sym("wp"), sym("slim")],
                            vec![sym("hp-set"), sym("wp")],
                            vec![
                                sym("tailcall"),
                                "rt_w1s_rev_copy_slow",
                                vec![sym("i64->val"), sym("cur")],
                                vec![sym("i64->val"), sym("acc")]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("$x2"),
                                    sym("hd"),
                                    vec![sym("$x6"), sym("cur"), 7],
                                    sym("tl"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 15]
                                ],
                                vec![sym("wpp"), sym("ptr"), vec![sym("i64->ptr"), sym("wp")]]
                            ],
                            vec![sym("$x3"), sym("wpp"), 0, 6152, 8, sym("hd"), 16, sym("acc")],
                            vec![sym("set!"), sym("acc"), vec![sym("or"), sym("wp"), 1]],
                            vec![sym("$x23"), sym("wp"), 24],
                            vec![sym("set!"), sym("cur"), sym("tl")]
                        ]
                    ],
                    vec![sym("hp-set"), sym("wp")],
                    vec![sym("ret"), vec![sym("i64->val"), sym("acc")]]
                ]
            ]
        ]
    ]
}

/// Part 4 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: 3 routines.
// local
fn xa_air_rt_w1s_hof_routines_part_04() -> Val {
    vec![vec![sym("routine"), "rt_fbip_reverse", vec![vec![sym("lst"), sym("val")]], sym("val"), vec![
        sym("$x9"),
        vec![sym("c0"), vec![sym("val->i64"), sym("lst")]],
        vec![sym("$x12"), vec![sym("and"), vec![sym("-"), sym("c0"), 1], 7], vec![sym("ret"), vec![None]]],
        vec![
            sym("$x16"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            "rt_b_reverse",
            sym("lst")
        ],
        vec![
            sym("$x9"),
            vec![
                sym("c1"),
                vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c0")], 15]]
            ],
            vec![sym("$x14"), vec![sym("=="), sym("c1"), 7], sym("lst")],
            vec![
                sym("$x8"),
                vec![
                    sym("ns"),
                    vec![sym("tc-load"), sym("nursery-start")],
                    sym("ne"),
                    vec![sym("tc-load"), sym("nursery-end")],
                    sym("ab"),
                    vec![sym("tc-load"), sym("arena-base")],
                    sym("lo"),
                    vec![sym("select"), vec![sym("u<="), sym("ab"), sym("ns")], sym("ns"), sym("ab")]
                ],
                vec![sym("$x16"), vec![sym("u>="), sym("lo"), sym("ne")], "rt_w1s_rev_copy", sym("lst"), vec![None]],
                vec![
                    sym("$x9"),
                    vec![sym("lo1"), vec![sym("+"), sym("lo"), 1], sym("span"), vec![sym("-"), sym("ne"), sym("lo")]],
                    vec![
                        sym("$x16"),
                        vec![sym("u>="), vec![sym("-"), sym("c0"), sym("lo1")], sym("span")],
                        "rt_w1s_rev_copy",
                        sym("lst"),
                        vec![None]
                    ],
                    vec![sym("store"), sym("ptr"), vec![sym("i64->ptr"), sym("c0")], 15, vec![sym("i64->ptr"), 7]],
                    vec![
                        sym("$x9"),
                        vec![sym("d1"), vec![sym("-"), sym("c1"), sym("lo1")]],
                        vec![sym("$x12"), vec![sym("and"), sym("d1"), 7], vec![sym("ret"), sym("lst")]],
                        vec![
                            sym("$x16"),
                            vec![sym("u>="), sym("d1"), sym("span")],
                            "rt_w1s_rev_copy",
                            vec![sym("i64->val"), sym("c1")],
                            sym("lst")
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("c2"),
                                vec![sym("val->i64"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("c1")], 15]]
                            ],
                            vec![
                                sym("store"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), sym("c1")],
                                15,
                                vec![sym("i64->ptr"), sym("c0")]
                            ],
                            vec![sym("$x14"), vec![sym("=="), sym("c2"), 7], vec![sym("i64->val"), sym("c1")]],
                            vec![
                                sym("$x9"),
                                vec![sym("d2"), vec![sym("-"), sym("c2"), sym("lo1")]],
                                vec![
                                    sym("$x12"),
                                    vec![sym("and"), sym("d2"), 7],
                                    vec![sym("ret"), vec![sym("i64->val"), sym("c1")]]
                                ],
                                vec![
                                    sym("$x16"),
                                    vec![sym("u>="), sym("d2"), sym("span")],
                                    "rt_w1s_rev_copy",
                                    vec![sym("i64->val"), sym("c2")],
                                    vec![sym("i64->val"), sym("c1")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("c3"), sym("ptr"), vec![sym("load"), sym("ptr"), vec![sym("i64->ptr"), sym("c2")], 15]]],
                                    vec![
                                        sym("store"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), sym("c2")],
                                        15,
                                        vec![sym("i64->ptr"), sym("c1")]
                                    ],
                                    vec![
                                        sym("$x14"),
                                        vec![sym("=="), vec![sym("ptr->i64"), sym("c3")], 7],
                                        vec![sym("i64->val"), sym("c2")]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("cur"), sym("ptr"), sym("c3")],
                                            vec![sym("acc"), sym("ptr"), vec![sym("i64->ptr"), sym("c2")]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("$x9"),
                                                vec![sym("da"), vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], sym("lo1")]],
                                                vec![
                                                    sym("$x12"),
                                                    vec![sym("and"), sym("da"), 7],
                                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("ptr->i64"), sym("acc")]]]
                                                ],
                                                vec![
                                                    sym("$x16"),
                                                    vec![sym("u>="), sym("da"), sym("span")],
                                                    "rt_w1s_rev_copy",
                                                    vec![sym("i64->val"), vec![sym("ptr->i64"), sym("cur")]],
                                                    vec![sym("i64->val"), vec![sym("ptr->i64"), sym("acc")]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("ca"), sym("ptr"), vec![sym("load"), sym("ptr"), sym("cur"), 15]]],
                                                    vec![sym("store"), sym("ptr"), sym("cur"), 15, sym("acc")],
                                                    vec![
                                                        sym("$x9"),
                                                        vec![sym("db"), vec![sym("-"), vec![sym("ptr->i64"), sym("ca")], sym("lo1")]],
                                                        vec![
                                                            sym("$x12"),
                                                            vec![sym("and"), sym("db"), 7],
                                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("ptr->i64"), sym("cur")]]]
                                                        ],
                                                        vec![
                                                            sym("$x16"),
                                                            vec![sym("u>="), sym("db"), sym("span")],
                                                            "rt_w1s_rev_copy",
                                                            vec![sym("i64->val"), vec![sym("ptr->i64"), sym("ca")]],
                                                            vec![sym("i64->val"), vec![sym("ptr->i64"), sym("cur")]]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("cb"), sym("ptr"), vec![sym("load"), sym("ptr"), sym("ca"), 15]]],
                                                            vec![sym("store"), sym("ptr"), sym("ca"), 15, sym("cur")],
                                                            vec![sym("$x10"), sym("acc"), sym("ca"), sym("cur"), sym("cb")]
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
    ]], vec![
        sym("routine"),
        "rt_fbip_vec_set",
        vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
        sym("val"),
        vec![
            sym("$x16"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            "rt_b_vec_set",
            sym("v"),
            sym("idx"),
            sym("val_v")
        ],
        vec![
            sym("$x9"),
            vec![sym("wv"), vec![sym("val->i64"), sym("v")], sym("wi"), vec![sym("val->i64"), sym("idx")]],
            vec![
                sym("$x16"),
                vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
                "rt_b_vec_set",
                sym("v"),
                sym("idx"),
                sym("val_v")
            ],
            vec![
                sym("$x9"),
                vec![sym("obj"), vec![sym("-"), sym("wv"), 5]],
                vec![
                    sym("$x16"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0], 248],
                        104
                    ],
                    "rt_b_vec_set",
                    sym("v"),
                    sym("idx"),
                    sym("val_v")
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("ns"),
                        vec![sym("tc-load"), sym("nursery-start")],
                        sym("ne"),
                        vec![sym("tc-load"), sym("nursery-end")],
                        sym("ab"),
                        vec![sym("tc-load"), sym("arena-base")],
                        sym("lo"),
                        vec![sym("if"), vec![sym("u>"), sym("ab"), sym("ns")], sym("ab"), sym("ns")]
                    ],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![sym("u>="), sym("lo"), sym("ne")],
                            vec![sym("u>="), vec![sym("-"), sym("obj"), sym("lo")], vec![sym("-"), sym("ne"), sym("lo")]]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("ab"), 0],
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 0],
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 3]
                                ],
                                vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                            ],
                            "rt_w1s_fbip_vec_set_old",
                            sym("v"),
                            sym("idx"),
                            sym("val_v")
                        ],
                        vec![sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("n"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8],
                            sym("i"),
                            vec![sym("sar"), sym("wi"), 3]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("i"), 0],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![sym("storex"), sym("val"), vec![sym("i64->ptr"), sym("obj")], sym("i"), 8, 16, sym("val_v")],
                        vec![sym("ret"), sym("v")]
                    ]
                ]
            ]
        ]
    ], vec![sym("routine"), "rt_w1s_fbip_vec_set_old", vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![sym("let"), vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("$x8"),
        vec![
            sym("obj"),
            vec![sym("-"), vec![sym("val->i64"), sym("v")], 5],
            sym("n"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8],
            sym("i"),
            vec![sym("sar"), sym("wi"), 3]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("i"), 0],
            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
        ],
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("slot"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("+"), sym("obj"), 16], vec![sym("shl"), sym("i"), 3]]
                ],
                vec![sym("ow"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]],
                vec![sym("otg"), sym("i64"), vec![sym("and"), sym("ow"), 7]],
                vec![sym("nv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]
            ],
            vec![
                sym("if"),
                vec![sym("u>="), vec![sym("-"), sym("otg"), 1], 6],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_rem_slot", sym("slot"), sym("nv")],
                    vec![sym("ret"), sym("v")]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("u<"),
                        vec![sym("-"), vec![sym("-"), sym("ow"), sym("otg")], sym("ns")],
                        vec![sym("-"), vec![sym("tc-load"), sym("nursery-end")], sym("ns")]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("slot")], 0, sym("val_v")],
                        vec![
                            sym("impl"),
                            vec![sym("static"), vec![sym("progn")]],
                            vec![sym("windows"), vec![sym("progn")]],
                            vec![sym("wasm32"), vec![sym("progn")]],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("ow"), sym("nv")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("ir"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 73800]],
                                                    0
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), vec![sym("shl"), sym("ir"), 16], 0],
                                                vec![
                                                    sym("or"),
                                                    vec![sym(">="), sym("ir"), 0],
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("otg"), 5],
                                                        vec![sym("!="), vec![sym("and"), sym("ir"), -281474976710656], -9223372036854775808]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("cvo"),
                                                        sym("i64"),
                                                        vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("nv"), 7], 1], vec![sym("-"), sym("nv"), 1], 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("not"),
                                                        vec![sym("and"), vec![sym("!="), sym("cvo"), 0], vec![sym("or"), vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cvo")], 8], sym("ow")], vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cvo")], 16], sym("ow")]]]
                                                    ],
                                                    vec![
                                                        sym("let*"),
                                                        vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("ow"), sym("otg")]]], vec![sym("psub"), sym("i64"), vec![sym("and"), vec![sym("load"), sym("i64"), sym("op"), 0], 248]]],
                                                        vec![sym("if"), vec![sym("if"), vec![sym(">="), sym("ir"), 0], vec![sym("!="), vec![sym("and"), vec![sym("shr"), 577282354, vec![sym("shr"), sym("psub"), 3]], 1], 0], vec![sym("or"), vec![sym("=="), sym("psub"), 64], vec![sym("and"), vec![sym("=="), sym("psub"), 168], vec![sym("u>="), vec![sym("load"), sym("i64"), sym("op"), 8], 2048]], vec![sym("and"), vec![sym("=="), sym("psub"), 104], vec![sym("u>="), vec![sym("load"), sym("i64"), sym("op"), 8], 8192]]]], vec![sym("call-void"), "rt_lib_drop_idle_if_ten", vec![sym("tc-load"), sym("base")], sym("ow"), sym("nv")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("v")]
                    ]
                ],
                vec![sym("call-void"), "rt_rem_slot", sym("slot"), sym("nv")],
                vec![
                    sym("impl"),
                    vec![sym("static"), vec![sym("progn")]],
                    vec![sym("windows"), vec![sym("progn")]],
                    vec![sym("wasm32"), vec![sym("progn")]],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("ow"), sym("nv")],
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("shl"),
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 73800]],
                                            0
                                        ],
                                        16
                                    ],
                                    0
                                ]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_lib_drop_idle_if_ten",
                                vec![sym("tc-load"), sym("base")],
                                sym("ow"),
                                sym("nv")
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("v")]
            ]
        ]
    ]]]]
}

/// Part 5 of the xa-air-rt-w1s-hof-routines Alien-S routine bundle: compact `rt_apply_list_plain`.
// local
fn xa_air_rt_w1s_hof_routines_part_05() -> Val {
    vec![vec![sym("routine"), "rt_apply_list_plain", vec![vec![sym("clo"), sym("val")], vec![sym("args"), sym("val")]], sym("->"), vec![sym("val")], vec![
        sym("let"),
        vec![vec![sym("cw"), sym("i64"), vec![sym("val->i64"), sym("clo")]]],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), sym("cw"), 7], 4],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let"),
            vec![vec![sym("cnt"), sym("i64"), 0], vec![sym("cur"), sym("val"), sym("args")]],
            vec![
                sym("while"),
                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cnt"), 1031],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nm"), sym("val"), vec![sym("call"), "rt_clo_name", sym("clo")]],
                            vec![
                                sym("m1"),
                                sym("val"),
                                vec![sym("call"), "rt_str_append2", vec![sym("data"), "rt_d_w1s_ap_pre"], sym("nm")]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_fatal_str",
                            vec![sym("call"), "rt_str_append2", sym("m1"), vec![sym("data"), "rt_d_w1s_ap_post"]]
                        ],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("cur"),
                    vec![
                        sym("load"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                        16
                    ]
                ]
            ],
            vec![
                sym("$x11"),
                vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                vec![
                    sym("call-void"),
                    "rt_err_expects",
                    vec![sym("data"), "rt_d_ef_aplist"],
                    vec![sym("val->i64"), sym("cur")]
                ],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("if"),
                vec![sym("<="), sym("cnt"), 16],
                vec![
                    sym("$x9"),
                    vec![sym("arity"), vec![sym("$x6"), vec![sym("-"), sym("cw"), 4], 16]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym(">="), sym("arity"), 0], vec![sym("=="), sym("arity"), sym("cnt")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("buf_i"), sym("i64"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69800]],
                                vec![sym("buf"), sym("ptr"), vec![sym("i64->ptr"), sym("buf_i")]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![sym("set!"), sym("cur"), sym("args")],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("cnt")],
                                vec![
                                    sym("storex"),
                                    sym("val"),
                                    sym("buf"),
                                    sym("i"),
                                    8,
                                    0,
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        8
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("cur"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        16
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![sym("tailcall"), "rt_call_clo", sym("clo"), sym("cnt"), sym("buf_i")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("totb"),
                        vec![sym("+"), 16, vec![sym("*"), sym("cnt"), 8]],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("vec"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]],
                    vec![
                        sym("$x2"),
                        sym("ns"),
                        vec![sym("tc-load"), sym("nursery-start")],
                        sym("ne"),
                        vec![sym("tc-load"), sym("nursery-end")],
                        sym("i"),
                        0
                    ]
                ],
                vec![
                    sym("$x3"),
                    sym("pp"),
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 104],
                    8,
                    sym("cnt")
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                        vec![sym("u<"), vec![sym("-"), sym("p"), sym("ns")], vec![sym("-"), sym("ne"), sym("ns")]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("dst"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]],
                            vec![sym("c"), sym("i64"), vec![sym("val->i64"), sym("args")]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("cnt")],
                            vec![sym("storex"), sym("i64"), sym("dst"), sym("i"), 8, 0, vec![sym("$x6"), sym("c"), 7]],
                            vec![sym("set!"), sym("c"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 15]],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("cur"), sym("args")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("cnt")],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), vec![sym("+"), sym("p"), 16], vec![sym("*"), sym("i"), 8]],
                                vec![
                                    sym("val->i64"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        8
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("cur"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    16
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_call_clo_vec", sym("clo"), sym("vec")]
            ]
        ]
    ]]]
}

/// Assembles the hof-routines Alien-S v2 routine bundle by appending its 5 decomposed parts.
// local
fn xa_air_rt_w1s_hof_raw() -> Val {
    append(
        xa_air_rt_w1s_hof_routines_part_01(),
        xa_air_rt_w1s_hof_routines_part_02(),
        xa_air_rt_w1s_hof_routines_part_03(),
        xa_air_rt_w1s_hof_routines_part_04(),
        xa_air_rt_w1s_hof_routines_part_05()
    )
}

/// Eagerly expanded HOF routines.
pub fn xa_air_rt_w1s_hof_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w1s_hof_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Part 1 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 2 routines.
// local
fn xa_air_rt_w1s_proc_routines_part_01() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1s_proc_lock",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_proc_lock"]]]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                        vec![sym("if"), sym("ok"), vec![sym("break")]]
                    ],
                    vec![sym("spin-hint")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_proc_unlock",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_proc_lock"]],
                0,
                0
            ]
        ]
    ]
}

/// Part 2 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 1 routines.
// local
fn xa_air_rt_w1s_proc_routines_part_02() -> Val {
    vec![vec![sym("routine"), "rt_b_proc_spawn", vec![vec![sym("argv"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 16], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("argv")], 7], 1],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
    ], vec![sym("$x8"), vec![
        sym("av_stk"),
        vec![sym("ptr->i64"), vec![sym("alloca"), 2064]],
        sym("av_buf"),
        vec![sym("call"), "rt_w1s_argv_build", sym("argv"), sym("av_stk")]
    ], vec![sym("$x9"), vec![sym("slot_idx"), -1, sym("handle_i"), 0, sym("tab"), vec![sym("sym-addr"), "rt_proc_tab"]], vec![sym("call-void"), "rt_w1s_proc_lock"], vec![
        sym("let"),
        vec![vec![sym("i"), sym("i64"), 0]],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), 64],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 5]]],
                        0
                    ],
                    0
                ],
                vec![sym("progn"), vec![sym("set!"), sym("slot_idx"), sym("i")], vec![sym("break")]]
            ],
            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
        ]
    ], vec![
        sym("$x11"),
        vec![sym("<"), sym("slot_idx"), 0],
        vec![sym("call-void"), "rt_w1s_proc_unlock"],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_full"]],
        vec![sym("ret"), vec![None]]
    ], vec![
        sym("let*"),
        vec![
            vec![sym("gp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_proc_generation"]]],
            vec![sym("gen"), sym("i64"), vec![sym("load"), sym("i64"), sym("gp"), 0]]
        ],
        vec![
            sym("$x11"),
            vec![sym("u>="), sym("gen"), 281474976710655],
            vec![sym("call-void"), "rt_w1s_proc_unlock"],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_full"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![sym("set!"), sym("gen"), vec![sym("+"), sym("gen"), 1]],
        vec![sym("store"), sym("i64"), sym("gp"), 0, sym("gen")],
        vec![
            sym("set!"),
            sym("handle_i"),
            vec![sym("or"), vec![sym("shl"), sym("gen"), 6], sym("slot_idx")]
        ],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("sp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]]
                ]
            ],
            vec![sym("store"), sym("i64"), sym("sp"), 0, -1],
            vec![sym("store"), sym("i64"), sym("sp"), 8, 0],
            vec![sym("store"), sym("i64"), sym("sp"), 16, -1],
            vec![sym("store"), sym("i64"), sym("sp"), 24, -1]
        ]
    ], vec![sym("call-void"), "rt_w1s_proc_unlock"], vec![
        sym("$x8"),
        vec![
            sym("p_in"),
            vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
            sym("p_out"),
            vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
            sym("r1"),
            vec![sym("sys"), sym("pipe2"), sym("p_in"), 524288]
        ],
        vec![
            sym("$x11"),
            vec![sym("<"), sym("r1"), 0],
            vec![sym("call-void"), "rt_w1s_proc_lock"],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]],
                0,
                0
            ],
            vec![sym("call-void"), "rt_w1s_proc_unlock"],
            vec![sym("call-void"), "rt_w1s_io_err"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("let"),
            vec![vec![sym("r2"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p_out"), 524288]]],
            vec![
                sym("$x11"),
                vec![sym("<"), sym("r2"), 0],
                vec![
                    sym("sys-void"),
                    sym("close"),
                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 0]]
                ],
                vec![
                    sym("sys-void"),
                    sym("close"),
                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 4]]
                ],
                vec![sym("call-void"), "rt_w1s_proc_lock"],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]],
                    0,
                    0
                ],
                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                vec![sym("call-void"), "rt_w1s_io_err"],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("in_rd"),
                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 0]],
                sym("in_wr"),
                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 4]],
                sym("out_rd"),
                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_out")], 0]],
                sym("out_wr"),
                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_out")], 4]],
                sym("pid"),
                vec![sym("sys"), sym("clone"), 17, 0, 0, 0, 0]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("darwin"),
                    vec![
                        sym("set!"),
                        sym("pid"),
                        vec![
                            sym("call"),
                            "rt_pal_spawn_exec_search",
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0],
                            sym("av_buf"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0],
                            sym("in_rd"),
                            sym("out_wr"),
                            -1
                        ]
                    ]
                ],
                vec![sym("portable")]
            ],
            vec![
                sym("$x11"),
                vec![sym("<"), sym("pid"), 0],
                vec![sym("sys-void"), sym("close"), sym("in_rd")],
                vec![sym("sys-void"), sym("close"), sym("in_wr")],
                vec![sym("sys-void"), sym("close"), sym("out_rd")],
                vec![sym("sys-void"), sym("close"), sym("out_wr")],
                vec![sym("call-void"), "rt_w1s_proc_lock"],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]],
                    0,
                    0
                ],
                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                vec![sym("call-void"), "rt_w1s_io_err"],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("pid"), 0],
                vec![
                    sym("$x9"),
                    vec![
                        sym("cmd0"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0],
                        sym("envp"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0],
                        sym("pbuf"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 512]]
                    ],
                    vec![sym("call-void"), "rt_w1s_sig_dfl_child"],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("in_rd"), 0],
                        vec![sym("sys-void"), sym("fcntl"), 0, 2, 0],
                        vec![sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("out_wr"), 1],
                        vec![sym("sys-void"), sym("fcntl"), 1, 2, 0],
                        vec![sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0]
                    ],
                    vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                    vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                    vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                    vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                    vec![
                        sym("$x9"),
                        vec![sym("has_slash"), 0, sym("clen"), 0],
                        vec![
                            sym("while"),
                            vec![
                                sym("and"),
                                vec![sym("<"), sym("clen"), 480],
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd0")], sym("clen")]
                                    ],
                                    0
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd0")], sym("clen")]
                                    ],
                                    47
                                ],
                                vec![sym("set!"), sym("has_slash"), 1]
                            ],
                            vec![sym("set!"), sym("clen"), vec![sym("+"), sym("clen"), 1]]
                        ],
                        vec![
                            sym("$x12"),
                            sym("has_slash"),
                            vec![sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                            vec![
                                sym("$x11"),
                                vec![sym(">"), sym("clen"), 0],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_exec_try_pfx",
                                    vec![sym("data"), "rt_d_w1s_usrbin"],
                                    sym("cmd0"),
                                    sym("pbuf"),
                                    sym("av_buf"),
                                    sym("envp")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_exec_try_pfx",
                                    vec![sym("data"), "rt_d_w1s_bin"],
                                    sym("cmd0"),
                                    sym("pbuf"),
                                    sym("av_buf"),
                                    sym("envp")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_exec_try_pfx",
                                    vec![sym("data"), "rt_d_w1s_usrlocbin"],
                                    sym("cmd0"),
                                    sym("pbuf"),
                                    sym("av_buf"),
                                    sym("envp")
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_pspawn_pre"]],
                        vec![sym("call-void"), "rt_write_all", 2, sym("cmd0"), sym("clen")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("has_slash"), 0],
                            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_sexec_post2"]],
                            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_sexec_post"]]
                        ],
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_nl"]],
                        vec![sym("sys-void"), sym("exit_group"), 127]
                    ]
                ]
            ],
            vec![sym("sys-void"), sym("close"), sym("in_rd")],
            vec![sym("sys-void"), sym("close"), sym("out_wr")],
            vec![sym("call-void"), "rt_w1s_proc_lock"],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("sp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]]
                    ]
                ],
                vec![sym("$x3"), sym("sp"), 8, sym("pid"), 16, sym("in_wr"), 24, sym("out_rd"), 0, sym("handle_i")]
            ],
            vec![sym("call-void"), "rt_w1s_proc_unlock"],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("handle_i"), 3]]]
        ]
    ]]]]]
}

/// Part 3 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 2 routines.
// local
fn xa_air_rt_w1s_proc_routines_part_03() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_proc_write",
            vec![vec![sym("h"), sym("val")], vec![sym("data"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("$x9"),
                vec![sym("hw"), vec![sym("val->i64"), sym("h")], sym("dw"), vec![sym("val->i64"), sym("data")]],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sp"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sym-addr"), "rt_proc_tab"],
                                        vec![sym("shl"), vec![sym("and"), sym("hi"), 63], 5]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("=="), sym("dw"), 7],
                            vec![sym("call-void"), "rt_w1s_proc_lock"],
                            vec![
                                sym("$x11"),
                                vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("old_fd"), vec![sym("load"), sym("i64"), sym("sp"), 16]],
                                vec![sym("store"), sym("i64"), sym("sp"), 16, -1],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("old_fd"), 0],
                                    vec![sym("sys-void"), sym("close"), sym("old_fd")]
                                ],
                                vec![sym("ret"), vec![sym("true")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 2],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("call-void"), "rt_w1s_proc_lock"],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("fd"), vec![sym("load"), sym("i64"), sym("sp"), 16]],
                            vec![
                                sym("$x11"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("dupfd"), sym("i64"), vec![sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("dupfd"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                ],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("so"),
                                        vec![sym("-"), sym("dw"), 2],
                                        sym("slen"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8],
                                        sym("rc"),
                                        vec![sym("call"), "rt_w1s_write_all_chk", sym("dupfd"), vec![sym("+"), sym("so"), 16], sym("slen")]
                                    ],
                                    vec![sym("sys-void"), sym("close"), sym("dupfd")],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("rc"), 0],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![sym("ret"), vec![sym("true")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_proc_read_line",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sp"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sym-addr"), "rt_proc_tab"],
                                        vec![sym("shl"), vec![sym("and"), sym("hi"), 63], 5]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1s_proc_lock"],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("fd"), vec![sym("load"), sym("i64"), sym("sp"), 24]],
                            vec![
                                sym("$x11"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("!="), vec![sym("shr"), sym("fd"), 32], 0],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_rl_toolarge"]],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("dupfd"), sym("i64"), vec![sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("dupfd"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                                        0,
                                        vec![sym("+"), sym("dupfd"), 1]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("line"), sym("val"), vec![sym("call"), "rt_w1s_fd_read_line", sym("dupfd"), sym("hi")]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                        vec![sym("sys-void"), sym("close"), sym("dupfd")],
                                        vec![sym("ret"), sym("line")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 4 of the xa-air-rt-w1s-proc-routines Alien-S routine bundle: 1 routines.
// local
fn xa_air_rt_w1s_proc_routines_part_04() -> Val {
    vec![vec![sym("routine"), "rt_b_proc_wait", vec![vec![sym("h"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 16], vec![sym("let"), vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]], vec![
        sym("$x11"),
        vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
        vec![sym("ret"), vec![None]]
    ], vec![
        sym("let"),
        vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
        vec![
            sym("$x11"),
            vec![sym("<"), sym("hi"), 64],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("sp"),
                    sym("ptr"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("sym-addr"), "rt_proc_tab"],
                            vec![sym("shl"), vec![sym("and"), sym("hi"), 63], 5]
                        ]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_w1s_proc_lock"],
            vec![
                sym("$x11"),
                vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("pid"),
                    vec![sym("load"), sym("i64"), sym("sp"), 8],
                    sym("in_w"),
                    vec![sym("load"), sym("i64"), sym("sp"), 16],
                    sym("out_raw"),
                    vec![sym("load"), sym("i64"), sym("sp"), 24],
                    sym("out_r"),
                    vec![sym("if"), vec![sym("<"), sym("out_raw"), 0], -1, vec![sym("and"), sym("out_raw"), 2147483647]]
                ],
                vec![sym("$x3"), sym("sp"), 0, -1, 8, 0, 16, -1, 24, -1],
                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                vec![sym("if"), vec![sym(">="), sym("in_w"), 0], vec![sym("sys-void"), sym("close"), sym("in_w")]],
                vec![
                    sym("$x9"),
                    vec![sym("wst"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]], sym("wrc"), 0, sym("reaped"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wst")], 0, 0],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("out_r"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 2048]]],
                                vec![sym("pfd"), sym("ptr"), vec![sym("alloca"), 8]],
                                vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]],
                                vec![sym("poll_ms"), sym("i64"), 5]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![sym("set!"), sym("wrc"), vec![sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 1, 0]],
                                vec![sym("if"), vec![sym("=="), sym("wrc"), -4], vec![sym("continue")]],
                                vec![
                                    sym("$x12"),
                                    sym("wrc"),
                                    vec![sym("progn"), vec![sym("set!"), sym("reaped"), 1], vec![sym("break")]]
                                ],
                                vec![sym("store"), sym("i32"), sym("pfd"), 0, vec![sym("trunc"), sym("i32"), sym("out_r")]],
                                vec![sym("store"), sym("i16"), sym("pfd"), 4, vec![sym("trunc"), sym("i16"), 1]],
                                vec![sym("store"), sym("i16"), sym("pfd"), 6, vec![sym("trunc"), sym("i16"), 0]],
                                vec![sym("$x3"), sym("ts"), 0, 0, 8, vec![sym("*"), sym("poll_ms"), 1000000]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("prc"),
                                            sym("i64"),
                                            vec![
                                                sym("sys"),
                                                sym("ppoll"),
                                                vec![sym("ptr->i64"), sym("pfd")],
                                                1,
                                                vec![sym("ptr->i64"), sym("ts")],
                                                0,
                                                8
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("prc"), -4], vec![sym("continue")]],
                                    vec![sym("if"), vec![sym("<"), sym("prc"), 0], vec![sym("break")]],
                                    vec![
                                        sym("$x13"),
                                        sym("prc"),
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("$x11"),
                                                vec![sym("<"), sym("poll_ms"), 50],
                                                vec![sym("$x23"), sym("poll_ms"), sym("poll_ms")],
                                                vec![sym("$x15"), vec![sym(">"), sym("poll_ms"), 50], sym("poll_ms"), 50]
                                            ],
                                            vec![sym("continue")]
                                        ]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![
                                            sym("rev"),
                                            vec![sym("and"), vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i16"), sym("pfd"), 6]], 65535]
                                        ],
                                        vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("rev"), 1], 0], vec![sym("break")]],
                                        vec![sym("set!"), sym("poll_ms"), 5],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("read"), sym("out_r"), sym("dbuf"), 2048]]],
                                            vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                            vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("break")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("out_r")]
                        ]
                    ],
                    vec![
                        sym("$x13"),
                        sym("reaped"),
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![sym("set!"), sym("wrc"), vec![sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0]],
                            vec![sym("if"), vec![sym("!="), sym("wrc"), -4], vec![sym("break")]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w1s_proc_lock"],
                    vec![sym("store"), sym("i64"), sym("sp"), 0, 0],
                    vec![sym("call-void"), "rt_w1s_proc_unlock"],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("wrc"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("status"),
                            vec![
                                sym("and"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("wst")], 0]],
                                65535
                            ],
                            sym("sig"),
                            vec![sym("and"), sym("status"), 127],
                            sym("code"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sig"), 0],
                                vec![sym("and"), vec![sym("shr"), sym("status"), 8], 255],
                                vec![sym("+"), 128, sym("sig")]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("code"), 3]]]
                    ]
                ]
            ]
        ]
    ]]]]
}

/// Raw compacted proc-routines bundle.
// local
fn xa_air_rt_w1s_proc_raw() -> Val {
    append(
        xa_air_rt_w1s_proc_routines_part_01(),
        xa_air_rt_w1s_proc_routines_part_02(),
        xa_air_rt_w1s_proc_routines_part_03(),
        xa_air_rt_w1s_proc_routines_part_04()
    )
}

/// Assembles the proc-routines Alien-S v2 routine bundle (eagerly expanded).
pub fn xa_air_rt_w1s_proc_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w1s_proc_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Part 1 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 10 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_01() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_cli_file_arg",
            vec![vec![sym("path_cstr"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("path_cstr")]]],
                vec![sym("tailcall"), "rt_b_read_file", sym("p")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_aln_file_arg",
            vec![vec![sym("path_cstr"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("path_cstr")]],
                    vec![sym("src"), sym("val"), vec![sym("call"), "rt_b_read_file", sym("p")]]
                ],
                vec![sym("tailcall"), "rt_parse_lisp", sym("src")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_aln_manifest_val",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("content"), sym("val"), vec![sym("call"), "rt_b_read_file", sym("path")]],
                    vec![
                        sym("$x2"),
                        sym("slen"),
                        vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2], 8],
                        sym("pos"),
                        0
                    ],
                    vec![sym("acc"), sym("val"), vec![None]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("base"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2], 16]
                            ],
                            vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("base")]],
                            vec![sym("eol"), sym("i64"), sym("pos")]
                        ],
                        vec![
                            sym("while"),
                            vec![
                                sym("and"),
                                vec![sym("<"), sym("eol"), sym("slen")],
                                vec![sym("!="), vec![sym("$x5"), sym("bp"), sym("eol")], 10]
                            ],
                            vec![sym("$x23"), sym("eol"), 1]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("ls"), sym("pos"), sym("le"), sym("eol")],
                            vec![
                                sym("set!"),
                                sym("pos"),
                                vec![sym("if"), vec![sym("<"), sym("eol"), sym("slen")], vec![sym("+"), sym("eol"), 1], sym("eol")]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("ls"), sym("le")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("c"), vec![sym("$x5"), sym("bp"), sym("ls")]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("c"), 32],
                                            vec![sym("=="), sym("c"), 9],
                                            vec![sym("=="), sym("c"), 13]
                                        ],
                                        vec![sym("$x23"), sym("ls"), 1],
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym(">"), sym("le"), sym("ls")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("c"), vec![sym("$x5"), sym("bp"), vec![sym("-"), sym("le"), 1]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("c"), 32],
                                            vec![sym("=="), sym("c"), 9],
                                            vec![sym("=="), sym("c"), 13]
                                        ],
                                        vec![sym("$x24"), sym("le"), 1],
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("<"), sym("ls"), sym("le")],
                                    vec![sym("!="), vec![sym("$x5"), sym("bp"), sym("ls")], 35]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("fname"),
                                            sym("val"),
                                            vec![sym("call"), "rt_w1s_str_slice_copy", sym("content"), sym("ls"), sym("le")]
                                        ],
                                        vec![sym("fsrc"), sym("val"), vec![sym("call"), "rt_b_read_file", sym("fname")]],
                                        vec![sym("forms"), sym("val"), vec![sym("call"), "rt_parse_lisp", sym("fsrc")]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("forms")], 7], 1],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("pobj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("forms")], 1]],
                                                vec![sym("hd"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("pobj")], 8]],
                                                vec![sym("tl"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("pobj")], 16]]
                                            ],
                                            vec![
                                                sym("$x10"),
                                                sym("forms"),
                                                sym("tl"),
                                                sym("acc"),
                                                vec![sym("call"), "rt_b_cons", sym("hd"), sym("acc")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_b_reverse", sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_aln_manifest",
            vec![vec![sym("path_cstr"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("path_cstr")]]],
                vec![sym("tailcall"), "rt_cli_aln_manifest_val", sym("p")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_cstr_eq_str",
            vec![vec![sym("cstr"), sym("i64")], vec![sym("s"), sym("val")]],
            sym("i64"),
            vec![sym("if"), vec![sym("=="), sym("cstr"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("sobj"),
                        vec![sym("-"), vec![sym("val->i64"), sym("s")], 2],
                        sym("slen"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sobj")], 8]
                    ],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sobj"), 16]]],
                    vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cstr")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("slen")],
                    vec![
                        sym("$x9"),
                        vec![sym("cc"), vec![sym("$x5"), sym("cp"), sym("i")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                sym("cc"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]]
                            ],
                            vec![sym("ret"), 0]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![
                    sym("$x13"),
                    vec![sym("$x5"), sym("cp"), sym("slen")],
                    vec![sym("ret"), 1],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_validate_u64",
            vec![vec![sym("$x7"), sym("val_cstr"), sym("max_v")]],
            sym("i64"),
            vec![sym("$x13"), sym("val_cstr"), vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("val_cstr")]],
                    vec![sym("$x2"), sym("acc"), 0, sym("n"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("c"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("n")]]],
                        vec![sym("if"), vec![sym("=="), sym("c"), 0], vec![sym("break")]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("c"), 48], vec![sym(">"), sym("c"), 57]],
                            vec![sym("ret"), 0]
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]],
                        vec![sym("if"), vec![sym(">"), sym("n"), 18], vec![sym("ret"), 0]],
                        vec![
                            sym("set!"),
                            sym("acc"),
                            vec![sym("+"), vec![sym("*"), sym("acc"), 10], vec![sym("-"), sym("c"), 48]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("n"), 0], vec![sym("u>"), sym("acc"), sym("max_v")]],
                    vec![sym("ret"), 0],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_validate_int",
            vec![vec![sym("val_cstr"), sym("i64")]],
            sym("i64"),
            vec![sym("$x13"), sym("val_cstr"), vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("val_cstr")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("c0"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), 0]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("c0"), 45], vec![sym("=="), sym("c0"), 43]],
                        vec![sym("set!"), sym("i"), 1]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("start"), sym("i64"), sym("i")]],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("$x9"),
                            vec![sym("c"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]]],
                            vec![sym("if"), vec![sym("=="), sym("c"), 0], vec![sym("break")]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("c"), 48], vec![sym(">"), sym("c"), 57]],
                                vec![sym("ret"), 0]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("if"), vec![sym(">"), sym("i"), sym("start")], vec![sym("ret"), 1], vec![sym("ret"), 0]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_vcf_die_missing",
            vec![vec![sym("flag_cstr"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_err"]],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_miss"]],
            vec![sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("flag_cstr")],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_miss2"]],
            vec![sym("sys-void"), sym("exit_group"), 2],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_cli_vcf_die_invalid",
            vec![vec![sym("$x7"), sym("flag_cstr"), sym("val_cstr")], vec![sym("detail"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_err"]],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_inv"]],
            vec![sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("val_cstr")],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_inv2"]],
            vec![sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("flag_cstr")],
            vec![sym("call-void"), "rt_write_cstr", 2, sym("detail")],
            vec![sym("sys-void"), sym("exit_group"), 2],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_cli_vcf_die_unknown",
            vec![vec![sym("flag_cstr"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_err"]],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_unk"]],
            vec![sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("flag_cstr")],
            vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_vcf_unk2"]],
            vec![sym("sys-void"), sym("exit_group"), 2],
            vec![sym("ret")]
        ]
    ]
}

/// Part 2 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 5 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_02() -> Val {
    vec![vec![
        sym("routine"),
        "rt_cli_cstr_in_words",
        vec![vec![sym("cstr"), sym("i64")], vec![sym("s"), sym("val")]],
        sym("i64"),
        vec![sym("if"), vec![sym("=="), sym("cstr"), 0], vec![sym("ret"), 0]],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("sobj"),
                    vec![sym("-"), vec![sym("val->i64"), sym("s")], 2],
                    sym("slen"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sobj")], 8]
                ],
                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sobj"), 16]]],
                vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cstr")]],
                vec![sym("pos"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("pos"), sym("slen")],
                vec![
                    sym("$x9"),
                    vec![sym("start"), sym("pos")],
                    vec![
                        sym("while"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("!="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                32
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("tlen"), vec![sym("-"), sym("pos"), sym("start")], sym("j"), 0, sym("ok"), 1],
                        vec![
                            sym("$x11"),
                            vec![sym(">"), sym("tlen"), 0],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("j"), sym("tlen")],
                                vec![
                                    sym("$x11"),
                                    vec![
                                        sym("!="),
                                        vec![sym("$x5"), sym("cp"), sym("j")],
                                        vec![sym("$x5"), sym("sp"), vec![sym("+"), sym("start"), sym("j")]]
                                    ],
                                    vec![sym("set!"), sym("ok"), 0],
                                    vec![sym("break")]
                                ],
                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                            ],
                            vec![
                                sym("$x14"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("ok"), 0],
                                    vec![sym("=="), vec![sym("$x5"), sym("cp"), sym("tlen")], 0]
                                ],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("pos"), sym("slen")],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ]
    ], vec![
        sym("routine"),
        "rt_cli_is_val_flag",
        vec![vec![sym("arg"), sym("i64")]],
        sym("i64"),
        vec![sym("tailcall"), "rt_cli_cstr_in_words", sym("arg"), vec![sym("data"), "rt_d_w1s_val_flags"]]
    ], vec![
        sym("routine"),
        "rt_cli_is_bool_flag",
        vec![vec![sym("arg"), sym("i64")]],
        sym("i64"),
        vec![sym("tailcall"), "rt_cli_cstr_in_words", sym("arg"), vec![sym("data"), "rt_d_w1s_bool_flags"]]
    ], vec![
        sym("routine"),
        "rt_cli_validate_flags",
        None,
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("$x9"),
            vec![
                sym("argc"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argc"]], 0],
                sym("argv"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]], 0],
                sym("i"),
                1
            ],
            vec![sym("$x13"), sym("argv"), vec![sym("ret")]],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("argc")],
                vec![
                    sym("$x9"),
                    vec![sym("arg"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]],
                    vec![sym("$x13"), sym("arg"), vec![sym("break")]],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_dd"]],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_gcsz"]],
                                0
                            ],
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_gcth"]],
                                0
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("i"), sym("argc")],
                            vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("v"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]],
                            vec![
                                sym("$x13"),
                                vec![sym("call"), "rt_cli_validate_u64", sym("v"), 4294967296],
                                vec![
                                    sym("call-void"),
                                    "rt_cli_vcf_die_invalid",
                                    sym("arg"),
                                    sym("v"),
                                    vec![sym("data"), "rt_d_w1s_vcf_invgc"]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                        vec![sym("continue")]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_s"]],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("i"), sym("argc")],
                                vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("v"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]],
                                vec![
                                    sym("$x13"),
                                    vec![sym("call"), "rt_cli_validate_u64", sym("v"), 1099511627776],
                                    vec![
                                        sym("call-void"),
                                        "rt_cli_vcf_die_invalid",
                                        sym("arg"),
                                        sym("v"),
                                        vec![sym("data"), "rt_d_w1s_vcf_invs"]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![sym("continue")]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_bench"]],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("i"), sym("argc")],
                                vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("v"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]],
                                vec![
                                    sym("$x13"),
                                    vec![sym("call"), "rt_cli_validate_u64", sym("v"), 4294967295],
                                    vec![
                                        sym("call-void"),
                                        "rt_cli_vcf_die_invalid",
                                        sym("arg"),
                                        sym("v"),
                                        vec![sym("data"), "rt_d_w1s_vcf_invb"]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![sym("continue")]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_intarg"]],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("i"), sym("argc")],
                                vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("v"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]],
                                vec![
                                    sym("$x13"),
                                    vec![sym("call"), "rt_cli_validate_int", sym("v")],
                                    vec![
                                        sym("call-void"),
                                        "rt_cli_vcf_die_invalid",
                                        sym("arg"),
                                        sym("v"),
                                        vec![sym("data"), "rt_d_w1s_vcf_invint"]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![sym("continue")]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_is_val_flag", sym("arg")],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("i"), sym("argc")],
                                vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![sym("continue")]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_is_bool_flag", sym("arg")],
                        vec![sym("progn"), vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]], vec![sym("continue")]]
                    ],
                    vec![sym("call-void"), "rt_cli_vcf_die_unknown", sym("arg")],
                    vec![sym("break")]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_cli_repl_cstr_eq",
        vec![vec![sym("$x7"), sym("a"), sym("b")]],
        sym("i64"),
        vec![
            sym("let"),
            vec![
                vec![sym("pa"), sym("ptr"), vec![sym("i64->ptr"), sym("a")]],
                vec![sym("pb"), sym("ptr"), vec![sym("i64->ptr"), sym("b")]],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ca"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pa"), sym("i")]],
                        sym("cb"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pb"), sym("i")]]
                    ],
                    vec![sym("if"), vec![sym("!="), sym("ca"), sym("cb")], vec![sym("ret"), 0]],
                    vec![sym("if"), vec![sym("=="), sym("ca"), 0], vec![sym("ret"), 1]],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ],
            vec![sym("ret"), 0]
        ]
    ]]
}

/// Part 3 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 1 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_03() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_cli_repl_readline",
            vec![vec![sym("$x7"), sym("fd"), sym("line_buf"), sym("in_buf"), sym("st_ptr")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), sym("line_buf")]],
                    vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), sym("in_buf")]],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("st_ptr")]],
                    vec![sym("$x2"), sym("n"), 0, sym("got"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("pos"),
                            vec![sym("load"), sym("i64"), sym("sp"), 0],
                            sym("end_i"),
                            vec![sym("load"), sym("i64"), sym("sp"), 8],
                            sym("ch"),
                            -1
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pos"), sym("end_i")],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("ch"), vec![sym("$x5"), sym("ip"), sym("pos")]],
                                vec![sym("store"), sym("i64"), sym("sp"), 0, vec![sym("+"), sym("pos"), 1]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("$x9"),
                                    vec![sym("rc"), vec![sym("sys"), sym("read"), sym("fd"), sym("in_buf"), 65536]],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("break")]],
                                    vec![sym("store"), sym("i64"), sym("sp"), 8, sym("rc")],
                                    vec![sym("set!"), sym("ch"), vec![sym("$x5"), sym("ip"), 0]],
                                    vec![sym("store"), sym("i64"), sym("sp"), 0, 1],
                                    vec![sym("break")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("ch"), 0],
                            vec![sym("if"), vec![sym("=="), sym("got"), 0], vec![sym("ret"), -1], vec![sym("break")]]
                        ],
                        vec![sym("set!"), sym("got"), 1],
                        vec![sym("if"), vec![sym("=="), sym("ch"), 10], vec![sym("break")]],
                        vec![
                            sym("$x11"),
                            vec![sym("<"), sym("n"), 65534],
                            vec![sym("$x4"), sym("lp"), sym("n"), sym("ch")],
                            vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                        ]
                    ]
                ],
                vec![
                    sym("$x15"),
                    vec![
                        sym("and"),
                        vec![sym(">"), sym("n"), 0],
                        vec![sym("=="), vec![sym("$x5"), sym("lp"), vec![sym("-"), sym("n"), 1]], 13]
                    ],
                    sym("n"),
                    vec![sym("-"), sym("n"), 1]
                ],
                vec![sym("$x4"), sym("lp"), sym("n"), 0],
                vec![sym("ret"), sym("n")]
            ]
        ]
    ]
}

/// Part 4 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 1 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_04() -> Val {
    vec![vec![sym("routine"), "rt_cli_run_repl", vec![
        vec![
            sym("$x7"),
            sym("init_cstr"),
            sym("step_cstr"),
            sym("reply_cstr"),
            sym("tsep_cstr"),
            sym("sfile_cstr"),
            sym("raw_flag")
        ]
    ], sym("->"), None, vec![sym("$x9"), vec![sym("etab"), vec![sym("sym-addr"), "xa_exports_table"]], vec![
        sym("$x11"),
        vec![sym("or"), vec![sym("=="), sym("init_cstr"), 0], vec![sym("=="), sym("step_cstr"), 0]],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_bad_call"]],
        vec![sym("ret")]
    ], vec![sym("let"), vec![
        vec![
            sym("init_clo"),
            sym("val"),
            vec![sym("call"), "rt_find_export", sym("etab"), sym("init_cstr")]
        ],
        vec![
            sym("step_clo"),
            sym("val"),
            vec![sym("call"), "rt_find_export", sym("etab"), sym("step_cstr")]
        ],
        vec![
            sym("reply_clo"),
            sym("val"),
            vec![
                sym("$x12"),
                sym("reply_cstr"),
                vec![sym("call"), "rt_find_export", sym("etab"), sym("reply_cstr")],
                vec![None]
            ]
        ]
    ], vec![
        sym("$x11"),
        vec![
            sym("or"),
            vec![sym("=="), vec![sym("val->i64"), sym("init_clo")], 0],
            vec![sym("=="), vec![sym("val->i64"), sym("step_clo")], 0],
            vec![
                sym("and"),
                vec![sym("!="), sym("reply_cstr"), 0],
                vec![sym("=="), vec![sym("val->i64"), sym("reply_clo")], 0]
            ]
        ],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_bad_call"]],
        vec![sym("ret")]
    ], vec![sym("let*"), vec![
        vec![sym("state"), sym("val"), vec![sym("call"), "rt_apply_list", sym("init_clo"), vec![None]]],
        vec![sym("fd"), sym("i64"), 0]
    ], vec![
        sym("$x12"),
        sym("sfile_cstr"),
        vec![
            sym("progn"),
            vec![sym("set!"), sym("fd"), vec![sym("sys"), sym("openat"), -100, sym("sfile_cstr"), 524288, 0]],
            vec![
                sym("if"),
                vec![sym("<"), sym("fd"), 0],
                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret")]]
            ]
        ]
    ], vec![sym("$x8"), vec![
        sym("line_buf"),
        vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0],
        sym("turn_buf"),
        vec![sym("call"), "rt_w1s_mmap_anon", 1048576, 0],
        sym("in_buf"),
        vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0],
        sym("rb_st_addr"),
        vec![sym("ptr->i64"), vec![sym("alloca"), 16]],
        sym("turn_num"),
        0,
        sym("eof_flag"),
        0
    ], vec![
        sym("$x11"),
        vec![
            sym("or"),
            vec![sym("<="), sym("line_buf"), 0],
            vec![sym("<="), sym("turn_buf"), 0],
            vec![sym("<="), sym("in_buf"), 0]
        ],
        vec![
            sym("if"),
            vec![sym(">"), sym("line_buf"), 0],
            vec![sym("sys-void"), sym("munmap"), sym("line_buf"), 65536]
        ],
        vec![
            sym("if"),
            vec![sym(">"), sym("turn_buf"), 0],
            vec![sym("sys-void"), sym("munmap"), sym("turn_buf"), 1048576]
        ],
        vec![
            sym("if"),
            vec![sym(">"), sym("in_buf"), 0],
            vec![sym("sys-void"), sym("munmap"), sym("in_buf"), 65536]
        ],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("!="), sym("sfile_cstr"), 0], vec![sym(">="), sym("fd"), 0]],
            vec![sym("sys-void"), sym("close"), sym("fd")]
        ],
        vec![sym("call-void"), "rt_w1s_io_err"],
        vec![sym("ret")]
    ], vec![sym("$x3"), vec![sym("i64->ptr"), sym("rb_st_addr")], 0, 0, 8, 0], vec![sym("while"), vec![sym("=="), sym("eof_flag"), 0], vec![
        sym("$x9"),
        vec![sym("tlen"), 0],
        vec![
            sym("$x12"),
            sym("tsep_cstr"),
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rlen"),
                        vec![
                            sym("call"),
                            "rt_cli_repl_readline",
                            sym("fd"),
                            sym("line_buf"),
                            sym("in_buf"),
                            sym("rb_st_addr")
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("rlen"), 0],
                        vec![sym("set!"), sym("eof_flag"), 1],
                        vec![sym("break")]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_repl_cstr_eq", sym("line_buf"), sym("tsep_cstr")],
                        vec![sym("break")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("tlen"), 0],
                        vec![
                            sym("$x11"),
                            vec![sym("<"), sym("tlen"), 1048570],
                            vec![sym("$x4"), vec![sym("i64->ptr"), sym("turn_buf")], sym("tlen"), 10],
                            vec![sym("$x23"), sym("tlen"), 1]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("and"),
                            vec![sym(">"), sym("rlen"), 0],
                            vec![sym("<"), vec![sym("+"), sym("tlen"), sym("rlen")], 1048570]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("turn_buf"), sym("tlen")]],
                            vec![sym("i64->ptr"), sym("line_buf")],
                            sym("rlen")
                        ],
                        vec![sym("$x23"), sym("tlen"), sym("rlen")]
                    ]
                ]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("rlen"),
                    vec![
                        sym("call"),
                        "rt_cli_repl_readline",
                        sym("fd"),
                        sym("line_buf"),
                        sym("in_buf"),
                        sym("rb_st_addr")
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("rlen"), 0], vec![sym("break")]],
                vec![
                    sym("$x11"),
                    vec![sym(">"), sym("rlen"), 0],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("turn_buf")],
                        vec![sym("i64->ptr"), sym("line_buf")],
                        sym("rlen")
                    ],
                    vec![sym("set!"), sym("tlen"), sym("rlen")]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("!="), sym("eof_flag"), 0], vec![sym("=="), sym("tlen"), 0]],
            vec![sym("break")]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("turn_buf")]],
                vec![sym("$x2"), sym("s"), 0, sym("e"), sym("tlen")]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("s"), sym("e")],
                vec![
                    sym("$x9"),
                    vec![sym("c"), vec![sym("$x5"), sym("tp"), sym("s")]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("c"), 32],
                            vec![sym("=="), sym("c"), 9],
                            vec![sym("=="), sym("c"), 10],
                            vec![sym("=="), sym("c"), 13]
                        ],
                        vec![sym("set!"), sym("s"), vec![sym("+"), sym("s"), 1]],
                        vec![sym("break")]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("e"), sym("s")],
                vec![
                    sym("$x9"),
                    vec![sym("c"), vec![sym("$x5"), sym("tp"), vec![sym("-"), sym("e"), 1]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("c"), 32],
                            vec![sym("=="), sym("c"), 9],
                            vec![sym("=="), sym("c"), 10],
                            vec![sym("=="), sym("c"), 13]
                        ],
                        vec![sym("$x24"), sym("e"), 1],
                        vec![sym("break")]
                    ]
                ]
            ],
            vec![sym("if"), vec![sym(">="), sym("s"), sym("e")], vec![sym("continue")]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), sym("tsep_cstr"), 0],
                    vec![sym("=="), vec![sym("$x5"), sym("tp"), sym("s")], 35]
                ],
                vec![sym("continue")]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("-"), sym("e"), sym("s")], 4],
                vec![
                    sym("$x9"),
                    vec![
                        sym("c0"),
                        vec![sym("or"), vec![sym("$x5"), sym("tp"), sym("s")], 32],
                        sym("c1"),
                        vec![sym("or"), vec![sym("$x5"), sym("tp"), vec![sym("+"), sym("s"), 1]], 32],
                        sym("c2"),
                        vec![sym("or"), vec![sym("$x5"), sym("tp"), vec![sym("+"), sym("s"), 2]], 32],
                        sym("c3"),
                        vec![sym("or"), vec![sym("$x5"), sym("tp"), vec![sym("+"), sym("s"), 3]], 32]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("c2"), 105],
                            vec![sym("=="), sym("c3"), 116],
                            vec![
                                sym("or"),
                                vec![sym("and"), vec![sym("=="), sym("c0"), 113], vec![sym("=="), sym("c1"), 117]],
                                vec![sym("and"), vec![sym("=="), sym("c0"), 101], vec![sym("=="), sym("c1"), 120]]
                            ]
                        ],
                        vec![sym("break")]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("tstr"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_w1s_str_from_buf",
                            vec![sym("+"), sym("turn_buf"), sym("s")],
                            vec![sym("-"), sym("e"), sym("s")]
                        ]
                    ],
                    vec![sym("a1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("state"), vec![None]]],
                    vec![sym("a2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("tstr"), sym("a1")]]
                ],
                vec![sym("set!"), sym("state"), vec![sym("call"), "rt_apply_list", sym("step_clo"), sym("a2")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("outv"),
                            sym("val"),
                            vec![
                                sym("$x12"),
                                sym("reply_cstr"),
                                vec![
                                    sym("call"),
                                    "rt_apply_list",
                                    sym("reply_clo"),
                                    vec![sym("call"), "rt_b_cons", sym("state"), vec![None]]
                                ],
                                sym("state")
                            ]
                        ],
                        vec![
                            sym("outs"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("outv")], 7], 2],
                                sym("outv"),
                                vec![sym("call"), "rt_b_format_sexp", sym("outv")]
                            ]
                        ]
                    ],
                    vec![sym("$x23"), sym("turn_num"), 1],
                    vec![
                        sym("$x12"),
                        sym("raw_flag"),
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_write_cstr", 1, sym("outs")],
                            vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_nl"]]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_w1s_turn_h1"]],
                            vec![sym("call-void"), "rt_prof_write_u64", 1, sym("turn_num")],
                            vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_w1s_turn_h2"]],
                            vec![sym("call-void"), "rt_write_cstr", 1, sym("outs")],
                            vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_w1s_turn_e1"]],
                            vec![sym("call-void"), "rt_prof_write_u64", 1, sym("turn_num")],
                            vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_w1s_turn_h2"]]
                        ]
                    ]
                ]
            ]
        ]
    ]], vec![sym("sys-void"), sym("munmap"), sym("line_buf"), 65536], vec![sym("sys-void"), sym("munmap"), sym("turn_buf"), 1048576], vec![sym("sys-void"), sym("munmap"), sym("in_buf"), 65536], vec![
        sym("if"),
        vec![sym("and"), vec![sym("!="), sym("sfile_cstr"), 0], vec![sym(">="), sym("fd"), 0]],
        vec![sym("sys-void"), sym("close"), sym("fd")]
    ]]]]]]]
}

/// Part 5 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 4 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_05() -> Val {
    vec![vec![
        sym("routine"),
        "rt_cli_no_comp_daemon",
        None,
        sym("->"),
        None,
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_bad_call"]],
        vec![sym("ret")]
    ], vec![
        sym("routine"),
        "rt_cli_run_comp_daemon",
        None,
        sym("->"),
        None,
        vec![
            sym("let*"),
            vec![
                vec![sym("etab"), sym("i64"), vec![sym("sym-addr"), "xa_exports_table"]],
                vec![
                    sym("pfx_clo"),
                    sym("val"),
                    vec![
                        sym("call"),
                        "rt_find_export",
                        sym("etab"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1s_dmn_pfx"]], 2], 16]
                    ]
                ],
                vec![
                    sym("comp_clo"),
                    sym("val"),
                    vec![
                        sym("call"),
                        "rt_find_export",
                        sym("etab"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1s_dmn_comp"]], 2], 16]
                    ]
                ]
            ],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym("=="), vec![sym("val->i64"), sym("pfx_clo")], 0],
                    vec![sym("=="), vec![sym("val->i64"), sym("comp_clo")], 0]
                ],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_bad_call"]],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("pfx"), sym("val"), vec![sym("call"), "rt_apply_list", sym("pfx_clo"), vec![None]]]],
                vec![sym("call-void"), "rt_w1s_helper_reap", 100],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("line"), sym("val"), vec![sym("call"), "rt_b_read_line"]]],
                        vec![sym("call-void"), "rt_w1s_helper_reap", 0],
                        vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("line")], 7], vec![sym("break")]],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("lobj"),
                                vec![sym("-"), vec![sym("val->i64"), sym("line")], 2],
                                sym("slen"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("lobj")], 8]
                            ],
                            vec![sym("if"), vec![sym("<="), sym("slen"), 0], vec![sym("continue")]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("lobj"), 16]]],
                                    vec![sym("b0"), sym("i64"), vec![sym("$x5"), sym("lp"), 0]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("b0"), 113], vec![sym("break")]],
                                vec![
                                    sym("$x9"),
                                    vec![sym("is_man"), vec![sym("if"), vec![sym("=="), sym("b0"), 109], 1, 0], sym("p1"), 0],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("p1"), sym("slen")],
                                        vec![
                                            sym("$x9"),
                                            vec![sym("c"), vec![sym("$x5"), sym("lp"), sym("p1")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("=="), sym("c"), 9], vec![sym("=="), sym("c"), 32]],
                                                vec![sym("break")]
                                            ],
                                            vec![sym("$x23"), sym("p1"), 1]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym(">="), sym("p1"), sym("slen")], vec![sym("continue")]],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("p2"), vec![sym("+"), sym("p1"), 1]],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("p2"), sym("slen")],
                                            vec![
                                                sym("$x9"),
                                                vec![sym("c"), vec![sym("$x5"), sym("lp"), sym("p2")]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("=="), sym("c"), 9], vec![sym("=="), sym("c"), 32]],
                                                    vec![sym("break")]
                                                ],
                                                vec![sym("$x23"), sym("p2"), 1]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym(">="), sym("p2"), sym("slen")], vec![sym("continue")]],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("src_path"),
                                                    sym("val"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_b_substring",
                                                        sym("line"),
                                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("p1"), 1], 3]],
                                                        vec![sym("fix-word"), vec![sym("shl"), sym("p2"), 3]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("out_path"),
                                                    sym("val"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_b_substring",
                                                        sym("line"),
                                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("p2"), 1], 3]],
                                                        vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("forms"),
                                                    sym("val"),
                                                    vec![
                                                        sym("$x12"),
                                                        sym("is_man"),
                                                        vec![sym("call"), "rt_cli_aln_manifest_val", sym("src_path")],
                                                        vec![sym("call"), "rt_parse_lisp", vec![sym("call"), "rt_b_read_file", sym("src_path")]]
                                                    ]
                                                ],
                                                vec![sym("a1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("pfx"), vec![None]]],
                                                vec![sym("a2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("forms"), sym("a1")]],
                                                vec![sym("packed"), sym("val"), vec![sym("call"), "rt_apply_list", sym("comp_clo"), sym("a2")]],
                                                vec![sym("_w"), sym("val"), vec![sym("call"), "rt_b_write_elf_raw", sym("out_path"), sym("packed")]]
                                            ],
                                            vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_w1s_ok_pfx"]],
                                            vec![sym("call-void"), "rt_write_cstr", 1, sym("out_path")],
                                            vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_nl"]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1s_hex_decode_chunk",
        vec![vec![sym("hp"), sym("ptr")], vec![sym("nbytes"), sym("i64")], vec![sym("dp"), sym("ptr")]],
        sym("i64"),
        vec![
            sym("let"),
            vec![vec![sym("i"), sym("i64"), 0]],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("nbytes")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("j"),
                        vec![sym("shl"), sym("i"), 1],
                        sym("c0"),
                        vec![sym("$x5"), sym("hp"), sym("j")],
                        sym("c1"),
                        vec![sym("$x5"), sym("hp"), vec![sym("+"), sym("j"), 1]],
                        sym("l0"),
                        vec![sym("or"), sym("c0"), 32],
                        sym("l1"),
                        vec![sym("or"), sym("c1"), 32],
                        sym("h0"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">="), sym("c0"), 48], vec![sym("<="), sym("c0"), 57]],
                            vec![sym("-"), sym("c0"), 48],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("l0"), 97], vec![sym("<="), sym("l0"), 102]],
                                vec![sym("-"), sym("l0"), 87],
                                -1
                            ]
                        ],
                        sym("h1"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">="), sym("c1"), 48], vec![sym("<="), sym("c1"), 57]],
                            vec![sym("-"), sym("c1"), 48],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">="), sym("l1"), 97], vec![sym("<="), sym("l1"), 102]],
                                vec![sym("-"), sym("l1"), 87],
                                -1
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("h0"), 0], vec![sym("<"), sym("h1"), 0]],
                        vec![sym("ret"), 0]
                    ],
                    vec![sym("$x4"), sym("dp"), sym("i"), vec![sym("$x28"), sym("h0"), 4, sym("h1")]],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ],
            vec![sym("ret"), 1]
        ]
    ], vec![
        sym("routine"),
        "rt_cli_write_elf_hex",
        vec![vec![sym("path"), sym("val")], vec![sym("hex_str"), sym("val")]],
        sym("->"),
        None,
        vec![
            sym("$x9"),
            vec![sym("tag"), vec![sym("and"), vec![sym("val->i64"), sym("hex_str")], 7]],
            vec![
                sym("if"),
                vec![sym("=="), sym("tag"), 2],
                vec![
                    sym("$x8"),
                    vec![
                        sym("ho0"),
                        vec![sym("-"), vec![sym("val->i64"), sym("hex_str")], 2],
                        sym("slen"),
                        vec![sym("$x6"), sym("ho0"), 8]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("slen"), 1],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nbytes"), sym("i64"), vec![sym("shr"), sym("slen"), 1]],
                            vec![sym("raw"), sym("val"), vec![sym("call"), "rt_w1s_str_alloc_large", sym("nbytes"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("nbytes"), 0],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("ok"),
                                    vec![
                                        sym("call"),
                                        "rt_w1s_hex_decode_chunk",
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("hex_str")], 2], 16]],
                                        sym("nbytes"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("raw")], 2], 16]]
                                    ]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![sym("=="), sym("ok"), 0],
                                    vec![sym("call-void"), "rt_err_type"],
                                    vec![sym("ret")]
                                ]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_cli_write_cstr_file",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            sym("raw"),
                            493
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tag"), 1],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret")]],
                    vec![
                        sym("$x9"),
                        vec![sym("cur"), vec![sym("val->i64"), sym("hex_str")], sym("tot"), 0],
                        vec![
                            sym("while"),
                            vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                            vec![
                                sym("$x9"),
                                vec![sym("el"), vec![sym("$x6"), sym("cur"), 7]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("el"), 7], 2],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret")]]
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![sym("slen"), vec![sym("$x6"), vec![sym("-"), sym("el"), 2], 8]],
                                    vec![
                                        sym("$x12"),
                                        vec![sym("and"), sym("slen"), 1],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("nb"), vec![sym("shr"), sym("slen"), 1]],
                                        vec![
                                            sym("$x11"),
                                            vec![sym("u>"), sym("nb"), vec![sym("-"), 67108864, sym("tot")]],
                                            vec![sym("call-void"), "rt_err_type"],
                                            vec![sym("ret")]
                                        ],
                                        vec![sym("$x23"), sym("tot"), sym("nb")]
                                    ]
                                ],
                                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 15]]
                            ]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), sym("cur"), 7],
                            vec![sym("call-void"), "rt_err_type"],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("raw"), sym("val"), vec![sym("call"), "rt_w1s_str_alloc_large", sym("tot"), 0]],
                                vec![
                                    sym("$x2"),
                                    sym("dp0"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("raw")], 2], 16],
                                    sym("off"),
                                    0,
                                    sym("p"),
                                    vec![sym("val->i64"), sym("hex_str")]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), vec![sym("and"), sym("p"), 7], 1],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("el"),
                                        vec![sym("$x6"), sym("p"), 7],
                                        sym("sobj"),
                                        vec![sym("-"), sym("el"), 2],
                                        sym("nb"),
                                        vec![sym("shr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sobj")], 8], 1]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("nb"), 0],
                                        vec![
                                            sym("$x9"),
                                            vec![
                                                sym("ok"),
                                                vec![
                                                    sym("call"),
                                                    "rt_w1s_hex_decode_chunk",
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("sobj"), 16]],
                                                    sym("nb"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("dp0"), sym("off")]]
                                                ]
                                            ],
                                            vec![
                                                sym("$x11"),
                                                vec![sym("=="), sym("ok"), 0],
                                                vec![sym("call-void"), "rt_err_type"],
                                                vec![sym("ret")]
                                            ],
                                            vec![sym("$x23"), sym("off"), sym("nb")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("p"), vec![sym("$x6"), sym("p"), 15]]
                                ]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_cli_write_cstr_file",
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                                sym("raw"),
                                493
                            ],
                            vec![sym("ret")]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1s_env_flag1",
        vec![vec![sym("pfx"), sym("val")], vec![sym("plen"), sym("i64")]],
        sym("i64"),
        vec![
            sym("$x9"),
            vec![
                sym("envp"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0],
                sym("idx"),
                0
            ],
            vec![sym("if"), vec![sym("=="), sym("envp"), 0], vec![sym("ret"), 0]],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("ent"),
                            sym("i64"),
                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("envp")], sym("idx"), 8, 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("ent"), 0], vec![sym("break")]],
                    vec![
                        sym("$x12"),
                        vec![sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), sym("pfx"), sym("plen")],
                        vec![sym("ret"), 1]
                    ],
                    vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]]
                ]
            ],
            vec![sym("ret"), 0]
        ]
    ]]
}

/// Part 6 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 5 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_06() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1s_helper_spawn",
            vec![vec![sym("$x7"), sym("kind"), sym("start"), sym("end")]],
            sym("i64"),
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("kind"), 1], vec![sym("u>="), sym("start"), sym("end")]],
                        vec![sym("ret"), -1]
                    ],
                    vec![sym("call-void"), "rt_w1s_helper_reap", 0],
                    vec![
                        sym("$x9"),
                        vec![sym("m"), vec![sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![sym("ret"), -1]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("stk"),
                                vec![sym("and"), vec![sym("+"), sym("m"), 65535], -65536],
                                sym("tail"),
                                vec![sym("-"), vec![sym("+"), sym("m"), 131072], vec![sym("+"), sym("stk"), 65536]],
                                sym("sp"),
                                vec![sym("+"), sym("stk"), 65464]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("stk"), sym("m")],
                                vec![sym("sys-void"), sym("munmap"), sym("m"), vec![sym("-"), sym("stk"), sym("m")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("tail"), 0],
                                vec![sym("sys-void"), sym("munmap"), vec![sym("+"), sym("stk"), 65536], sym("tail")]
                            ],
                            vec![
                                sym("impl"),
                                vec![sym("aarch64"), vec![sym("set!"), sym("sp"), vec![sym("+"), sym("stk"), 65472]]]
                            ],
                            vec![
                                sym("$x3"),
                                vec![sym("i64->ptr"), sym("sp")],
                                0,
                                vec![sym("sys"), sym("getpid")],
                                8,
                                sym("kind"),
                                16,
                                sym("start"),
                                24,
                                sym("end")
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("pid"), vec![sym("call"), "rt_w1s_helper_fork", sym("sp")]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("pid"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("stk"), 65536]
                                ],
                                vec![sym("ret"), sym("pid")]
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_helper_fork",
            vec![vec![sym("sp"), sym("i64")]],
            sym("i64"),
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("$x9"),
                        vec![sym("pid"), vec![sym("sys"), sym("clone"), 256, sym("sp"), 0, 0, 0]],
                        vec![sym("$x16"), vec![sym("=="), sym("pid"), 0], "rt_w1s_helper_main"],
                        vec![sym("ret"), sym("pid")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), -1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_helper_reap",
            vec![vec![sym("wait_ms"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]],
                            vec![sym("$x2"), sym("n"), 0, sym("waited"), 0]
                        ],
                        vec![sym("$x3"), sym("ts"), 0, 0, 8, 1000000],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("n"), 64],
                            vec![
                                sym("$x9"),
                                vec![sym("rc"), vec![sym("sys"), sym("wait4"), -1, 0, 2147483649, 0]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("rc"), 0],
                                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("!="), sym("rc"), 0], vec![sym(">="), sym("waited"), sym("wait_ms")]],
                                            vec![sym("break")]
                                        ],
                                        vec![sym("sys-void"), sym("nanosleep"), vec![sym("ptr->i64"), sym("ts")], 0],
                                        vec![sym("set!"), sym("waited"), vec![sym("+"), sym("waited"), 1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_helper_exit",
            vec![vec![sym("stk"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![sym("sys-void"), sym("munmap"), sym("stk"), 65536],
                    vec![sym("sys-void"), sym("exit"), 0],
                    vec![sym("ret"), 0]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_helper_fault",
            vec![vec![sym("$x7"), sym("sig"), sym("info"), sym("uc")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("let"),
                        vec![vec![sym("pad"), sym("ptr"), vec![sym("alloca"), 16]]],
                        vec![sym("store"), sym("i64"), sym("pad"), 0, sym("sig")],
                        vec![sym("tailcall"), "rt_w1s_helper_exit", vec![sym("and"), vec![sym("fp-get")], -65536]]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ]
    ]
}

/// Part 7 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 4 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_07() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1s_helper_main",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]],
                            vec![sym("sa"), sym("ptr"), vec![sym("alloca"), 32]],
                            vec![sym("$x2"), sym("mb"), vec![sym("+"), vec![sym("fp-get")], 8], sym("sig"), 1]
                        ],
                        vec![
                            sym("impl"),
                            vec![sym("aarch64"), vec![sym("set!"), sym("mb"), vec![sym("+"), vec![sym("fp-get")], 16]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("sys"), sym("close_range"), 0, 4294967295, 0], 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("fd"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), sym("fd"), 1024],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("$x23"), sym("fd"), 1]
                                ]
                            ]
                        ],
                        vec![sym("$x3"), sym("sa"), 0, 1, 8, 0, 16, 0, 24, 0],
                        vec![
                            sym("while"),
                            vec![sym("<="), sym("sig"), 31],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("sig"), 7],
                                    vec![sym("!="), sym("sig"), 9],
                                    vec![sym("!="), sym("sig"), 11],
                                    vec![sym("!="), sym("sig"), 19]
                                ],
                                vec![sym("sys-void"), sym("rt_sigaction"), sym("sig"), vec![sym("ptr->i64"), sym("sa")], 0, 8]
                            ],
                            vec![sym("set!"), sym("sig"), vec![sym("+"), sym("sig"), 1]]
                        ],
                        vec![
                            sym("$x3"),
                            sym("sa"),
                            0,
                            vec![sym("sym-addr"), "rt_w1s_helper_fault"],
                            8,
                            67108864,
                            16,
                            vec![sym("sym-addr"), "rt_w1s_helper_fault"]
                        ],
                        vec![sym("sys-void"), sym("rt_sigaction"), 11, vec![sym("ptr->i64"), sym("sa")], 0, 8],
                        vec![sym("sys-void"), sym("rt_sigaction"), 7, vec![sym("ptr->i64"), sym("sa")], 0, 8],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ppid"),
                                vec![sym("$x6"), sym("mb"), 0],
                                sym("kind"),
                                vec![sym("$x6"), sym("mb"), 8],
                                sym("p"),
                                vec![sym("$x6"), sym("mb"), 16],
                                sym("end"),
                                vec![sym("$x6"), sym("mb"), 24],
                                sym("n"),
                                0
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("kind"), 1],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("old0"), sym("i64")], vec![sym("ok0"), sym("b1")]],
                                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0, 0, 0],
                                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                                ],
                                vec![sym("set!"), sym("p"), vec![sym("+"), vec![sym("and"), sym("p"), -4096], 4096]],
                                vec![
                                    sym("while"),
                                    vec![sym("u<"), sym("p"), sym("end")],
                                    vec![
                                        sym("$x13"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_base"]],
                                            0
                                        ],
                                        vec![sym("break")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), vec![sym("and"), sym("p"), 1048575], 0],
                                            vec![sym("!="), vec![sym("sys"), sym("getppid")], sym("ppid")]
                                        ],
                                        vec![sym("break")]
                                    ],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0, 0, 0],
                                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                                    ],
                                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 4096]]
                                ]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("kind"), 2],
                                vec![sym("$x3"), sym("ts"), 0, 0, 8, 100000],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<"), sym("n"), 20000],
                                        vec![sym("=="), vec![sym("sys"), sym("getppid")], sym("ppid")]
                                    ],
                                    vec![sym("sys-void"), sym("nanosleep"), vec![sym("ptr->i64"), sym("ts")], 0],
                                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                                ],
                                vec![sym("store"), sym("i64"), sym("ts"), 8, 2000000],
                                vec![sym("sys-void"), sym("nanosleep"), vec![sym("ptr->i64"), sym("ts")], 0]
                            ],
                            vec![sym("tailcall"), "rt_w1s_helper_exit", vec![sym("and"), sym("mb"), -65536]]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_init_code_span",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("span"),
                    vec![
                        sym("-"),
                        vec![sym("sym-addr"), "rt_static_roots_start"],
                        vec![sym("sym-addr"), "xa_init_program"]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("u>="), sym("span"), 2097152], vec![sym("u<"), sym("span"), 268435456]],
                        sym("span"),
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_prefault_init",
            vec![vec![sym("$x7"), sym("base"), sym("sz")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![
                    sym("span"),
                    vec![sym("call"), "rt_w1s_init_code_span"],
                    sym("re"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_end"]], 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("span"), 0],
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_base"]],
                                0
                            ],
                            sym("base")
                        ],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                            0
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("call"), "rt_w1s_env_flag1", vec![sym("data"), "rt_d_w1s_env_noprefault"], 18],
                        0
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 176]],
                    0,
                    1
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("start"),
                        vec![sym("+"), sym("base"), 524288],
                        sym("end0"),
                        vec![
                            sym("+"),
                            sym("base"),
                            vec![
                                sym("$x40"),
                                sym("span"),
                                vec![sym("shr"), sym("span"), 1],
                                vec![sym("call"), "rt_w1s_nursery_soft0", sym("sz")]
                            ]
                        ],
                        sym("end1"),
                        vec![sym("if"), vec![sym("u<"), sym("end0"), sym("re")], sym("end0"), sym("re")],
                        sym("end"),
                        vec![
                            sym("if"),
                            vec![sym("u<"), vec![sym("+"), sym("start"), 67108864], sym("end1")],
                            vec![sym("+"), sym("start"), 67108864],
                            sym("end1")
                        ]
                    ],
                    vec![sym("if"), vec![sym("u>="), sym("start"), sym("end")], vec![sym("ret")]],
                    vec![
                        sym("$x9"),
                        vec![sym("_pid"), vec![sym("call"), "rt_w1s_helper_spawn", 1, sym("start"), sym("end")]],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_prefault_nursery",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("u<"), vec![sym("tc-load"), sym("gc-bytes-alloc")], 4194304],
                    vec![sym("!="), vec![sym("call"), "rt_w1s_init_code_span"], 0],
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                        0
                    ],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 0]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_w1s_env_flag1", vec![sym("data"), "rt_d_w1s_env_noprefault"], 18],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 176]],
                0,
                1
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("start"),
                    vec![sym("+"), vec![sym("tc-load"), sym("nursery-start")], 262144],
                    sym("ne"),
                    vec![sym("tc-load"), sym("nursery-end")],
                    sym("end"),
                    vec![
                        sym("if"),
                        vec![sym("u<"), vec![sym("+"), sym("start"), 67108864], sym("ne")],
                        vec![sym("+"), sym("start"), 67108864],
                        sym("ne")
                    ],
                    sym("_pid"),
                    vec![sym("call"), "rt_w1s_helper_spawn", 1, sym("start"), sym("end")]
                ],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// Part 8 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: 3 routines.
// local
fn xa_air_rt_w1s_cli_routines_part_08() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1s_compile_run_p",
            None,
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("argc"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argc"]], 0],
                    sym("argv"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]], 0],
                    sym("i"),
                    1
                ],
                vec![sym("$x13"), sym("argv"), vec![sym("ret"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("$x9"),
                        vec![sym("a"), vec![sym("$x6"), vec![sym("+"), sym("argv"), vec![sym("shl"), sym("i"), 3]], 0]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("!="),
                                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("a"), vec![sym("data"), "rt_d_w1s_fl_outelf"]],
                                    0
                                ],
                                vec![
                                    sym("!="),
                                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("a"), vec![sym("data"), "rt_d_w1s_fl_outhex"]],
                                    0
                                ]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_exit_detach",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                        0
                    ],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 0]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("ns"),
                    vec![sym("tc-load"), sym("nursery-start")],
                    sym("cur"),
                    vec![sym("hp-get")],
                    sym("used"),
                    vec![
                        sym("+"),
                        vec![sym("tc-load"), sym("gc-bytes-alloc")],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>"), sym("cur"), sym("ns")]],
                            vec![sym("-"), sym("cur"), sym("ns")],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("u<"), sym("used"), 4194304],
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                0
                            ],
                            0
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("$x12"),
                vec![sym("call"), "rt_w1s_env_flag1", vec![sym("data"), "rt_d_w1s_env_syncexit"], 16],
                vec![sym("ret")]
            ],
            vec![
                sym("$x9"),
                vec![sym("_pid"), vec![sym("call"), "rt_w1s_helper_spawn", 2, 0, 0]],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_write_all_chk",
            vec![vec![sym("$x7"), sym("fd"), sym("buf"), sym("n"), sym("chk")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x13"),
                sym("chk"),
                vec![sym("tailcall"), "rt_write_all", sym("fd"), sym("buf"), sym("n")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("off"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("n")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("write"),
                                    sym("fd"),
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), -4],
                            vec![sym("continue")],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("rc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_io"]]
                                ],
                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_write_cstr_chk",
            vec![vec![sym("fd"), sym("i64")], vec![sym("s"), sym("val")], vec![sym("chk"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x8"),
                vec![
                    sym("obj"),
                    vec![sym("-"), vec![sym("val->i64"), sym("s")], 2],
                    sym("slen"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]
                ],
                vec![
                    sym("tailcall"),
                    "rt_cli_write_all_chk",
                    sym("fd"),
                    vec![sym("+"), sym("obj"), 16],
                    sym("slen"),
                    sym("chk")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_write_cstr_file",
            vec![vec![sym("path_cstr"), sym("i64")], vec![sym("s"), sym("val")], vec![sym("mode"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x9"),
                vec![sym("fd"), vec![sym("sys"), sym("openat"), -100, sym("path_cstr"), 524865, sym("mode")]],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("fd"), 0],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_io"]]
                ],
                vec![sym("call-void"), "rt_cli_write_cstr_chk", sym("fd"), sym("s"), 1],
                vec![sym("sys-void"), sym("fchmod"), sym("fd"), sym("mode")],
                vec![sym("sys-void"), sym("close"), sym("fd")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_emit_result",
            vec![
                vec![sym("res"), sym("val")],
                vec![sym("$x7"), sym("raw_flag"), sym("out_cstr"), sym("outelf_cstr"), sym("outelfhex_cstr")]
            ],
            sym("->"),
            None,
            vec![
                sym("$x12"),
                sym("outelf_cstr"),
                vec![
                    sym("$x9"),
                    vec![sym("tg"), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tg"), 1],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("path"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("outelf_cstr")]],
                                vec![sym("_w"), sym("val"), vec![sym("call"), "rt_b_write_elf_raw", sym("path"), sym("res")]]
                            ],
                            vec![sym("call-void"), "rt_w1s_exit_detach"],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tg"), 2],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_cli_write_cstr_file", sym("outelf_cstr"), sym("res"), 493],
                                vec![sym("call-void"), "rt_w1s_exit_detach"],
                                vec![sym("ret")]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x12"),
                sym("outelfhex_cstr"),
                vec![
                    sym("let"),
                    vec![vec![sym("path"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("outelfhex_cstr")]]],
                    vec![sym("call-void"), "rt_cli_write_elf_hex", sym("path"), sym("res")],
                    vec![sym("call-void"), "rt_w1s_exit_detach"],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("$x12"),
                sym("out_cstr"),
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("s"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("raw_flag"), 2],
                                vec![sym("call"), "rt_b_format_program", sym("res")],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("raw_flag"), 0],
                                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7], 2]
                                    ],
                                    sym("res"),
                                    vec![sym("call"), "rt_b_format_sexp", sym("res")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_cli_write_cstr_file", sym("out_cstr"), sym("s"), 420],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("raw_flag"), 2],
                vec![
                    sym("let"),
                    vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_b_format_program", sym("res")]]],
                    vec![sym("call-void"), "rt_write_cstr", 1, sym("s")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("raw_flag"), 0],
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7], 2]
                    ],
                    vec![sym("call-void"), "rt_write_cstr", 1, sym("res")],
                    vec![
                        sym("let"),
                        vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("res")]]],
                        vec![sym("call-void"), "rt_write_cstr", 1, sym("s")],
                        vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_nl"]]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 11 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: compact no-pair CLI result emitter.
// local
fn xa_air_rt_w1s_cli_routines_part_11() -> Val {
    vec![vec![sym("routine"), "rt_cli_emit_result_nopair", vec![
        vec![sym("res"), sym("val")],
        vec![sym("$x7"), sym("raw_flag"), sym("out_cstr"), sym("outelf_cstr"), sym("outelfhex_cstr")]
    ], sym("->"), None, vec![
        sym("$x8"),
        vec![sym("w"), vec![sym("val->i64"), sym("res")], sym("tg"), vec![sym("and"), sym("w"), 7]],
        vec![
            sym("$x12"),
            sym("outelf_cstr"),
            vec![
                sym("progn"),
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tg"), 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                ],
                vec![sym("call-void"), "rt_cli_write_cstr_file", sym("outelf_cstr"), sym("res"), 493],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("$x12"),
            sym("outelfhex_cstr"),
            vec![
                sym("progn"),
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tg"), 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret")]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("p"),
                        vec![sym("+"), vec![sym("-"), sym("w"), 2], 16],
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8],
                        sym("vi"),
                        0,
                        sym("bad"),
                        vec![sym("and"), sym("n"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("and"), vec![sym("=="), sym("bad"), 0], vec![sym("<"), sym("vi"), sym("n")]],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("c"),
                                vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], sym("vi")],
                                sym("lc"),
                                vec![sym("or"), sym("c"), 32]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>"), vec![sym("-"), sym("c"), 48], 9],
                                    vec![sym("u>"), vec![sym("-"), sym("lc"), 97], 5]
                                ],
                                vec![sym("set!"), sym("bad"), 1]
                            ]
                        ],
                        vec![sym("set!"), sym("vi"), vec![sym("+"), sym("vi"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("bad"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("fd"), vec![sym("sys"), sym("openat"), -100, sym("outelfhex_cstr"), 524865, 493]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("fd"), 0],
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_io"]]
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("b_i"),
                                vec![sym("ptr->i64"), vec![sym("alloca"), 4096]],
                                sym("i"),
                                0,
                                sym("hi"),
                                0,
                                sym("blen"),
                                0
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("n")],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("c"),
                                        vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], sym("i")],
                                        sym("v"),
                                        vec![
                                            sym("if"),
                                            vec![sym("<="), sym("c"), 57],
                                            vec![sym("-"), sym("c"), 48],
                                            vec![sym("-"), vec![sym("or"), sym("c"), 32], 87]
                                        ]
                                    ],
                                    vec![
                                        sym("$x13"),
                                        vec![sym("and"), sym("i"), 1],
                                        vec![sym("set!"), sym("hi"), vec![sym("shl"), sym("v"), 4]],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("$x4"),
                                                vec![sym("i64->ptr"), sym("b_i")],
                                                sym("blen"),
                                                vec![sym("or"), sym("hi"), sym("v")]
                                            ],
                                            vec![sym("$x23"), sym("blen"), 1],
                                            vec![
                                                sym("$x11"),
                                                vec![sym("=="), sym("blen"), 4096],
                                                vec![sym("call-void"), "rt_cli_write_all_chk", sym("fd"), sym("b_i"), 4096, 1],
                                                vec![sym("set!"), sym("blen"), 0]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("blen"), 0],
                                vec![sym("call-void"), "rt_cli_write_all_chk", sym("fd"), sym("b_i"), sym("blen"), 1]
                            ]
                        ],
                        vec![sym("sys-void"), sym("fchmod"), sym("fd"), 493],
                        vec![sym("sys-void"), sym("close"), sym("fd")],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("out_cstr"),
            vec![
                sym("progn"),
                vec![
                    sym("$x11"),
                    vec![sym("and"), vec![sym("=="), sym("raw_flag"), 2], vec![sym("!="), sym("w"), 7]],
                    vec![sym("call-void"), "rt_err_pair"],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("s"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("raw_flag"), 2],
                                vec![sym("data"), "rt_d_empty"],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("raw_flag"), 0], vec![sym("=="), sym("tg"), 2]],
                                    sym("res"),
                                    vec![sym("call"), "rt_b_format_sexp", sym("res")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_cli_write_cstr_file", sym("out_cstr"), sym("s"), 420],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("raw_flag"), 2],
            vec![
                sym("$x11"),
                vec![sym("!="), sym("w"), 7],
                vec![sym("call-void"), "rt_err_pair"],
                vec![sym("ret")]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), sym("raw_flag"), 0], vec![sym("=="), sym("tg"), 2]],
                vec![sym("call-void"), "rt_write_cstr", 1, sym("res")],
                vec![
                    sym("let"),
                    vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("res")]]],
                    vec![sym("call-void"), "rt_write_cstr", 1, sym("s")],
                    vec![sym("call-void"), "rt_write_cstr", 1, vec![sym("data"), "rt_d_nl"]]
                ]
            ]
        ]
    ]]]
}

/// Part 9 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: zero-arity CLI `--args` parsers.
// local
fn xa_air_rt_w1s_cli_routines_part_09() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_cli_parse_zero_buf",
            vec![vec![sym("$x7"), sym("p"), sym("n")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("i"), 0, sym("st"), 0, sym("depth"), 0, sym("ne"), 0],
                vec![
                    sym("while"),
                    vec![sym("and"), vec![sym("<"), sym("i"), sym("n")], vec![sym("!="), sym("st"), 3]],
                    vec![
                        sym("$x9"),
                        vec![sym("c"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], sym("i")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("c"), 59],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<"), sym("i"), sym("n")],
                                        vec![sym("!="), vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], sym("i")], 10]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("i"), sym("n")],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("c"), 32],
                                    vec![sym("=="), sym("c"), 9],
                                    vec![sym("=="), sym("c"), 10],
                                    vec![sym("=="), sym("c"), 13]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("st"), 2],
                                    vec![sym("set!"), sym("st"), 3],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("st"), 1],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("c"), 41],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("depth"), vec![sym("-"), sym("depth"), 1]],
                                                    vec![sym("$x15"), vec![sym("=="), sym("depth"), 0], sym("st"), 2]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("ne"), 1],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("c"), 40],
                                                        vec![sym("set!"), sym("depth"), vec![sym("+"), sym("depth"), 1]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("c"), 40],
                                            vec![
                                                sym("progn"),
                                                vec![sym("$x10"), sym("st"), 1, sym("depth"), 1],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<="), vec![sym("+"), sym("i"), 3], sym("n")],
                                                    vec![sym("=="), vec![sym("or"), sym("c"), 32], 110],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("or"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], vec![sym("+"), sym("i"), 1]], 32],
                                                        105
                                                    ],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("or"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], vec![sym("+"), sym("i"), 2]], 32],
                                                        108
                                                    ]
                                                ],
                                                vec![sym("progn"), vec![sym("set!"), sym("st"), 2], vec![sym("$x23"), sym("i"), 3]],
                                                vec![sym("set!"), sym("st"), 3]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("st"), 0], vec![sym("!="), sym("st"), 2]],
                    vec![sym("call-void"), "rt_err_arity"],
                    vec![
                        sym("$x12"),
                        sym("ne"),
                        vec![
                            sym("$x8"),
                            vec![
                                sym("argc"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argc"]], 0],
                                sym("argv"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]], 0],
                                sym("k"),
                                1
                            ],
                            vec![
                                sym("while"),
                                vec![sym("and"), vec![sym("!="), sym("argv"), 0], vec![sym("<"), sym("k"), sym("argc")]],
                                vec![
                                    sym("$x12"),
                                    vec![
                                        sym("call"),
                                        "rt_cli_cstr_eq_str",
                                        vec![sym("$x6"), vec![sym("+"), sym("argv"), vec![sym("shl"), sym("k"), 3]], 0],
                                        vec![sym("data"), "rt_d_w1s_fl_call"]
                                    ],
                                    vec![sym("call-void"), "rt_err_arity"]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_parse_zero_args",
            vec![vec![sym("x"), sym("val")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("w"),
                    vec![sym("val->i64"), sym("x")],
                    sym("p"),
                    vec![sym("+"), vec![sym("-"), sym("w"), 2], 16],
                    sym("n"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8]
                ],
                vec![sym("tailcall"), "rt_cli_parse_zero_buf", sym("p"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_parse_zero_args_cstr",
            vec![vec![sym("x"), sym("val")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("p"), vec![sym("val->i64"), sym("x")], sym("n"), 0],
                vec![
                    sym("while"),
                    vec![
                        sym("!="),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], sym("n")]
                        ],
                        0
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                ],
                vec![sym("tailcall"), "rt_cli_parse_zero_buf", sym("p"), sym("n")]
            ]
        ]
    ]
}

/// Part 10 of the xa-air-rt-w1s-cli-routines Alien-S routine bundle: compact scalar CLI result emitters.
// local
fn xa_air_rt_w1s_cli_routines_part_10() -> Val {
    vec![vec![
        sym("routine"),
        "rt_cli_emit_qstr",
        vec![vec![sym("fd"), sym("i64")], vec![sym("s"), sym("val")], vec![sym("chk"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("$x8"),
            vec![
                sym("w"),
                vec![sym("val->i64"), sym("s")],
                sym("p"),
                vec![sym("+"), vec![sym("-"), sym("w"), 2], 16],
                sym("n"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8],
                sym("i"),
                0,
                sym("b_i"),
                vec![sym("ptr->i64"), vec![sym("alloca"), 2]]
            ],
            vec![
                sym("call-void"),
                "rt_cli_write_cstr_chk",
                sym("fd"),
                vec![sym("data"), "rt_d_quote"],
                sym("chk")
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![
                    sym("$x9"),
                    vec![sym("c"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], sym("i")], sym("k"), 1],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("c"), 34],
                            vec![sym("=="), sym("c"), 92],
                            vec![sym("=="), sym("c"), 10],
                            vec![sym("=="), sym("c"), 9],
                            vec![sym("=="), sym("c"), 13]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), sym("b_i")],
                            0,
                            vec![sym("trunc"), sym("i8"), 92]
                        ],
                        vec![
                            sym("$x10"),
                            sym("c"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("c"), 10],
                                110,
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("c"), 9],
                                    116,
                                    vec![sym("if"), vec![sym("=="), sym("c"), 13], 114, sym("c")]
                                ]
                            ],
                            sym("k"),
                            2
                        ]
                    ],
                    vec![sym("$x4"), vec![sym("i64->ptr"), sym("b_i")], vec![sym("-"), sym("k"), 1], sym("c")],
                    vec![sym("call-void"), "rt_cli_write_all_chk", sym("fd"), sym("b_i"), sym("k"), sym("chk")]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![
                sym("call-void"),
                "rt_cli_write_cstr_chk",
                sym("fd"),
                vec![sym("data"), "rt_d_quote"],
                sym("chk")
            ]
        ]
    ], vec![sym("routine"), "rt_cli_emit_result_scalar", vec![
        vec![sym("res"), sym("val")],
        vec![sym("$x7"), sym("raw_flag"), sym("out_cstr"), sym("outelf_cstr"), sym("outelfhex_cstr")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![
        vec![
            sym("$x2"),
            sym("w"),
            vec![sym("val->i64"), sym("res")],
            sym("tg"),
            vec![sym("and"), sym("w"), 7]
        ],
        vec![
            sym("is_elf"),
            sym("b1"),
            vec![sym("or"), vec![sym("!="), sym("outelf_cstr"), 0], vec![sym("!="), sym("outelfhex_cstr"), 0]]
        ],
        vec![
            sym("$x2"),
            sym("path"),
            vec![
                sym("$x12"),
                sym("outelf_cstr"),
                sym("outelf_cstr"),
                vec![sym("$x12"), sym("outelfhex_cstr"), sym("outelfhex_cstr"), sym("out_cstr")]
            ],
            sym("chk"),
            vec![sym("$x12"), sym("path"), 1, 0]
        ]
    ], vec![
        sym("if"),
        sym("is_elf"),
        vec![
            sym("progn"),
            vec![
                sym("$x11"),
                vec![sym("!="), sym("tg"), 2],
                vec![
                    sym("$x12"),
                    sym("outelf_cstr"),
                    vec![sym("call-void"), "rt_err_type"],
                    vec![sym("call-void"), "rt_err_not_str"]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("=="), sym("outelf_cstr"), 0], vec![sym("!="), sym("outelfhex_cstr"), 0]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("p"),
                        vec![sym("+"), vec![sym("-"), sym("w"), 2], 16],
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8],
                        sym("vi"),
                        0,
                        sym("bad"),
                        vec![sym("and"), sym("n"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("and"), vec![sym("=="), sym("bad"), 0], vec![sym("<"), sym("vi"), sym("n")]],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("c"),
                                vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], sym("vi")],
                                sym("lc"),
                                vec![sym("or"), sym("c"), 32]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>"), vec![sym("-"), sym("c"), 48], 9],
                                    vec![sym("u>"), vec![sym("-"), sym("lc"), 97], 5]
                                ],
                                vec![sym("set!"), sym("bad"), 1]
                            ]
                        ],
                        vec![sym("set!"), sym("vi"), vec![sym("+"), sym("vi"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("bad"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("raw_flag"), 2],
            vec![
                sym("$x11"),
                vec![sym("!="), sym("w"), 7],
                vec![sym("call-void"), "rt_err_pair"],
                vec![sym("ret")]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("tg"), 0],
                    vec![sym("!="), sym("w"), 7],
                    vec![sym("!="), sym("tg"), 3],
                    vec![sym("!="), sym("tg"), 2]
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
            ]
        ]
    ], vec![
        sym("$x9"),
        vec![
            sym("fd"),
            vec![
                sym("$x12"),
                sym("path"),
                vec![sym("sys"), sym("openat"), -100, sym("path"), 524865, vec![sym("if"), sym("is_elf"), 493, 420]],
                1
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("fd"), 0],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_io"]]
        ],
        vec![
            sym("$x12"),
            sym("outelf_cstr"),
            vec![sym("call-void"), "rt_cli_write_cstr_chk", sym("fd"), sym("res"), sym("chk")],
            vec![
                sym("$x12"),
                sym("outelfhex_cstr"),
                vec![
                    sym("$x8"),
                    vec![
                        sym("p"),
                        vec![sym("+"), vec![sym("-"), sym("w"), 2], 16],
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8],
                        sym("b_i"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 4096]],
                        sym("i"),
                        0,
                        sym("hi"),
                        0,
                        sym("blen"),
                        0
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("c"),
                                vec![sym("$x5"), vec![sym("i64->ptr"), sym("p")], sym("i")],
                                sym("v"),
                                vec![
                                    sym("if"),
                                    vec![sym("<="), sym("c"), 57],
                                    vec![sym("-"), sym("c"), 48],
                                    vec![sym("-"), vec![sym("or"), sym("c"), 32], 87]
                                ]
                            ],
                            vec![
                                sym("$x13"),
                                vec![sym("and"), sym("i"), 1],
                                vec![sym("set!"), sym("hi"), vec![sym("shl"), sym("v"), 4]],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("$x4"),
                                        vec![sym("i64->ptr"), sym("b_i")],
                                        sym("blen"),
                                        vec![sym("or"), sym("hi"), sym("v")]
                                    ],
                                    vec![sym("$x23"), sym("blen"), 1],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("=="), sym("blen"), 4096],
                                        vec![sym("call-void"), "rt_cli_write_all_chk", sym("fd"), sym("b_i"), 4096, sym("chk")],
                                        vec![sym("set!"), sym("blen"), 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("blen"), 0],
                        vec![sym("call-void"), "rt_cli_write_all_chk", sym("fd"), sym("b_i"), sym("blen"), sym("chk")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nl"), sym("b1"), vec![sym("=="), sym("out_cstr"), 0]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("raw_flag"), 2],
                        vec![sym("set!"), sym("nl"), vec![sym("=="), 0, 1]],
                        vec![
                            sym("$x13"),
                            sym("tg"),
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("v0"), sym("i64"), vec![sym("sar"), sym("w"), 3]],
                                    vec![sym("neg"), sym("b1"), vec![sym("<"), sym("v0"), 0]],
                                    vec![
                                        sym("$x2"),
                                        sym("v"),
                                        vec![sym("if"), sym("neg"), vec![sym("-"), 0, sym("v0")], sym("v0")],
                                        sym("db"),
                                        vec![sym("ptr->i64"), vec![sym("alloca"), 24]],
                                        sym("pos"),
                                        24
                                    ]
                                ],
                                vec![
                                    sym("$x13"),
                                    sym("v"),
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("pos"), 23],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("db")],
                                            23,
                                            vec![sym("trunc"), sym("i8"), 48]
                                        ]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("v"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("q"), sym("i64"), vec![sym("udiv"), sym("v"), 10]]],
                                            vec![sym("set!"), sym("pos"), vec![sym("-"), sym("pos"), 1]],
                                            vec![
                                                sym("$x4"),
                                                vec![sym("i64->ptr"), sym("db")],
                                                sym("pos"),
                                                vec![sym("+"), vec![sym("-"), sym("v"), vec![sym("*"), sym("q"), 10]], 48]
                                            ],
                                            vec![sym("set!"), sym("v"), sym("q")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x11"),
                                    sym("neg"),
                                    vec![sym("set!"), sym("pos"), vec![sym("-"), sym("pos"), 1]],
                                    vec![sym("$x4"), vec![sym("i64->ptr"), sym("db")], sym("pos"), 45]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_cli_write_all_chk",
                                    sym("fd"),
                                    vec![sym("+"), sym("db"), sym("pos")],
                                    vec![sym("-"), 24, sym("pos")],
                                    sym("chk")
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("w"), 7],
                                vec![
                                    sym("call-void"),
                                    "rt_cli_write_cstr_chk",
                                    sym("fd"),
                                    vec![sym("data"), "rt_d_nil"],
                                    sym("chk")
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tg"), 3],
                                    vec![sym("call-void"), "rt_cli_write_cstr_chk", sym("fd"), vec![sym("data"), "rt_d_t"], sym("chk")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("raw_flag"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_cli_write_cstr_chk", sym("fd"), sym("res"), sym("chk")],
                                            vec![sym("set!"), sym("nl"), vec![sym("=="), 0, 1]]
                                        ],
                                        vec![sym("call-void"), "rt_cli_emit_qstr", sym("fd"), sym("res"), sym("chk")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        sym("nl"),
                        vec![sym("call-void"), "rt_cli_write_cstr_chk", sym("fd"), vec![sym("data"), "rt_d_nl"], sym("chk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("path"),
            vec![
                sym("progn"),
                vec![sym("sys-void"), sym("fchmod"), sym("fd"), vec![sym("if"), sym("is_elf"), 493, 420]],
                vec![sym("sys-void"), sym("close"), sym("fd")]
            ]
        ]
    ]]]]
}

/// Raw compacted cli-routines bundle.
// local
fn xa_air_rt_w1s_cli_raw() -> Val {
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
    )
}

/// Assembles the cli-routines Alien-S v2 routine bundle (eagerly expanded).
pub fn xa_air_rt_w1s_cli_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w1s_cli_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Expose the OS CSPRNG to scripts without relying on a device path or a subprocess.
pub fn xa_air_rt_w1s_entropy_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_sys_random_bytes",
            vec![vec![sym("nv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), vec![sym("call"), "rt_val_to_raw_i64", sym("nv")]]],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("n"), 256],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 256]]],
                        vec![sym("off"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("off"), sym("n")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("got"),
                                    sym("i64"),
                                    vec![
                                        sym("sys"),
                                        sym("getrandom"),
                                        vec![sym("+"), sym("buf"), sym("off")],
                                        vec![sym("-"), sym("n"), sym("off")],
                                        0
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("got"), -4], vec![sym("continue")]],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("got"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("got")]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]
                ]
            ]
        ]
    ]
}

/// Public export concatenating all Wave 1 System Alien-S v2 routine groups for AIR runtime assembly.
pub fn xa_air_rt_w1s_routines() -> Val {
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
    )
}

/// Lazy Wave 1 System routines keeping compacted HOF, GC arena, OS I/O, Unix, proc, and CLI bodies unexpanded until reachable.
pub fn xa_air_rt_w1s_routines_lazy() -> Val {
    append(
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1s_hof_raw(), sym("w2p"), None, None),
        xa_air_rt_w1s_gc_arena_routines_lazy(),
        xa_air_rt_w1s_os_io_routines_lazy(),
        xa_air_rt_w1s_entropy_routines(),
        xa_air_rt_w1s_unix_routines_lazy(),
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1s_proc_raw(), sym("w2p"), None, None),
        xa_air_rt_w1s_lisp_io_routines(),
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1s_cli_raw(), sym("w2p"), None, None),
        xa_air_rt_w1s_nursery_routines()
    )
}

