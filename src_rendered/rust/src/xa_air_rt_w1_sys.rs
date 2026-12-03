// [Alien pure view (rust) | 11 fns, 0 structs | 0 effectful]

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
        vec![
            vec![sym("data"), "rt_d_w1s_arena_depth", "string", "with-arena nesting depth exceeded"],
            vec![sym("data"), "rt_d_w1s_ap_pre", "string", "Arity mismatch: apply of "],
            vec![
                sym("data"),
                "rt_d_w1s_ap_post",
                "string",
                " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n"
            ],
            vec![sym("data"), "rt_d_w1s_io", "string", "File I/O error\n"],
            vec![sym("data"), "rt_d_w1s_sb_mmap", "string", "mmap-file not allowed in sandbox"],
            vec![sym("data"), "rt_d_w1s_mmf_notreg", "string", "mmap-file: not a regular file\n"],
            vec![sym("data"), "rt_d_w1s_rf_toolarge", "string", "read-file: input exceeds 67108864-byte limit"],
            vec![sym("data"), "rt_d_w1s_sb_mem", "string", "Sandbox memory limit exceeded"],
            vec![sym("data"), "rt_d_w1s_sexec_pre", "string", "sys-exec: cannot execute '"],
            vec![sym("data"), "rt_d_w1s_pspawn_pre", "string", "proc-spawn: cannot execute '"],
            vec![sym("data"), "rt_d_w1s_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"],
            vec![sym("data"), "rt_d_w1s_proc_handle", "string", "proc: invalid or closed handle\n"],
            vec![sym("data"), "rt_d_w1s_proc_full", "string", "proc-spawn: process table full\n"],
            vec![
                sym("data"),
                "rt_d_w1s_sexec_post",
                "string",
                "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)"
            ],
            vec![sym("data"), "rt_d_w1s_sexec_post2", "string", "'"],
            vec![sym("data"), "rt_d_w1s_usrbin", "string", "/usr/bin/"],
            vec![sym("data"), "rt_d_w1s_bin", "string", "/bin/"],
            vec![sym("data"), "rt_d_w1s_usrlocbin", "string", "/usr/local/bin/"],
            vec![sym("data"), "rt_d_w1s_quote", "string", "quote"],
            vec![sym("data"), "rt_d_w1s_qq", "string", "quasiquote"],
            vec![sym("data"), "rt_d_w1s_unq", "string", "unquote"],
            vec![sym("data"), "rt_d_w1s_unqs", "string", "unquote-splicing"],
            vec![sym("data"), "rt_d_w1s_dot", "string", "."],
            vec![sym("data"), "rt_d_w1s_veclit", "string", "__xa_vec_lit"],
            vec![sym("data"), "rt_d_w1s_pl_ubar", "string", "Unterminated |symbol|"],
            vec![sym("data"), "rt_d_w1s_pl_ustr", "string", "Unterminated string literal"],
            vec![sym("data"), "rt_d_w1s_pl_unexp", "string", "Unexpected ')'"],
            vec![sym("data"), "rt_d_w1s_pl_dang", "string", "Dangling quote before ')'"],
            vec![sym("data"), "rt_d_w1s_pl_uncl", "string", "Unclosed '(' or '#(' or dangling quote"],
            vec![
                sym("data"),
                "rt_d_w1s_pl_vdot",
                "string",
                "Dotted pair syntax not allowed inside vector literal"
            ],
            vec![sym("data"), "rt_d_w1s_cli_args", "string", "invalid --args: expected exactly one proper list"],
            vec![sym("data"), "rt_d_w1s_fp_sp8", "string", "        "],
            vec![sym("data"), "rt_d_w1s_fp_nl", "string", "\n"],
            vec![sym("data"), "rt_d_w1s_fp_nl2", "string", "\n\n"],
            vec![sym("data"), "rt_d_w1s_fp_defun_p", "string", "defun "],
            vec![sym("data"), "rt_d_w1s_fp_let_p", "string", "let ("],
            vec![sym("data"), "rt_d_w1s_fp_if_p", "string", "if "],
            vec![sym("data"), "rt_d_w1s_fp_while_p", "string", "while "],
            vec![sym("data"), "rt_d_w1s_fp_empty_p", "string", "()"],
            vec![sym("data"), "rt_d_w1s_defun_k", "string", "defun"],
            vec![sym("data"), "rt_d_w1s_let_k", "string", "let"],
            vec![sym("data"), "rt_d_w1s_if_k", "string", "if"],
            vec![sym("data"), "rt_d_w1s_list_k", "string", "list"],
            vec![sym("data"), "rt_d_w1s_catch_k", "string", "catch-return"],
            vec![sym("data"), "rt_d_w1s_while_k", "string", "while"],
            vec![sym("data"), "rt_d_w1s_progn_k", "string", "progn"],
            vec![sym("data"), "rt_d_w1s_and_k", "string", "and"],
            vec![sym("data"), "rt_d_w1s_or_k", "string", "or"],
            vec![sym("data"), "rt_d_w1s_turn_h1", "string", "===TURN "],
            vec![sym("data"), "rt_d_w1s_turn_h2", "string", "===\n"],
            vec![sym("data"), "rt_d_w1s_turn_e1", "string", "\n===END_TURN "],
            vec![sym("data"), "rt_d_w1s_ok_pfx", "string", "OK "],
            vec![sym("data"), "rt_d_w1s_bad_call", "string", "Unknown exported function"],
            vec![sym("data"), "rt_d_w1s_dmn_pfx", "string", "xa-daemon-prefix"],
            vec![sym("data"), "rt_d_w1s_dmn_comp", "string", "xa-daemon-compile"],
            vec![sym("data"), "rt_d_w1s_pfx_build", "string", "xa-rt-stream-prefix"],
            vec![sym("data"), "rt_d_w1s_comp_pfx", "string", "xa-stream-compile-pfx"],
            vec![sym("data"), "rt_d_w1s_vcf_err", "string", "error: "],
            vec![sym("data"), "rt_d_w1s_vcf_unk", "string", "unknown option '"],
            vec![
                sym("data"),
                "rt_d_w1s_vcf_unk2",
                "string",
                "'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n"
            ],
            vec![sym("data"), "rt_d_w1s_vcf_miss", "string", "missing value for '"],
            vec![sym("data"), "rt_d_w1s_vcf_miss2", "string", "'\n"],
            vec![sym("data"), "rt_d_w1s_vcf_inv", "string", "invalid value '"],
            vec![sym("data"), "rt_d_w1s_vcf_inv2", "string", "' for '"],
            vec![
                sym("data"),
                "rt_d_w1s_vcf_invgc",
                "string",
                "': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n"
            ],
            vec![
                sym("data"),
                "rt_d_w1s_vcf_invb",
                "string",
                "': expected a decimal integer from 0 to 4294967295\n"
            ],
            vec![
                sym("data"),
                "rt_d_w1s_vcf_invs",
                "string",
                "': expected a decimal integer from 0 to 1099511627776 (sizes below 65536 use the 65536-byte minimum)\n"
            ],
            vec![
                sym("data"),
                "rt_d_w1s_vcf_invint",
                "string",
                "': expected an optional sign followed by decimal digits (e.g. -42)\n"
            ],
            vec![sym("data"), "rt_d_w1s_fl_dd", "string", "--"],
            vec![sym("data"), "rt_d_w1s_fl_gcsz", "string", "--gc-size"],
            vec![sym("data"), "rt_d_w1s_fl_gcth", "string", "--gc-thresh"],
            vec![sym("data"), "rt_d_w1s_fl_s", "string", "-s"],
            vec![sym("data"), "rt_d_w1s_fl_bench", "string", "--bench"],
            vec![sym("data"), "rt_d_w1s_fl_intarg", "string", "--int-arg"],
            vec![sym("data"), "rt_d_w1s_fl_call", "string", "--call"],
            vec![sym("data"), "rt_d_w1s_fl_arg", "string", "--arg"],
            vec![sym("data"), "rt_d_w1s_fl_args", "string", "--args"],
            vec![sym("data"), "rt_d_w1s_fl_filearg", "string", "--file-arg"],
            vec![sym("data"), "rt_d_w1s_fl_filearg2", "string", "--file-arg2"],
            vec![sym("data"), "rt_d_w1s_fl_alnfile", "string", "--aln-file-arg"],
            vec![sym("data"), "rt_d_w1s_fl_alnman", "string", "--aln-manifest"],
            vec![sym("data"), "rt_d_w1s_fl_out", "string", "--out"],
            vec![sym("data"), "rt_d_w1s_fl_outelf", "string", "--out-elf"],
            vec![sym("data"), "rt_d_w1s_fl_outhex", "string", "--out-elf-hex"],
            vec![sym("data"), "rt_d_w1s_fl_jitaln", "string", "--jit-aln"],
            vec![sym("data"), "rt_d_w1s_fl_rinit", "string", "--repl-init"],
            vec![sym("data"), "rt_d_w1s_fl_rstep", "string", "--repl-step"],
            vec![sym("data"), "rt_d_w1s_fl_rreply", "string", "--repl-reply"],
            vec![sym("data"), "rt_d_w1s_fl_tsep", "string", "--turn-sep"],
            vec![sym("data"), "rt_d_w1s_fl_sfile", "string", "--script-file"],
            vec![sym("data"), "rt_d_w1s_fl_raw", "string", "--raw"],
            vec![sym("data"), "rt_d_w1s_fl_fmtp", "string", "--format-program"],
            vec![sym("data"), "rt_d_w1s_fl_gcst", "string", "--gc-stats"],
            vec![sym("data"), "rt_d_w1s_fl_prof", "string", "--profile"],
            vec![sym("data"), "rt_d_w1s_fl_profj", "string", "--profile-json"],
            vec![sym("data"), "rt_d_w1s_fl_sbw", "string", "--sandbox-worker"],
            vec![sym("data"), "rt_d_w1s_fl_compd", "string", "--compile-daemon"],
            vec![sym("data"), "rt_d_w1s_fl_notc", "string", "--no-typecheck"]
        ]
    )
}

/// Returns Wave 1 System closure allocation, funcall/apply (with >1030-arg streaming fast paths),
/// list helpers (c*r, member, assoc), and FBIP in-place reverse/vec-set routines.
pub fn xa_air_rt_w1s_hof_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_alloc_clo",
            vec![
                vec![sym("fn_ptr"), sym("i64")],
                vec![sym("arity"), sym("i64")],
                vec![sym("nenv"), sym("i64")],
                vec![sym("self_val"), sym("val")]
            ],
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
                    vec![sym("totb"), sym("i64"), vec![sym("+"), 40, vec![sym("*"), sym("nenv"), 8]]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 32]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("fn_ptr")],
                vec![sym("store"), sym("i64"), sym("pp"), 16, sym("arity")],
                vec![sym("store"), sym("i64"), sym("pp"), 24, sym("nenv")],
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
            "rt_b_funcall",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("<"), sym("argc"), 1],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_arity"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("clo"), sym("val"), vec![sym("loadx"), sym("val"), sym("argv"), 0, 8, 0]]],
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
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("<"), sym("argc"), 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_arity"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]],
                    vec![
                        sym("clo"),
                        sym("val"),
                        vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], 0, 8, 0]
                    ],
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
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cw"), sym("i64"), vec![sym("val->i64"), sym("clo")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("cw"), 7], 4],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("entry"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cw"), 4]], 8]
                        ]
                    ],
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
                vec![sym("npfx"), sym("i64")],
                vec![sym("prefix"), sym("i64")],
                vec![sym("tick_p"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cnt"), sym("i64"), sym("npfx")],
                    vec![sym("cur"), sym("val"), sym("tail")],
                    vec![sym("kind"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("cnt"), 1030],
                    vec![sym("set!"), sym("kind"), vec![sym("call"), "rt_w1s_large_apply_kind", sym("clo")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("if"), vec![sym("!="), sym("tick_p"), 0], vec![sym("call-void"), "rt_w1s_sb_tick"]],
                    vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cnt"), 1031],
                        vec![sym("set!"), sym("kind"), vec![sym("call"), "rt_w1s_large_apply_kind", sym("clo")]]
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
                    sym("if"),
                    vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_err_expects",
                            vec![sym("data"), "rt_d_ef_aplist"],
                            vec![sym("val->i64"), sym("cur")]
                        ],
                        vec![sym("ret"), vec![None]]
                    ]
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
                            sym("let"),
                            vec![
                                vec![
                                    sym("arity"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cw"), 4]], 16]
                                ]
                            ],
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
                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("cnt"), 8]]],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                        vec![sym("vec"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 104]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("cnt")],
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
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("kind"), 1],
                        vec![sym("tailcall"), "rt_variadic_add", sym("vec"), sym("cnt"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("kind"), 2],
                        vec![sym("tailcall"), "rt_variadic_mul", sym("vec"), sym("cnt"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("kind"), 3],
                        vec![sym("tailcall"), "rt_variadic_list", sym("vec"), sym("cnt"), 0]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("kind"), 4], vec![sym("ret"), sym("vec")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("kind"), 5],
                        vec![sym("tailcall"), "rt_variadic_append", sym("vec"), sym("cnt"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("kind"), 6],
                        vec![sym("tailcall"), "rt_variadic_string_append", sym("vec"), sym("cnt"), 0]
                    ],
                    vec![sym("tailcall"), "rt_call_clo_vec", sym("clo"), sym("vec")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_apply_tp",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_b_apply", sym("argc"), sym("argv")]
        ],
        vec![
            sym("routine"),
            "rt_b_caar",
            vec![vec![sym("p"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 1],
                    vec![sym("tailcall"), "rt_b_car", sym("p")]
                ],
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
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1],
                        vec![sym("tailcall"), "rt_b_car", sym("inner")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 8]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_cadr",
            vec![vec![sym("p"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 1],
                    vec![sym("tailcall"), "rt_b_cdr", sym("p")]
                ],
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
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1],
                        vec![sym("tailcall"), "rt_b_car", sym("inner")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 8]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_cdar",
            vec![vec![sym("p"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 1],
                    vec![sym("tailcall"), "rt_b_car", sym("p")]
                ],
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
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1],
                        vec![sym("tailcall"), "rt_b_cdr", sym("inner")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 16]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_cddr",
            vec![vec![sym("p"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("p")]]],
                vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![None]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 1],
                    vec![sym("tailcall"), "rt_b_cdr", sym("p")]
                ],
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
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("w2"), 7], 1],
                        vec![sym("tailcall"), "rt_b_cdr", sym("inner")]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w2"), 1]], 16]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_member",
            vec![vec![sym("x"), sym("val")], vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("val"), sym("lst")]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("call-void"), "rt_w1s_sb_tick"],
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
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_w1d_key_eq", sym("x"), sym("hd")], 0],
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
            "rt_b_assoc",
            vec![vec![sym("key"), sym("val")], vec![sym("alist"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("val"), sym("alist")]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("call-void"), "rt_w1s_sb_tick"],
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
                                    sym("if"),
                                    vec![sym("!="), vec![sym("call"), "rt_w1d_key_eq", sym("key"), sym("ek")], 0],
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
            "rt_w1s_rev_copy",
            vec![vec![sym("lst"), sym("val")], vec![sym("acc_in"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("val"), sym("lst")], vec![sym("acc"), sym("val"), sym("acc_in")]],
                vec![
                    sym("while"),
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
                        vec![sym("set!"), sym("cur"), sym("tl")]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_reverse",
            vec![vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_b_reverse", sym("lst")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("ad"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]],
                    vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                    vec![
                        sym("lo"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">"), sym("ad"), 0], vec![sym("u>"), sym("ab"), sym("ns")]],
                            sym("ab"),
                            sym("ns")
                        ]
                    ],
                    vec![sym("cur"), sym("val"), sym("lst")],
                    vec![sym("acc"), sym("val"), vec![None]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cw"), sym("i64"), vec![sym("val->i64"), sym("cur")]],
                            vec![sym("obj"), sym("i64"), vec![sym("-"), sym("cw"), 1]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("u<"), sym("obj"), sym("lo")], vec![sym("u>="), sym("obj"), sym("ne")]],
                            vec![sym("tailcall"), "rt_w1s_rev_copy", sym("cur"), sym("acc")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("obj")], 16]]],
                            vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("obj")], 16, sym("acc")],
                            vec![sym("set!"), sym("acc"), sym("cur")],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_vec_set",
            vec![vec![sym("v"), sym("val")], vec![sym("idx"), sym("val")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_vec"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                            248
                        ],
                        104
                    ],
                    vec![sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("wv"), 5]],
                        vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                        vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                        vec![sym("ad"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]],
                        vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                        vec![
                            sym("lo"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym(">"), sym("ad"), 0], vec![sym("u>"), sym("ab"), sym("ns")]],
                                sym("ab"),
                                sym("ns")
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("u<"), sym("obj"), sym("lo")], vec![sym("u>="), sym("obj"), sym("ne")]],
                        vec![sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
                            vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("i"), 0],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), sym("obj"), vec![sym("+"), 16, vec![sym("*"), sym("i"), 8]]],
                            vec![sym("val->i64"), sym("val_v")]
                        ],
                        vec![sym("ret"), sym("v")]
                    ]
                ]
            ]
        ]
    ]
}

/// Returns Wave 1 System 2-generation copying GC, remembered-set write barrier, scoped arena
/// enter/evacuate/exit, weak-future/shared-bin sweeping, const freezing, and startup/CLI routines.
pub fn xa_air_rt_w1s_gc_arena_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_err_arena_depth",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_arena_depth"]]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fatal_sb_mem",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 424]],
                0,
                1
            ],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_sb_mem"]]
        ],
        vec![
            sym("routine"),
            "rt_rem_slot",
            vec![vec![sym("slot_addr"), sym("i64")], vec![sym("vw"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot_addr")], 0, sym("vw")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("vw"), 7], 0], vec![sym("=="), sym("vw"), 7]],
                vec![sym("ret")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("nsz"), sym("i64"), vec![sym("-"), sym("ne"), sym("ns")]],
                    vec![sym("obj"), sym("i64"), vec![sym("and"), sym("vw"), -8]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), vec![sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("adepth"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("adepth"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                vec![
                                    sym("a0_hp"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 63424]
                                ],
                                vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("obj"), sym("a0_hp")],
                                    vec![sym("u<"), sym("obj"), sym("cur_hp")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("abase"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("u<"), sym("slot_addr"), sym("abase")],
                                            vec![sym("u>="), sym("slot_addr"), sym("cur_hp")]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("top_ent"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("+"), sym("tc"), 63424],
                                                        vec![sym("shl"), vec![sym("-"), sym("adepth"), 1], 5]
                                                    ]
                                                ],
                                                vec![
                                                    sym("fl"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("top_ent")], 16]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("top_ent")],
                                                16,
                                                vec![sym("or"), sym("fl"), 1]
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
                    vec![sym("u<"), vec![sym("-"), sym("slot_addr"), sym("ns")], sym("nsz")],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cnt"), sym("i64"), vec![sym("tc-load"), sym("remset-count")]],
                        vec![sym("cap"), sym("i64"), vec![sym("tc-load"), sym("remset-cap")]],
                        vec![sym("buf"), sym("i64"), vec![sym("tc-load"), sym("remset-buf")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("buf"), 0], vec![sym(">="), sym("cnt"), sym("cap")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ncap"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("<="), sym("cap"), 0], 512, vec![sym("shl"), sym("cap"), 1]]
                                ],
                                vec![sym("nbytes"), sym("i64"), vec![sym("shl"), sym("ncap"), 3]],
                                vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("buf"), 0], vec![sym(">"), sym("cnt"), 0]],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("m")],
                                    vec![sym("i64->ptr"), sym("buf")],
                                    vec![sym("shl"), sym("cnt"), 3]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("buf"), 0], vec![sym(">"), sym("cap"), 0]],
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), vec![sym("shl"), sym("cap"), 3]]
                            ],
                            vec![sym("set!"), sym("buf"), sym("m")],
                            vec![sym("tc-store"), sym("remset-buf"), sym("m")],
                            vec![sym("tc-store"), sym("remset-cap"), sym("ncap")]
                        ]
                    ],
                    vec![
                        sym("storex"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("buf")],
                        sym("cnt"),
                        8,
                        0,
                        sym("slot_addr")
                    ],
                    vec![sym("tc-store"), sym("remset-count"), vec![sym("+"), sym("cnt"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_arena_enter",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("depth"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("depth"), 64],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_arena_depth"], vec![sym("ret")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![
                            sym("ent"),
                            sym("ptr"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("+"), sym("tc"), 63424], vec![sym("shl"), sym("depth"), 5]]
                            ]
                        ],
                        vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                        vec![
                            sym("caller_fp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("fp-get")]], 0]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("ent"), 0, sym("cur_hp")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("ent"),
                        8,
                        vec![
                            sym("or"),
                            vec![
                                sym("and"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                4294967295
                            ],
                            vec![sym("shl"), vec![sym("tc-load"), sym("remset-count")], 32]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("ent"),
                        16,
                        vec![sym("shl"), vec![sym("tc-load"), sym("catch-top")], 1]
                    ],
                    vec![sym("store"), sym("i64"), sym("ent"), 24, sym("caller_fp")],
                    vec![sym("tc-store"), sym("arena-base"), sym("cur_hp")],
                    vec![sym("tc-store"), sym("arena-depth"), vec![sym("+"), sym("depth"), 1]],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_arena_unwind_to",
            vec![vec![sym("fp"), sym("i64")], vec![sym("cb"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("depth"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]],
                    vec![sym("arr"), sym("i64"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 63424]],
                    vec![sym("new_abase"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("depth"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ent"),
                                sym("i64"),
                                vec![sym("+"), sym("arr"), vec![sym("shl"), vec![sym("-"), sym("depth"), 1], 5]]
                            ],
                            vec![sym("efp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 24]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("efp"), sym("fp")],
                            vec![sym("set!"), sym("depth"), vec![sym("-"), sym("depth"), 1]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("efp"), sym("fp")],
                                    vec![sym("!="), sym("cb"), 0],
                                    vec![
                                        sym("u>="),
                                        vec![sym("shr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 16], 1],
                                        sym("cb")
                                    ]
                                ],
                                vec![sym("set!"), sym("depth"), vec![sym("-"), sym("depth"), 1]],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("ent")],
                                        16,
                                        vec![sym("or"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 16], 1]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("new_abase"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 0]
                                    ],
                                    vec![sym("break")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("tc-store"), sym("arena-depth"), sym("depth")],
                vec![sym("tc-store"), sym("arena-base"), sym("new_abase")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_arena_unwind_to_depth",
            vec![vec![sym("target_depth"), sym("i64")], vec![sym("mark_dirty"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("depth"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
                vec![sym("if"), vec![sym("u<="), sym("depth"), sym("target_depth")], vec![sym("ret")]],
                vec![sym("tc-store"), sym("arena-depth"), sym("target_depth")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("target_depth"), 0],
                    vec![sym("progn"), vec![sym("tc-store"), sym("arena-base"), 0], vec![sym("ret")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![
                            sym("ent"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("+"), sym("tc"), 63424],
                                vec![sym("shl"), vec![sym("-"), sym("target_depth"), 1], 5]
                            ]
                        ]
                    ],
                    vec![
                        sym("tc-store"),
                        sym("arena-base"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("mark_dirty"), 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("ent")],
                            16,
                            vec![sym("or"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 16], 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_sync_arenas",
            vec![vec![sym("tc"), sym("i64")], vec![sym("base_hp"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("depth"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
                vec![sym("if"), vec![sym("=="), sym("depth"), 0], vec![sym("ret")]],
                vec![sym("tc-store"), sym("arena-base"), sym("base_hp")],
                vec![
                    sym("let"),
                    vec![vec![sym("ent"), sym("i64"), vec![sym("+"), sym("tc"), 63424]], vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("depth")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 0, sym("base_hp")],
                        vec![sym("set!"), sym("ent"), vec![sym("+"), sym("ent"), 32]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_rlim_inf",
            vec![vec![sym("res"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("rl"), sym("ptr"), vec![sym("alloca"), 16]]],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("sys"), sym("prlimit64"), 0, sym("res"), 0, vec![sym("ptr->i64"), sym("rl")]],
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym("=="), vec![sym("load"), sym("i64"), sym("rl"), 0], -1], 1, 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_map_nursery",
            vec![vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym(">"), sym("sz"), 0],
                    vec![sym("u<="), sym("sz"), 1073741824],
                    vec![
                        sym("=="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                        0
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), vec![sym("call"), "rt_w1s_rlim_inf", 9], 0],
                        vec![sym("!="), vec![sym("call"), "rt_w1s_rlim_inf", 2], 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("rsz"), sym("i64"), vec![sym("shl"), sym("sz"), 2]],
                            vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("rsz"), 3, 16418, -1, 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("m"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_base"]],
                                    0,
                                    sym("m")
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_end"]],
                                    0,
                                    vec![sym("+"), sym("m"), sym("rsz")]
                                ],
                                vec![sym("ret"), sym("m")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]
        ],
        vec![
            sym("routine"),
            "rt_w1s_init_heap",
            vec![vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sbuf"), sym("ptr"), vec![sym("alloca"), 8]]],
                vec![sym("store"), sym("i64"), sym("sbuf"), 0, -7046029254386353131],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("got"),
                            sym("i64"),
                            vec![sym("sys"), sym("getrandom"), vec![sym("ptr->i64"), sym("sbuf")], 8, 0]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]],
                        0,
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("got"), 8],
                            vec![sym("load"), sym("i64"), sym("sbuf"), 0],
                            -7046029254386353131
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("tab"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                vec![sym("if"), vec![sym("<="), sym("tab"), 0], vec![sym("ret"), sym("tab")]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]],
                    0,
                    sym("tab")
                ],
                vec![sym("ret"), vec![sym("call"), "rt_w1s_map_nursery", sym("sz")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_arena_grow",
            vec![vec![sym("need"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("step"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                    vec![
                        sym("rb"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_base"]],
                            0
                        ]
                    ],
                    vec![
                        sym("re"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_end"]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("rb"), 0],
                        vec![sym("!="), sym("ns"), sym("rb")],
                        vec![sym("!="), vec![sym("hl-get")], sym("ne")],
                        vec![sym("<="), sym("step"), 0],
                        vec![sym("u<="), sym("need"), sym("ne")],
                        vec![sym("u>"), sym("need"), sym("re")]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nne"), sym("i64"), vec![sym("+"), sym("ne"), sym("step")]]],
                    vec![
                        sym("while"),
                        vec![sym("u<"), sym("nne"), sym("need")],
                        vec![sym("set!"), sym("nne"), vec![sym("+"), sym("nne"), sym("step")]]
                    ],
                    vec![sym("if"), vec![sym("u>"), sym("nne"), sym("re")], vec![sym("set!"), sym("nne"), sym("re")]],
                    vec![sym("tc-store"), sym("nursery-end"), sym("nne")],
                    vec![sym("hl-set"), sym("nne")],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_nursery_soft_end",
            vec![vec![sym("ns"), sym("i64")], vec![sym("ne"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![vec![sym("se"), sym("i64"), vec![sym("+"), sym("ns"), vec![sym("tc-load"), sym("nursery-size")]]]],
                vec![sym("if"), vec![sym("u>="), sym("se"), sym("ne")], vec![sym("ret"), sym("ne")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("rb"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_base"]],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("rb"), 0],
                            vec![sym("!="), sym("ns"), sym("rb")],
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        vec![sym("ret"), sym("ne")]
                    ],
                    vec![sym("ret"), sym("se")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_nursery_shrink",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0], vec![sym("ret")]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("se"), sym("i64"), vec![sym("+"), sym("ns"), vec![sym("tc-load"), sym("nursery-size")]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>="), sym("se"), sym("ne")],
                        vec![sym("u>"), vec![sym("hp-get")], sym("se")],
                        vec![sym("!="), vec![sym("hl-get")], sym("ne")]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")], sym("ne")],
                    vec![
                        sym("progn"),
                        vec![sym("tc-store"), sym("nursery-end"), sym("se")],
                        vec![sym("hl-set"), sym("se")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_nursery_unmap",
            vec![vec![sym("ns"), sym("i64")], vec![sym("ne"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("rbp_a"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_base"]]],
                    vec![sym("rep_a"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_nur_rsv_end"]]],
                    vec![sym("rb"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("rbp_a"), 0]],
                    vec![sym("re"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("rep_a"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("rb"), 0],
                        vec![sym("=="), sym("ns"), sym("rb")],
                        vec![sym("u>"), sym("re"), sym("rb")]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("store-rel"), sym("i64"), sym("rbp_a"), 0, 0],
                        vec![sym("store-rel"), sym("i64"), sym("rep_a"), 0, 0],
                        vec![sym("sys-void"), sym("munmap"), sym("rb"), vec![sym("-"), sym("re"), sym("rb")]]
                    ],
                    vec![sym("sys-void"), sym("munmap"), sym("ns"), vec![sym("-"), sym("ne"), sym("ns")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_arena_do_reset",
            vec![vec![sym("tc"), sym("i64")], vec![sym("saved_hp"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0],
                    0
                ],
                vec![
                    sym("call-void"),
                    "rt_w1s_fut_weak_sweep",
                    sym("tc"),
                    sym("saved_hp"),
                    vec![sym("hp-get")],
                    0,
                    0,
                    0
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("mode"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("mode"), 2],
                    vec![
                        sym("progn"),
                        vec![sym("hp-set"), sym("saved_hp")],
                        vec![sym("call-void"), "rt_w1s_nursery_shrink"],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                        vec![
                            sym("sbhp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("cur_hp"), sym("sbhp")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("recl"), sym("i64"), vec![sym("-"), sym("cur_hp"), sym("sbhp")]],
                                vec![
                                    sym("mlft"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("recl"), sym("mlft")],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0, 0],
                                    vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]],
                                0,
                                vec![sym("-"), sym("mlft"), sym("recl")]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]],
                        0,
                        sym("saved_hp")
                    ],
                    vec![sym("hp-set"), sym("saved_hp")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("sb_hl"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0]
                            ],
                            vec![
                                sym("mlft2"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                            ],
                            vec![
                                sym("avail"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("u>="), sym("sb_hl"), sym("saved_hp")],
                                    vec![sym("-"), sym("sb_hl"), sym("saved_hp")],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("mlft2"), sym("avail")],
                            vec![sym("hl-set"), vec![sym("+"), sym("saved_hp"), sym("mlft2")]],
                            vec![sym("hl-set"), sym("sb_hl")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_old_alloc",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("nbytes"), 536870912],
                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("sz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("nbytes"), 0],
                            8,
                            vec![sym("and"), vec![sym("+"), sym("nbytes"), 7], -8]
                        ]
                    ],
                    vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("os"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                            vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("alt_s"), 0], vec![sym("u>"), sym("alt_e"), sym("alt_s")]],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]],
                                vec![sym("tc-store"), sym("old-alt-start"), 0],
                                vec![sym("tc-store"), sym("old-alt-end"), 0]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("nsz"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                                vec![
                                    sym("base_sz"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("u>"), sym("nsz"), 1048576], sym("nsz"), 1048576]
                                ],
                                vec![sym("need_sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("sz"), 4095], -4096]],
                                vec![
                                    sym("isz"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                                ],
                                vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("isz"), 3, 34, -1, 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
                            ],
                            vec![sym("tc-store"), sym("old-start"), sym("m")],
                            vec![sym("tc-store"), sym("old-bump"), sym("m")],
                            vec![sym("tc-store"), sym("old-end"), vec![sym("+"), sym("m"), sym("isz")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("semi-size")], 0],
                                vec![sym("tc-store"), sym("semi-size"), sym("isz")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ob"), sym("i64"), vec![sym("tc-load"), sym("old-bump")]],
                        vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), vec![sym("+"), sym("ob"), sym("sz")], sym("oe")],
                        vec![
                            sym("let"),
                            vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                                    2
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                                        vec![
                                            sym("sbhp"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), sym("cur_hp"), sym("sbhp")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("used"), sym("i64"), vec![sym("-"), sym("cur_hp"), sym("sbhp")]],
                                                vec![
                                                    sym("mlft"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), sym("used"), sym("mlft")],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0, 0],
                                                    vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                    vec![sym("ret"), 0]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]],
                                                0,
                                                vec![sym("-"), sym("mlft"), sym("used")]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]],
                                                0,
                                                sym("cur_hp")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("orig_hl"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("!="), sym("orig_hl"), 0], vec![sym("hl-set"), sym("orig_hl")]]
                                    ]
                                ]
                            ],
                            vec![sym("tc-store"), sym("is-major"), sym("sz")],
                            vec![sym("call-void"), "rt_gc_entry"],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                                    2
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("nhp"), sym("i64"), vec![sym("hp-get")]],
                                        vec![sym("nhl"), sym("i64"), vec![sym("hl-get")]],
                                        vec![
                                            sym("mlft2"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                        ],
                                        vec![
                                            sym("avail2"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("u>="), sym("nhl"), sym("nhp")], vec![sym("-"), sym("nhl"), sym("nhp")], 0]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0, sym("nhl")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0, sym("nhp")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]], 0, sym("nhp")],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("mlft2"), sym("avail2")],
                                        vec![sym("hl-set"), vec![sym("+"), sym("nhp"), sym("mlft2")]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("ob"), vec![sym("tc-load"), sym("old-bump")]],
                            vec![sym("set!"), sym("oe"), vec![sym("tc-load"), sym("old-end")]],
                            vec![
                                sym("if"),
                                vec![sym("u>"), vec![sym("+"), sym("ob"), sym("sz")], sym("oe")],
                                vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
                            ]
                        ]
                    ],
                    vec![sym("tc-store"), sym("old-bump"), vec![sym("+"), sym("ob"), sym("sz")]],
                    vec![
                        sym("tc-store"),
                        sym("gc-bytes-alloc"),
                        vec![sym("+"), vec![sym("tc-load"), sym("gc-bytes-alloc")], sym("sz")]
                    ],
                    vec![sym("ret"), sym("ob")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_arena_evac_copy",
            vec![vec![sym("v"), sym("i64")], vec![sym("a_s"), sym("i64")], vec![sym("a_e"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("v"), 7]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("v"), 7]],
                    vec![sym("ret"), sym("v")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("obj"), sym("i64"), vec![sym("and"), sym("v"), -8]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("u<"), sym("obj"), sym("a_s")], vec![sym("u>="), sym("obj"), sym("a_e")]],
                        vec![sym("ret"), sym("v")]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1s_gc_copy_nursery",
                        sym("obj"),
                        sym("tg"),
                        vec![sym("+"), vec![sym("tc-load"), sym("base")], 56]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_arena_scan_range",
            vec![
                vec![sym("start_i"), sym("i64")],
                vec![sym("end_i"), sym("i64")],
                vec![sym("a_s"), sym("i64")],
                vec![sym("a_e"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), sym("start_i")]],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("cur"), sym("end_i")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ov"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![
                                sym("nv"),
                                sym("i64"),
                                vec![sym("call"), "rt_w1s_arena_evac_copy", sym("ov"), sym("a_s"), sym("a_e")]
                            ]
                        ],
                        vec![sym("call-void"), "rt_rem_slot", sym("cur"), sym("nv")],
                        vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 8]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_arena_evac_val",
            vec![vec![sym("v_i"), sym("i64")], vec![sym("a_s"), sym("i64")], vec![sym("a_e"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("ob0"), sym("i64"), vec![sym("tc-load"), sym("old-bump")]],
                    vec![
                        sym("root_i"),
                        sym("i64"),
                        vec![sym("call"), "rt_w1s_arena_evac_copy", sym("v_i"), sym("a_s"), sym("a_e")]
                    ],
                    vec![sym("scan"), sym("i64"), sym("ob0")]
                ],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("scan"), vec![sym("tc-load"), sym("old-bump")]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scan")], 0]],
                            vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]],
                            vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 8],
                            vec![
                                sym("call-void"),
                                "rt_w1s_arena_scan_range",
                                vec![sym("+"), sym("scan"), 8],
                                vec![sym("+"), sym("scan"), 24],
                                sym("a_s"),
                                sym("a_e")
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("sub"), 24],
                                    vec![sym("=="), sym("sub"), 40],
                                    vec![sym("=="), sym("sub"), 120],
                                    vec![sym("=="), sym("sub"), 152],
                                    vec![sym("=="), sym("sub"), 176],
                                    vec![sym("=="), sym("sub"), 200]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_arena_scan_range",
                                    vec![sym("+"), sym("scan"), 8],
                                    vec![sym("+"), sym("scan"), 16],
                                    sym("a_s"),
                                    sym("a_e")
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 32],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1s_arena_scan_range",
                                        vec![sym("+"), sym("scan"), 32],
                                        vec![sym("+"), sym("scan"), sym("totb")],
                                        sym("a_s"),
                                        sym("a_e")
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sub"), 104],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("n"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("scan"), 8]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1s_arena_scan_range",
                                                vec![sym("+"), sym("scan"), 16],
                                                vec![sym("+"), sym("scan"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]]],
                                                sym("a_s"),
                                                sym("a_e")
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sub"), 168],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1s_arena_scan_range",
                                                vec![sym("+"), sym("scan"), 16],
                                                vec![sym("+"), sym("scan"), 24],
                                                sym("a_s"),
                                                sym("a_e")
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("sub"), 232],
                                                vec![
                                                    sym("call-void"),
                                                    "rt_w1s_arena_scan_range",
                                                    vec![sym("+"), sym("scan"), 16],
                                                    vec![sym("+"), sym("scan"), sym("totb")],
                                                    sym("a_s"),
                                                    sym("a_e")
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("scan"), vec![sym("+"), sym("scan"), sym("totb")]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("evac_bytes"),
                            sym("i64"),
                            vec![sym("-"), vec![sym("tc-load"), sym("old-bump")], sym("ob0")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                                vec![
                                    sym("sbhp"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                ],
                                vec![
                                    sym("used"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), sym("cur_hp"), sym("sbhp")],
                                        vec![sym("-"), sym("cur_hp"), sym("sbhp")],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("charge"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("u>"), sym("evac_bytes"), sym("used")], sym("evac_bytes"), sym("used")]
                                ],
                                vec![
                                    sym("mlft"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("charge"), sym("mlft")],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0, 0],
                                    vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                    vec![sym("ret"), sym("root_i")]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]],
                                0,
                                vec![sym("-"), sym("mlft"), sym("charge")]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]],
                                0,
                                sym("cur_hp")
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("a_s")],
                vec![sym("ret"), sym("root_i")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_remset_ptr_obj_p",
            vec![vec![sym("from"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("rcnt"), sym("i64"), vec![sym("tc-load"), sym("remset-count")]],
                    vec![sym("rbuf"), sym("i64"), vec![sym("tc-load"), sym("remset-buf")]],
                    vec![sym("ri"), sym("i64"), sym("from")],
                    vec![sym("wi"), sym("i64"), sym("from")],
                    vec![sym("found"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("rbuf"), 0], vec![sym(">="), sym("from"), sym("rcnt")]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("ri"), sym("rcnt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("e"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]
                            ],
                            vec![sym("keep"), sym("i64"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("e"), 1], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("hdr"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("e"), 1]], 0]
                                    ],
                                    vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("and"), sym("hdr"), 1], 0],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("sub"), 8],
                                            vec![sym("=="), sym("sub"), 24],
                                            vec![sym("=="), sym("sub"), 32],
                                            vec![sym("=="), sym("sub"), 40],
                                            vec![sym("=="), sym("sub"), 104],
                                            vec![sym("=="), sym("sub"), 120],
                                            vec![sym("=="), sym("sub"), 152],
                                            vec![sym("=="), sym("sub"), 168],
                                            vec![sym("=="), sym("sub"), 176],
                                            vec![sym("=="), sym("sub"), 200],
                                            vec![sym("=="), sym("sub"), 232]
                                        ],
                                        vec![sym("set!"), sym("found"), 1],
                                        vec![sym("set!"), sym("keep"), 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("keep"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("rbuf")], sym("wi"), 8, 0, sym("e")],
                                vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 1]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                ],
                vec![sym("tc-store"), sym("remset-count"), sym("wi")],
                vec![sym("ret"), sym("found")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_arena_exit_mv",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("depth"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
                vec![sym("if"), vec![sym("=="), sym("depth"), 0], vec![sym("ret")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![sym("new_depth"), sym("i64"), vec![sym("-"), sym("depth"), 1]],
                        vec![sym("arr"), sym("i64"), vec![sym("+"), sym("tc"), 63424]],
                        vec![
                            sym("new_abase"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("new_depth"), 0],
                                0,
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![
                                        sym("i64->ptr"),
                                        vec![sym("+"), sym("arr"), vec![sym("shl"), vec![sym("-"), sym("new_depth"), 1], 5]]
                                    ],
                                    0
                                ]
                            ]
                        ]
                    ],
                    vec![sym("tc-store"), sym("arena-depth"), sym("new_depth")],
                    vec![sym("tc-store"), sym("arena-base"), sym("new_abase")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("new_depth"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("outer"),
                                    sym("i64"),
                                    vec![sym("+"), sym("arr"), vec![sym("shl"), vec![sym("-"), sym("new_depth"), 1], 5]]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("outer")],
                                16,
                                vec![sym("or"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("outer")], 16], 1]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1s_nursery_shrink"]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_arena_exit",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![vec![sym("depth"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
                vec![sym("if"), vec![sym("=="), sym("depth"), 0], vec![sym("ret"), sym("v")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![sym("new_depth"), sym("i64"), vec![sym("-"), sym("depth"), 1]],
                        vec![sym("arr"), sym("i64"), vec![sym("+"), sym("tc"), 63424]],
                        vec![sym("ent"), sym("i64"), vec![sym("+"), sym("arr"), vec![sym("shl"), sym("new_depth"), 5]]],
                        vec![
                            sym("saved_hp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 0]
                        ],
                        vec![
                            sym("saved_ep"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 8]
                        ],
                        vec![sym("saved_gc"), sym("i64"), vec![sym("and"), sym("saved_ep"), 4294967295]],
                        vec![
                            sym("cur_gc"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                4294967295
                            ]
                        ],
                        vec![sym("flags"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ent")], 16]],
                        vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("vw"), sym("i64"), vec![sym("val->i64"), sym("v")]],
                        vec![sym("tg"), sym("i64"), vec![sym("and"), sym("vw"), 7]],
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("vw"), sym("tg")]],
                        vec![
                            sym("in_arena"),
                            sym("b1"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("tg"), 0],
                                vec![sym("!="), sym("vw"), 7],
                                vec![sym("u>="), sym("obj"), sym("saved_hp")],
                                vec![sym("u<"), sym("obj"), sym("cur_hp")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), vec![sym("and"), sym("flags"), 2], 0],
                            vec![sym("=="), vec![sym("and"), sym("flags"), 1], 0],
                            vec![sym("=="), sym("saved_gc"), sym("cur_gc")],
                            vec![sym("u>"), sym("cur_hp"), sym("saved_hp")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_w1s_remset_ptr_obj_p", vec![sym("shr"), sym("saved_ep"), 32]],
                                0
                            ],
                            vec![sym("set!"), sym("flags"), vec![sym("or"), sym("flags"), 1]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("flags"), 1], 0],
                            vec![sym("!="), sym("saved_gc"), sym("cur_gc")],
                            vec![sym("u<="), sym("cur_hp"), sym("saved_hp")]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_arena_exit_mv"], vec![sym("ret"), sym("v")]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("new_abase"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("new_depth"), 0],
                                    0,
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), sym("arr"), vec![sym("shl"), vec![sym("-"), sym("new_depth"), 1], 5]]
                                        ],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("tc-store"), sym("arena-depth"), sym("new_depth")],
                        vec![sym("tc-store"), sym("arena-base"), sym("new_abase")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("not"), sym("in_arena")],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("saved_hp")],
                            vec![sym("ret"), sym("v")]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("max_need"), sym("i64"), vec![sym("-"), sym("cur_hp"), sym("saved_hp")]],
                            vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("os"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                                    vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("alt_s"), 0], vec![sym("u>"), sym("alt_e"), sym("alt_s")]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]],
                                        vec![sym("tc-store"), sym("old-alt-start"), 0],
                                        vec![sym("tc-store"), sym("old-alt-end"), 0]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("nsz"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                                        vec![
                                            sym("base_sz"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("u>"), sym("nsz"), 1048576], sym("nsz"), 1048576]
                                        ],
                                        vec![sym("need_sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("max_need"), 4095], -4096]],
                                        vec![
                                            sym("isz"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                                        ],
                                        vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("isz"), 3, 34, -1, 0]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), sym("v")]]
                                    ],
                                    vec![sym("tc-store"), sym("old-start"), sym("m")],
                                    vec![sym("tc-store"), sym("old-bump"), sym("m")],
                                    vec![sym("tc-store"), sym("old-end"), vec![sym("+"), sym("m"), sym("isz")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("tc-load"), sym("semi-size")], 0],
                                        vec![sym("tc-store"), sym("semi-size"), sym("isz")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("u>"),
                                vec![sym("+"), vec![sym("tc-load"), sym("old-bump")], sym("max_need")],
                                vec![sym("tc-load"), sym("old-end")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("kept"), sym("val"), sym("v")]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("sbhp"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>"), sym("cur_hp"), sym("sbhp")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("recl"), sym("i64"), vec![sym("-"), sym("cur_hp"), sym("sbhp")]],
                                                    vec![
                                                        sym("mlft"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u>"), sym("recl"), sym("mlft")],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0, 0],
                                                        vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                        vec![sym("ret"), sym("kept")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]],
                                                    0,
                                                    vec![sym("-"), sym("mlft"), sym("recl")]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]],
                                                    0,
                                                    sym("cur_hp")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("orig_hl"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("!="), sym("orig_hl"), 0], vec![sym("hl-set"), sym("orig_hl")]]
                                        ]
                                    ]
                                ],
                                vec![sym("tc-store"), sym("is-major"), 1],
                                vec![sym("call-void"), "rt_gc_entry"],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("nhp"), sym("i64"), vec![sym("hp-get")]],
                                            vec![sym("nhl"), sym("i64"), vec![sym("hl-get")]],
                                            vec![
                                                sym("mlft2"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                            ],
                                            vec![
                                                sym("avail2"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym("u>="), sym("nhl"), sym("nhp")], vec![sym("-"), sym("nhl"), sym("nhp")], 0]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0, sym("nhl")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0, sym("nhp")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]], 0, sym("nhp")],
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("mlft2"), sym("avail2")],
                                            vec![sym("hl-set"), vec![sym("+"), sym("nhp"), sym("mlft2")]]
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), sym("kept")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("evac_v"),
                                    sym("i64"),
                                    vec![
                                        sym("call"),
                                        "rt_w1s_arena_evac_val",
                                        vec![sym("val->i64"), sym("v")],
                                        sym("saved_hp"),
                                        sym("cur_hp")
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("new_depth"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("outer"),
                                            sym("i64"),
                                            vec![sym("+"), sym("arr"), vec![sym("shl"), vec![sym("-"), sym("new_depth"), 1], 5]]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("outer")],
                                        16,
                                        vec![sym("or"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("outer")], 16], 1]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), sym("evac_v")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_sbin_mark",
            vec![vec![sym("m"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69648]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]],
                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), 16]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("len")],
                        vec![
                            sym("let"),
                            vec![vec![sym("off"), sym("i64"), vec![sym("shl"), sym("i"), 4]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("off")],
                                    sym("m")
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], vec![sym("+"), sym("off"), 8], 1],
                                    vec![sym("ret")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_sbin_sweep",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]],
                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), 16]],
                        vec![sym("i"), sym("i64"), 0],
                        vec![sym("w"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("len")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("off"), sym("i64"), vec![sym("shl"), sym("i"), 4]],
                                vec![
                                    sym("m"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("off")]
                                ],
                                vec![
                                    sym("mk"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], vec![sym("+"), sym("off"), 8]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("mk"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("woff"), sym("i64"), vec![sym("shl"), sym("w"), 4]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("w"), sym("i")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("woff"), sym("m")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], vec![sym("+"), sym("woff"), 8], 0],
                                    vec![sym("set!"), sym("w"), vec![sym("+"), sym("w"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 8, -1], 1],
                                    vec![
                                        sym("sys-void"),
                                        sym("munmap"),
                                        sym("m"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("m")], 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, sym("w")]
                ]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]], 0, 0]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fut_release_blk",
            vec![vec![sym("blk"), sym("i64")], vec![sym("tab"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<="), sym("blk"), 2], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("old"),
                        sym("i64"),
                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 56]], 0, -1]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("old"), 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("enc"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 40]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("and"), sym("enc"), 7], 0],
                                vec![sym("!="), sym("enc"), 7],
                                vec![sym("!="), vec![sym("and"), sym("enc"), -8], 0]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("em"), sym("i64"), vec![sym("and"), sym("enc"), -8]],
                                    vec![sym("fl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("em")], 16]],
                                    vec![sym("eab"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("em")], 8]],
                                    vec![
                                        sym("need_w2p"),
                                        sym("b1"),
                                        vec![
                                            sym("or"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), vec![sym("and"), vec![sym("shr"), sym("fl"), 62], 1], 0],
                                                vec![sym("!="), vec![sym("and"), vec![sym("shr"), sym("fl"), 60], 1], 0]
                                            ],
                                            vec![sym("!="), vec![sym("and"), vec![sym("shr"), sym("fl"), 61], 1], 0],
                                            vec![sym("!="), vec![sym("and"), vec![sym("shr"), sym("fl"), 58], 1], 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), sym("need_w2p"), vec![sym("!="), sym("tab"), 0]],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("blk")],
                                            0,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 16]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 16, sym("blk")],
                                        vec![sym("ret")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("eab"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("em"), sym("eab")]
                                ]
                            ]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("blk"), 4096]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fut_weak_reg_tc",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("fut_obj"), sym("i64")],
                vec![sym("blk"), sym("i64")],
                vec![sym("free_fn"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tab"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]],
                            vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("len"), sym("cap")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("old_bytes"),
                                        sym("i64"),
                                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 32, vec![sym("*"), sym("cap"), 24]], 4095], -4096]
                                    ],
                                    vec![sym("new_bytes"), sym("i64"), vec![sym("shl"), sym("old_bytes"), 1]],
                                    vec![sym("new_cap"), sym("i64"), vec![sym("udiv"), vec![sym("-"), sym("new_bytes"), 32], 24]],
                                    vec![sym("ntab"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("new_bytes"), 3, 34, -1, 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<="), sym("ntab"), 0], vec![sym("u>"), sym("ntab"), -4096]],
                                    vec![sym("ret"), 0]
                                ],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("ntab")],
                                    vec![sym("i64->ptr"), sym("tab")],
                                    vec![sym("+"), 32, vec![sym("*"), sym("len"), 24]]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("tab"), sym("old_bytes")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ntab")], 0, sym("new_cap")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]],
                                    0,
                                    sym("ntab")
                                ],
                                vec![sym("set!"), sym("tab"), sym("ntab")]
                            ]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("tab"), vec![sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("tab"), 0], vec![sym("u>"), sym("tab"), -4096]],
                            vec![sym("ret"), 0]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0, 169],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 16, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 24, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]],
                            0,
                            sym("tab")
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("len2"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]],
                        vec![
                            sym("ep"),
                            sym("ptr"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("+"), sym("tab"), 32], vec![sym("*"), sym("len2"), 24]]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("ep"), 0, sym("fut_obj")],
                    vec![sym("store"), sym("i64"), sym("ep"), 8, sym("blk")],
                    vec![sym("store"), sym("i64"), sym("ep"), 16, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, vec![sym("+"), sym("len2"), 1]],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fut_weak_reg",
            vec![
                vec![sym("fut_obj"), sym("i64")],
                vec![sym("blk"), sym("i64")],
                vec![sym("free_fn"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1s_fut_weak_reg_tc",
                vec![sym("tc-load"), sym("base")],
                sym("fut_obj"),
                sym("blk"),
                sym("free_fn")
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fut_weak_unreg",
            vec![vec![sym("blk"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]],
                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), 32]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("len")],
                        vec![
                            sym("let"),
                            vec![vec![sym("off"), sym("i64"), vec![sym("*"), sym("i"), 24]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], vec![sym("+"), sym("off"), 8]],
                                    sym("blk")
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("last"), sym("i64"), vec![sym("-"), sym("len"), 1]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("i"), sym("last")],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("loff"), sym("i64"), vec![sym("*"), sym("last"), 24]]],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ep")],
                                                sym("off"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("loff")]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ep")],
                                                vec![sym("+"), sym("off"), 8],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], vec![sym("+"), sym("loff"), 8]]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ep")],
                                                vec![sym("+"), sym("off"), 16],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], vec![sym("+"), sym("loff"), 16]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, sym("last")],
                                    vec![sym("ret")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fut_weak_sweep",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]],
                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), 32]],
                        vec![sym("nsz"), sym("i64"), vec![sym("-"), sym("ne"), sym("ns")]],
                        vec![sym("osz"), sym("i64"), vec![sym("-"), sym("oe"), sym("os")]],
                        vec![sym("i"), sym("i64"), 0],
                        vec![sym("w"), sym("i64"), 0],
                        vec![sym("has_old"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("len")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("off"), sym("i64"), vec![sym("*"), sym("i"), 24]],
                                vec![
                                    sym("fobj"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("off")]
                                ],
                                vec![
                                    sym("blk"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], vec![sym("+"), sym("off"), 8]]
                                ],
                                vec![
                                    sym("in_n"),
                                    sym("b1"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("ns"), 0],
                                        vec![sym("u<"), vec![sym("-"), sym("fobj"), sym("ns")], sym("nsz")]
                                    ]
                                ],
                                vec![
                                    sym("in_o"),
                                    sym("b1"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("is_maj"), 0],
                                        vec![sym("!="), sym("os"), 0],
                                        vec![sym("u<"), vec![sym("-"), sym("fobj"), sym("os")], sym("osz")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), sym("in_n"), sym("in_o")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fobj")], 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("moved"), sym("i64"), vec![sym("-"), sym("hdr"), 1]],
                                                vec![sym("woff"), sym("i64"), vec![sym("*"), sym("w"), 24]]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("woff"), sym("moved")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ep")],
                                                vec![sym("+"), sym("woff"), 8],
                                                sym("blk")
                                            ],
                                            vec![sym("set!"), sym("w"), vec![sym("+"), sym("w"), 1]]
                                        ],
                                        vec![sym("call-void"), "rt_w1s_fut_release_blk", sym("blk"), sym("tab")]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("woff"), sym("i64"), vec![sym("*"), sym("w"), 24]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("w"), sym("i")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("woff"), sym("fobj")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ep")],
                                                vec![sym("+"), sym("woff"), 8],
                                                sym("blk")
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("w"), vec![sym("+"), sym("w"), 1]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("os"), 0],
                                            vec![sym("u<"), vec![sym("-"), sym("fobj"), sym("os")], sym("osz")]
                                        ],
                                        vec![sym("set!"), sym("has_old"), 1]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, sym("w")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("is_maj"), 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("tab")],
                            24,
                            vec![sym("shl"), sym("w"), 32]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("!="), sym("has_old"), 0]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("tab")],
                                24,
                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 24], 1]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fut_weak_release_all",
            vec![vec![sym("tc"), sym("i64")], vec![sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8]],
                        vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0]],
                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), 32]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("len")],
                        vec![
                            sym("call-void"),
                            "rt_w1s_fut_release_blk",
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("ep")],
                                vec![sym("+"), vec![sym("*"), sym("i"), 24], 8]
                            ],
                            sym("tab")
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 24, 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("unmap_tab"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("bytes"),
                                    sym("i64"),
                                    vec![sym("and"), vec![sym("+"), vec![sym("+"), 32, vec![sym("*"), sym("cap"), 24]], 4095], -4096]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0, 0],
                            vec![sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fut_weak_unmap_tab",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tab"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 0]],
                        vec![
                            sym("bytes"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), 32, vec![sym("*"), sym("cap"), 24]], 4095], -4096]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0, 0],
                    vec![sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_copy_2gen",
            vec![
                vec![sym("v"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("to_slot"), sym("i64")],
                vec![sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("v"), 7]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("v"), 7]],
                    vec![sym("ret"), sym("v")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("obj"), sym("i64"), vec![sym("and"), sym("v"), -8]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("ns"), 0],
                                vec![sym("u<"), vec![sym("-"), sym("obj"), sym("ns")], vec![sym("-"), sym("ne"), sym("ns")]]
                            ],
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("is_maj"), 0],
                                vec![sym("!="), sym("os"), 0],
                                vec![sym("u<"), vec![sym("-"), sym("obj"), sym("os")], vec![sym("-"), sym("oe"), sym("os")]]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1s_gc_copy_nursery", sym("obj"), sym("tg"), sym("to_slot")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("tg"), 2],
                            vec![sym("or"), vec![sym("!="), sym("is_maj"), 0], vec![sym("=="), sym("os"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("tc-load"), sym("base")]], 69648],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0], 248],
                                    144
                                ],
                                vec![sym("call-void"), "rt_w1s_sbin_mark", vec![sym("-"), sym("obj"), 16]]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_scan_range_2gen",
            vec![
                vec![sym("s_i"), sym("i64")],
                vec![sym("e_i"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("to_slot"), sym("i64")],
                vec![sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), sym("s_i")]],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("cur"), sym("e_i")],
                    vec![
                        sym("let"),
                        vec![vec![sym("ov"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("ov"), 7], 0], vec![sym("!="), sym("ov"), 7]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("nv"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1s_gc_copy_2gen",
                                            sym("ov"),
                                            sym("ns"),
                                            sym("ne"),
                                            sym("os"),
                                            sym("oe"),
                                            sym("to_slot"),
                                            sym("is_maj")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("nv"), sym("ov")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("nv")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_scan_obj_2gen",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("to_slot"), sym("i64")],
                vec![sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0]],
                    vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]],
                    vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sub"), 8],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("ov0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8]],
                            vec![sym("ov1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("and"), sym("ov0"), 7], 0],
                                vec![sym("!="), sym("ov0"), 7]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("nv0"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1s_gc_copy_2gen",
                                            sym("ov0"),
                                            sym("ns"),
                                            sym("ne"),
                                            sym("os"),
                                            sym("oe"),
                                            sym("to_slot"),
                                            sym("is_maj")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("nv0"), sym("ov0")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8, sym("nv0")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("and"), sym("ov1"), 7], 0],
                                vec![sym("!="), sym("ov1"), 7]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("nv1"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_w1s_gc_copy_2gen",
                                            sym("ov1"),
                                            sym("ns"),
                                            sym("ne"),
                                            sym("os"),
                                            sym("oe"),
                                            sym("to_slot"),
                                            sym("is_maj")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("nv1"), sym("ov1")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 16, sym("nv1")]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("+"), sym("p"), 24]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("next"), sym("i64"), vec![sym("+"), sym("p"), sym("totb")]]],
                    vec![sym("if"), vec![sym("=="), sym("sub"), 16], vec![sym("ret"), sym("next")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 104],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8]]],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                vec![sym("+"), sym("p"), 16],
                                vec![sym("+"), sym("p"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ],
                            vec![sym("ret"), sym("next")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 32],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                vec![sym("+"), sym("p"), 32],
                                sym("next"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ],
                            vec![sym("ret"), sym("next")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("shr"), 38305832, vec![sym("shr"), sym("sub"), 3]], 1], 0],
                        vec![
                            sym("call-void"),
                            "rt_w1s_gc_scan_range_2gen",
                            vec![sym("+"), sym("p"), 8],
                            vec![sym("+"), sym("p"), 16],
                            sym("ns"),
                            sym("ne"),
                            sym("os"),
                            sym("oe"),
                            sym("to_slot"),
                            sym("is_maj")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 168],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                vec![sym("+"), sym("p"), 16],
                                vec![sym("+"), sym("p"), 24],
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sub"), 232],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_2gen",
                                    vec![sym("+"), sym("p"), 16],
                                    sym("next"),
                                    sym("ns"),
                                    sym("ne"),
                                    sym("os"),
                                    sym("oe"),
                                    sym("to_slot"),
                                    sym("is_maj")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("next")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_copy_nursery",
            vec![vec![sym("obj"), sym("i64")], vec![sym("tg"), sym("i64")], vec![sym("to_slot"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("obj")]],
                    vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                    vec![sym("ret"), vec![sym("or"), vec![sym("-"), sym("hdr"), 1], sym("tg")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]],
                        vec![
                            sym("dst"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                        ],
                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("dst")]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("to_slot")],
                        0,
                        vec![sym("+"), sym("dst"), sym("totb")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("totb"), 24],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                            vec![sym("store"), sym("i64"), sym("dp"), 8, vec![sym("load"), sym("i64"), sym("op"), 8]],
                            vec![sym("store"), sym("i64"), sym("dp"), 16, vec![sym("load"), sym("i64"), sym("op"), 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("totb"), 16],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                                vec![sym("store"), sym("i64"), sym("dp"), 8, vec![sym("load"), sym("i64"), sym("op"), 8]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("totb"), 32],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                                    vec![sym("store"), sym("i64"), sym("dp"), 8, vec![sym("load"), sym("i64"), sym("op"), 8]],
                                    vec![sym("store"), sym("i64"), sym("dp"), 16, vec![sym("load"), sym("i64"), sym("op"), 16]],
                                    vec![sym("store"), sym("i64"), sym("dp"), 24, vec![sym("load"), sym("i64"), sym("op"), 24]]
                                ],
                                vec![sym("memcpy"), sym("dp"), sym("op"), sym("totb")]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("op"), 0, vec![sym("or"), sym("dst"), 1]],
                    vec![sym("ret"), vec![sym("or"), sym("dst"), sym("tg")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_scan_range_minor",
            vec![
                vec![sym("s_i"), sym("i64")],
                vec![sym("e_i"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("nsz"), sym("i64")],
                vec![sym("to_slot"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), sym("s_i")]],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("cur"), sym("e_i")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ov"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("ov"), 7]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("tg"), 0],
                                vec![sym("u<"), vec![sym("-"), sym("ov"), sym("ns")], sym("nsz")]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("cur")],
                                0,
                                vec![
                                    sym("call"),
                                    "rt_w1s_gc_copy_nursery",
                                    vec![sym("and"), sym("ov"), -8],
                                    sym("tg"),
                                    sym("to_slot")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_scan_obj_minor",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("nsz"), sym("i64")],
                vec![sym("to_slot"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 0]],
                    vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sub"), 8],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ov0"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 8]],
                            vec![sym("tg0"), sym("i64"), vec![sym("and"), sym("ov0"), 7]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("tg0"), 0],
                                vec![sym("u<"), vec![sym("-"), sym("ov0"), sym("ns")], sym("nsz")]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("pp"),
                                8,
                                vec![
                                    sym("call"),
                                    "rt_w1s_gc_copy_nursery",
                                    vec![sym("and"), sym("ov0"), -8],
                                    sym("tg0"),
                                    sym("to_slot")
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("ov1"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 16]],
                                vec![sym("tg1"), sym("i64"), vec![sym("and"), sym("ov1"), 7]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("tg1"), 0],
                                    vec![sym("u<"), vec![sym("-"), sym("ov1"), sym("ns")], sym("nsz")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("pp"),
                                    16,
                                    vec![
                                        sym("call"),
                                        "rt_w1s_gc_copy_nursery",
                                        vec![sym("and"), sym("ov1"), -8],
                                        sym("tg1"),
                                        sym("to_slot")
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("+"), sym("p"), 24]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("next"), sym("i64"), vec![sym("+"), sym("p"), vec![sym("shr"), sym("hdr"), 8]]]],
                    vec![sym("if"), vec![sym("=="), sym("sub"), 16], vec![sym("ret"), sym("next")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 104],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp"), 8]]],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                vec![sym("+"), sym("p"), 16],
                                vec![sym("+"), sym("p"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ],
                            vec![sym("ret"), sym("next")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 32],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                vec![sym("+"), sym("p"), 32],
                                sym("next"),
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ],
                            vec![sym("ret"), sym("next")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("shr"), 38305832, vec![sym("shr"), sym("sub"), 3]], 1], 0],
                        vec![
                            sym("call-void"),
                            "rt_w1s_gc_scan_range_minor",
                            vec![sym("+"), sym("p"), 8],
                            vec![sym("+"), sym("p"), 16],
                            sym("ns"),
                            sym("nsz"),
                            sym("to_slot")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 168],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                vec![sym("+"), sym("p"), 16],
                                vec![sym("+"), sym("p"), 24],
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sub"), 232],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_minor",
                                    vec![sym("+"), sym("p"), 16],
                                    sym("next"),
                                    sym("ns"),
                                    sym("nsz"),
                                    sym("to_slot")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("next")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_scan_all_roots_minor",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("nsz"), sym("i64")],
                vec![sym("to_slot"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur_fp"), sym("i64"), vec![sym("fp-get")]]],
                vec![
                    sym("while"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("cur_fp"), 0],
                        vec![sym("=="), vec![sym("and"), sym("cur_fp"), 7], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("nslots"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur_fp"), 8]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">"), sym("nslots"), 0], vec![sym("<"), sym("nslots"), 65536]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("s_beg"),
                                        sym("i64"),
                                        vec![sym("-"), sym("cur_fp"), vec![sym("*"), vec![sym("+"), sym("nslots"), 1], 8]]
                                    ],
                                    vec![sym("s_end"), sym("i64"), vec![sym("-"), sym("cur_fp"), 8]]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_minor",
                                    sym("s_beg"),
                                    sym("s_end"),
                                    sym("ns"),
                                    sym("nsz"),
                                    sym("to_slot")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur_fp"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_fp")], 0]
                    ]
                ]
            ],
            vec![
                sym("call-void"),
                "rt_w1s_gc_scan_range_minor",
                vec![sym("+"), sym("tc"), 232],
                vec![sym("+"), sym("tc"), 264],
                sym("ns"),
                sym("nsz"),
                sym("to_slot")
            ],
            vec![
                sym("call-void"),
                "rt_w1s_gc_scan_range_minor",
                vec![sym("+"), sym("tc"), 65480],
                vec![sym("+"), sym("tc"), 65488],
                sym("ns"),
                sym("nsz"),
                sym("to_slot")
            ],
            vec![
                sym("call-void"),
                "rt_w1s_gc_scan_range_minor",
                vec![sym("+"), sym("tc"), 69744],
                vec![sym("+"), sym("tc"), 69800],
                sym("ns"),
                sym("nsz"),
                sym("to_slot")
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("jrs"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 280]], 0]
                    ],
                    vec![
                        sym("jre"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 288]], 0]
                    ],
                    vec![
                        sym("jrs2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 480]], 0]
                    ],
                    vec![
                        sym("jre2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 488]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("jrs"), 0], vec![sym("u<"), sym("jrs"), sym("jre")]],
                    vec![
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_minor",
                        sym("jrs"),
                        sym("jre"),
                        sym("ns"),
                        sym("nsz"),
                        sym("to_slot")
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("jrs2"), 0], vec![sym("u<"), sym("jrs2"), sym("jre2")]],
                    vec![
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_minor",
                        sym("jrs2"),
                        sym("jre2"),
                        sym("ns"),
                        sym("nsz"),
                        sym("to_slot")
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("jnode"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]], 0]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("jnode"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cs"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554408]], 0]
                                ],
                                vec![
                                    sym("ce"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554416]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u<"), sym("cs"), sym("ce")],
                                    vec![sym("!="), sym("cs"), sym("jrs")],
                                    vec![sym("!="), sym("cs"), sym("jrs2")]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_minor",
                                    sym("cs"),
                                    sym("ce"),
                                    sym("ns"),
                                    sym("nsz"),
                                    sym("to_slot")
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("jnode"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554424]], 0]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("eargc"), sym("i64"), vec![sym("tc-load"), sym("extra-argc")]]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("eargc"), 0],
                    vec![
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_minor",
                        vec![sym("+"), sym("tc"), 512],
                        vec![sym("+"), sym("tc"), vec![sym("+"), 512, vec![sym("*"), sym("eargc"), 8]]],
                        sym("ns"),
                        sym("nsz"),
                        sym("to_slot")
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("non-main")], 0],
                vec![
                    sym("progn"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sr_s"), sym("i64"), vec![sym("sym-addr"), "rt_static_roots_start"]],
                            vec![sym("sr_e"), sym("i64"), vec![sym("sym-addr"), "rt_static_roots_end"]],
                            vec![sym("mg_s"), sym("i64"), vec![sym("sym-addr"), "xa_mut_globals_start"]],
                            vec![sym("mg_e"), sym("i64"), vec![sym("sym-addr"), "xa_mut_globals_end"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("sr_s"), sym("sr_e")],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                sym("sr_s"),
                                sym("sr_e"),
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("mg_s"), sym("mg_e")],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                sym("mg_s"),
                                sym("mg_e"),
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("cg_s"), sym("i64"), vec![sym("sym-addr"), "xa_const_globals_start"]],
                                vec![sym("cg_e"), sym("i64"), vec![sym("sym-addr"), "xa_const_globals_end"]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("cg_s"), sym("cg_e")],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_minor",
                                    sym("cg_s"),
                                    sym("cg_e"),
                                    sym("ns"),
                                    sym("nsz"),
                                    sym("to_slot")
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("rcnt"), sym("i64"), vec![sym("tc-load"), sym("remset-count")]],
                    vec![sym("rbuf"), sym("i64"), vec![sym("tc-load"), sym("remset-buf")]],
                    vec![sym("ri"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("rbuf"), 0], vec![sym(">"), sym("rcnt"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("ri"), sym("rcnt")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("slot_addr"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("slot_addr"), 1], 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("wob"), sym("i64"), vec![sym("-"), sym("slot_addr"), 1]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("=="),
                                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wob")], 0], 1],
                                            0
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("_wnx"),
                                                    sym("i64"),
                                                    vec![sym("call"), "rt_w1s_gc_scan_obj_minor", sym("wob"), sym("ns"), sym("nsz"), sym("to_slot")]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("_wnx"), 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("ov"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_addr")], 0]
                                        ],
                                        vec![sym("tg"), sym("i64"), vec![sym("and"), sym("ov"), 7]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("tg"), 0], vec![sym("!="), sym("ov"), 7]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("obj"), sym("i64"), vec![sym("-"), sym("ov"), sym("tg")]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), vec![sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("slot_addr")],
                                                    0,
                                                    vec![sym("call"), "rt_w1s_gc_copy_nursery", sym("obj"), sym("tg"), sym("to_slot")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_sweep_syms_2gen",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("prev_addr"), sym("i64"), vec![sym("+"), sym("tc"), 104]],
                    vec![sym("cur"), sym("i64"), vec![sym("tc-load"), sym("weak-sym-head")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("nxt"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 24]], 0]
                            ],
                            vec![
                                sym("in_col"),
                                sym("b1"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("ns"), 0],
                                        vec![sym("u>="), sym("cur"), sym("ns")],
                                        vec![sym("u<"), sym("cur"), sym("ne")]
                                    ],
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("is_maj"), 0],
                                        vec![sym("!="), sym("os"), 0],
                                        vec![sym("u>="), sym("cur"), sym("os")],
                                        vec![sym("u<"), sym("cur"), sym("oe")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            sym("in_col"),
                            vec![
                                sym("let"),
                                vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("moved"), sym("i64"), vec![sym("-"), sym("hdr"), 1]]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev_addr")], 0, sym("moved")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("moved"), 24]],
                                            0,
                                            sym("nxt")
                                        ],
                                        vec![sym("set!"), sym("prev_addr"), vec![sym("+"), sym("moved"), 24]]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev_addr")], 0, sym("nxt")],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("wsp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_weak_swept"]]]],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                sym("wsp"),
                                                0,
                                                vec![sym("+"), vec![sym("load"), sym("i64"), sym("wsp"), 0], 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("prev_addr"), vec![sym("+"), sym("cur"), 24]]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                        0
                    ],
                    0
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("dirty"), sym("i64"), vec![sym("tc-load"), sym("weak-sym-dirty")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("dirty"), 1], 0],
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("is_maj"), 0],
                                vec![sym("!="), vec![sym("and"), sym("dirty"), 2], 0]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("bkts"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                                ],
                                vec![sym("bkt"), sym("i64"), 0],
                                vec![sym("any_surv"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("bkt"), 16384],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("pa"), sym("i64"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("bkt"), 3]]],
                                        vec![sym("scur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("scur"), 0],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("snxt"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("scur"), 24]], 0]
                                                ],
                                                vec![
                                                    sym("in_col"),
                                                    sym("b1"),
                                                    vec![
                                                        sym("or"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("ns"), 0],
                                                            vec![sym("u>="), sym("scur"), sym("ns")],
                                                            vec![sym("u<"), sym("scur"), sym("ne")]
                                                        ],
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("is_maj"), 0],
                                                            vec![sym("!="), sym("os"), 0],
                                                            vec![sym("u>="), sym("scur"), sym("os")],
                                                            vec![sym("u<"), sym("scur"), sym("oe")]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                sym("in_col"),
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scur")], 0]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("moved"), sym("i64"), vec![sym("-"), sym("hdr"), 1]]],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("moved")],
                                                            vec![
                                                                sym("store"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), sym("moved"), 24]],
                                                                0,
                                                                sym("snxt")
                                                            ],
                                                            vec![sym("set!"), sym("pa"), vec![sym("+"), sym("moved"), 24]],
                                                            vec![sym("set!"), sym("any_surv"), 1]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("snxt")],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("wsp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_weak_swept"]]]],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    sym("wsp"),
                                                                    0,
                                                                    vec![sym("+"), vec![sym("load"), sym("i64"), sym("wsp"), 0], 1]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("pa"), vec![sym("+"), sym("scur"), 24]]
                                            ],
                                            vec![sym("set!"), sym("scur"), sym("snxt")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("bkt"), vec![sym("+"), sym("bkt"), 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("is_maj"), 0],
                                vec![
                                    sym("tc-store"),
                                    sym("weak-sym-dirty"),
                                    vec![sym("if"), vec![sym("!="), sym("any_surv"), 0], 2, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("old-start")], 0],
                                    vec![
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        vec![sym("if"), vec![sym("!="), sym("any_surv"), 0], 1, 0]
                                    ],
                                    vec![
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("!="), sym("any_surv"), 0],
                                                vec![sym("!="), vec![sym("and"), sym("dirty"), 2], 0]
                                            ],
                                            2,
                                            0
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_scan_obj",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("from_s"), sym("i64")],
                vec![sym("from_e"), sym("i64")],
                vec![sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1s_gc_scan_obj_2gen",
                sym("p"),
                sym("from_s"),
                sym("from_e"),
                0,
                0,
                sym("to_ptr_slot"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_scan_all_roots",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("to_slot"), sym("i64")],
                vec![sym("is_maj"), sym("i64")],
                vec![sym("scan_rem"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur_fp"), sym("i64"), vec![sym("fp-get")]]],
                vec![
                    sym("while"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("cur_fp"), 0],
                        vec![sym("=="), vec![sym("and"), sym("cur_fp"), 7], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("nslots"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur_fp"), 8]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">"), sym("nslots"), 0], vec![sym("<"), sym("nslots"), 65536]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("s_beg"),
                                        sym("i64"),
                                        vec![sym("-"), sym("cur_fp"), vec![sym("*"), vec![sym("+"), sym("nslots"), 1], 8]]
                                    ],
                                    vec![sym("s_end"), sym("i64"), vec![sym("-"), sym("cur_fp"), 8]]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_2gen",
                                    sym("s_beg"),
                                    sym("s_end"),
                                    sym("ns"),
                                    sym("ne"),
                                    sym("os"),
                                    sym("oe"),
                                    sym("to_slot"),
                                    sym("is_maj")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur_fp"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_fp")], 0]
                    ]
                ]
            ],
            vec![
                sym("call-void"),
                "rt_w1s_gc_scan_range_2gen",
                vec![sym("+"), sym("tc"), 232],
                vec![sym("+"), sym("tc"), 264],
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                sym("is_maj")
            ],
            vec![
                sym("call-void"),
                "rt_w1s_gc_scan_range_2gen",
                vec![sym("+"), sym("tc"), 65480],
                vec![sym("+"), sym("tc"), 65488],
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                sym("is_maj")
            ],
            vec![
                sym("call-void"),
                "rt_w1s_gc_scan_range_2gen",
                vec![sym("+"), sym("tc"), 69744],
                vec![sym("+"), sym("tc"), 69800],
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                sym("is_maj")
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("jrs"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 280]], 0]
                    ],
                    vec![
                        sym("jre"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 288]], 0]
                    ],
                    vec![
                        sym("jrs2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 480]], 0]
                    ],
                    vec![
                        sym("jre2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 488]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("jrs"), 0], vec![sym("u<"), sym("jrs"), sym("jre")]],
                    vec![
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_2gen",
                        sym("jrs"),
                        sym("jre"),
                        sym("ns"),
                        sym("ne"),
                        sym("os"),
                        sym("oe"),
                        sym("to_slot"),
                        sym("is_maj")
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("jrs2"), 0], vec![sym("u<"), sym("jrs2"), sym("jre2")]],
                    vec![
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_2gen",
                        sym("jrs2"),
                        sym("jre2"),
                        sym("ns"),
                        sym("ne"),
                        sym("os"),
                        sym("oe"),
                        sym("to_slot"),
                        sym("is_maj")
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("jnode"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]], 0]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("jnode"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cs"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554408]], 0]
                                ],
                                vec![
                                    sym("ce"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554416]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("u<"), sym("cs"), sym("ce")],
                                    vec![sym("!="), sym("cs"), sym("jrs")],
                                    vec![sym("!="), sym("cs"), sym("jrs2")]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_2gen",
                                    sym("cs"),
                                    sym("ce"),
                                    sym("ns"),
                                    sym("ne"),
                                    sym("os"),
                                    sym("oe"),
                                    sym("to_slot"),
                                    sym("is_maj")
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("jnode"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554424]], 0]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("eargc"), sym("i64"), vec![sym("tc-load"), sym("extra-argc")]]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("eargc"), 0],
                    vec![
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_2gen",
                        vec![sym("+"), sym("tc"), 512],
                        vec![sym("+"), sym("tc"), vec![sym("+"), 512, vec![sym("*"), sym("eargc"), 8]]],
                        sym("ns"),
                        sym("ne"),
                        sym("os"),
                        sym("oe"),
                        sym("to_slot"),
                        sym("is_maj")
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("non-main")], 0],
                vec![
                    sym("progn"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sr_s"), sym("i64"), vec![sym("sym-addr"), "rt_static_roots_start"]],
                            vec![sym("sr_e"), sym("i64"), vec![sym("sym-addr"), "rt_static_roots_end"]],
                            vec![sym("mg_s"), sym("i64"), vec![sym("sym-addr"), "xa_mut_globals_start"]],
                            vec![sym("mg_e"), sym("i64"), vec![sym("sym-addr"), "xa_mut_globals_end"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("sr_s"), sym("sr_e")],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                sym("sr_s"),
                                sym("sr_e"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("mg_s"), sym("mg_e")],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                sym("mg_s"),
                                sym("mg_e"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("cg_s"), sym("i64"), vec![sym("sym-addr"), "xa_const_globals_start"]],
                                vec![sym("cg_e"), sym("i64"), vec![sym("sym-addr"), "xa_const_globals_end"]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("cg_s"), sym("cg_e")],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_2gen",
                                    sym("cg_s"),
                                    sym("cg_e"),
                                    sym("ns"),
                                    sym("ne"),
                                    sym("os"),
                                    sym("oe"),
                                    sym("to_slot"),
                                    sym("is_maj")
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("scan_rem"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("rcnt"), sym("i64"), vec![sym("tc-load"), sym("remset-count")]],
                        vec![sym("rbuf"), sym("i64"), vec![sym("tc-load"), sym("remset-buf")]],
                        vec![sym("ri"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("rbuf"), 0], vec![sym(">"), sym("rcnt"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("ri"), sym("rcnt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("slot_addr"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("slot_addr"), 1], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("wob"), sym("i64"), vec![sym("-"), sym("slot_addr"), 1]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("is_maj"), 0],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wob")], 0], 1],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("_wnx"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_w1s_gc_scan_obj_2gen",
                                                            sym("wob"),
                                                            sym("ns"),
                                                            sym("ne"),
                                                            sym("os"),
                                                            sym("oe"),
                                                            sym("to_slot"),
                                                            sym("is_maj")
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("_wnx"), 0]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("ov"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_addr")], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("ov"), 7], 0], vec![sym("!="), sym("ov"), 7]],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("nv"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_w1s_gc_copy_2gen",
                                                            sym("ov"),
                                                            sym("ns"),
                                                            sym("ne"),
                                                            sym("os"),
                                                            sym("oe"),
                                                            sym("to_slot"),
                                                            sym("is_maj")
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("nv"), sym("ov")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot_addr")], 0, sym("nv")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_run",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("sz0"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                    vec![
                        sym("nsz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sz0"), 0],
                            vec![sym("if"), vec![sym("u>"), sym("ne"), sym("ns")], vec![sym("-"), sym("ne"), sym("ns")], 65536],
                            sym("sz0")
                        ]
                    ],
                    vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                    vec![
                        sym("used_n"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>="), sym("cur_hp"), sym("ns")]],
                            vec![sym("-"), sym("cur_hp"), sym("ns")],
                            0
                        ]
                    ],
                    vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                    vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]],
                    vec![sym("ob"), sym("i64"), vec![sym("tc-load"), sym("old-bump")]],
                    vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                    vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]],
                    vec![sym("maj_req"), sym("i64"), vec![sym("tc-load"), sym("is-major")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("maj_req"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0],
                                0
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("sb_bytes"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]], 0]
                                    ],
                                    vec![
                                        sym("sb_cnt"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]], 0]
                                    ],
                                    vec![
                                        sym("sb_thresh"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym("u>"), sym("nsz"), 16777216], sym("nsz"), 16777216]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u>="), sym("sb_bytes"), sym("sb_thresh")],
                                        vec![sym("u>="), sym("sb_cnt"), 128]
                                    ],
                                    vec![sym("set!"), sym("maj_req"), 1]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ftab"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("=="), sym("maj_req"), 0], vec![sym("!="), sym("ftab"), 0]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("flen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ftab")], 8]],
                                        vec![sym("fhd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ftab")], 24]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![
                                                sym("and"),
                                                vec![sym(">="), sym("flen"), 64],
                                                vec![sym(">="), sym("flen"), vec![sym("shl"), vec![sym("shr"), sym("fhd"), 32], 1]]
                                            ],
                                            vec![sym(">="), vec![sym("and"), sym("fhd"), 4294967295], 64]
                                        ],
                                        vec![sym("set!"), sym("maj_req"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("tc-store"),
                    sym("gc-bytes-alloc"),
                    vec![sym("+"), vec![sym("tc-load"), sym("gc-bytes-alloc")], sym("used_n")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("os"), 0],
                        vec![sym("!="), sym("ns"), 0],
                        vec![sym("=="), sym("maj_req"), 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("init_osz"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                                        vec![sym("u>="), sym("nsz"), 1048576]
                                    ],
                                    vec![sym("shl"), sym("nsz"), 1],
                                    vec![sym("if"), vec![sym("u<"), sym("nsz"), 65536], 65536, sym("nsz")]
                                ]
                            ],
                            vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("init_osz"), 3, 34, -1, 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                            vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                        ],
                        vec![sym("tc-store"), sym("old-start"), sym("m")],
                        vec![sym("tc-store"), sym("old-bump"), sym("m")],
                        vec![sym("tc-store"), sym("old-end"), vec![sym("+"), sym("m"), sym("init_osz")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("semi-size")], 0],
                            vec![sym("tc-store"), sym("semi-size"), sym("init_osz")]
                        ],
                        vec![sym("set!"), sym("os"), sym("m")],
                        vec![sym("set!"), sym("ob"), sym("m")],
                        vec![sym("set!"), sym("oe"), vec![sym("+"), sym("m"), sym("init_osz")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("os"), 0], vec![sym("=="), sym("ns"), 0]],
                    vec![
                        sym("let"),
                        vec![vec![sym("to_s"), sym("i64"), sym("alt_s")], vec![sym("to_e"), sym("i64"), sym("alt_e")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("to_s"), 0],
                                vec![sym("u<"), vec![sym("-"), sym("to_e"), sym("to_s")], sym("nsz")]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("to_s"), 0], vec![sym("u>"), sym("to_e"), sym("to_s")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("to_s"), vec![sym("-"), sym("to_e"), sym("to_s")]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("nsz"), 3, 34, -1, 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                                    ],
                                    vec![sym("set!"), sym("to_s"), sym("m")],
                                    vec![sym("set!"), sym("to_e"), vec![sym("+"), sym("m"), sym("nsz")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("to_slot"), sym("i64"), vec![sym("+"), sym("tc"), 56]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0, sym("to_s")],
                            vec![
                                sym("let"),
                                vec![vec![sym("new_hp"), sym("i64"), sym("to_s")]],
                                vec![sym("tc-store"), sym("nursery-start"), sym("to_s")],
                                vec![sym("tc-store"), sym("nursery-end"), sym("to_e")],
                                vec![sym("tc-store"), sym("nursery-size"), vec![sym("-"), sym("to_e"), sym("to_s")]],
                                vec![sym("tc-store"), sym("old-alt-start"), sym("ns")],
                                vec![sym("tc-store"), sym("old-alt-end"), sym("ne")],
                                vec![sym("tc-store"), sym("old-bump"), 0],
                                vec![sym("tc-store"), sym("is-major"), 0],
                                vec![sym("tc-store"), sym("remset-count"), 0],
                                vec![
                                    sym("tc-store"),
                                    sym("gc-minor-cnt"),
                                    vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], 1]
                                ],
                                vec![sym("tc-store"), sym("gc-bytes-live"), vec![sym("-"), sym("new_hp"), sym("to_s")]],
                                vec![sym("hp-set"), sym("new_hp")],
                                vec![sym("hl-set"), sym("to_e")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]],
                                            0,
                                            sym("to_e")
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]],
                                            0,
                                            sym("new_hp")
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]],
                                            0,
                                            sym("new_hp")
                                        ]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_w1s_sync_arenas", sym("tc"), sym("new_hp")],
                                vec![sym("ret")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("maj_req"), 0],
                        vec![sym("!="), sym("ns"), 0],
                        vec![sym("!="), sym("os"), 0],
                        vec![sym("u<="), vec![sym("+"), sym("ob"), sym("used_n")], sym("oe")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("to_slot"), sym("i64"), vec![sym("+"), sym("tc"), 56]],
                            vec![sym("scan_s"), sym("i64"), sym("ob")],
                            vec![sym("nsz_cur"), sym("i64"), vec![sym("-"), sym("ne"), sym("ns")]]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1s_gc_scan_all_roots_minor",
                            sym("tc"),
                            sym("ns"),
                            sym("nsz_cur"),
                            sym("to_slot")
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("scan"), sym("i64"), sym("scan_s")]],
                            vec![
                                sym("while"),
                                vec![
                                    sym("u<"),
                                    sym("scan"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("scan"),
                                    vec![
                                        sym("call"),
                                        "rt_w1s_gc_scan_obj_minor",
                                        sym("scan"),
                                        sym("ns"),
                                        sym("nsz_cur"),
                                        sym("to_slot")
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1s_gc_sweep_syms_2gen", sym("tc"), sym("ns"), sym("ne"), 0, 0, 0],
                        vec![
                            sym("call-void"),
                            "rt_w1s_fut_weak_sweep",
                            sym("tc"),
                            sym("ns"),
                            sym("ne"),
                            sym("os"),
                            sym("oe"),
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("new_ob"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                                ]
                            ],
                            vec![sym("tc-store"), sym("remset-count"), 0],
                            vec![
                                sym("tc-store"),
                                sym("gc-minor-cnt"),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], 1]
                            ],
                            vec![sym("tc-store"), sym("gc-bytes-live"), vec![sym("-"), sym("new_ob"), sym("os")]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("alt_s"), 0],
                                    vec![sym("!="), sym("alt_s"), sym("os")],
                                    vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), vec![sym("-"), sym("alt_e"), sym("alt_s")], sym("nsz")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_w1s_nursery_unmap", sym("ns"), sym("ne")],
                                            vec![sym("set!"), sym("ns"), sym("alt_s")],
                                            vec![sym("set!"), sym("ne"), sym("alt_e")],
                                            vec![sym("tc-store"), sym("nursery-start"), sym("alt_s")],
                                            vec![sym("tc-store"), sym("nursery-end"), sym("alt_e")],
                                            vec![sym("tc-store"), sym("nursery-size"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                                        ],
                                        vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                                    ],
                                    vec![sym("tc-store"), sym("old-alt-start"), 0],
                                    vec![sym("tc-store"), sym("old-alt-end"), 0]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("soft_end"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("soft_end"), sym("ne")],
                                    vec![sym("tc-store"), sym("nursery-end"), sym("soft_end")]
                                ],
                                vec![sym("set!"), sym("ne"), sym("soft_end")]
                            ],
                            vec![sym("hp-set"), sym("ns")],
                            vec![sym("hl-set"), sym("ne")],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0, sym("ne")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0, sym("ns")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]], 0, sym("ns")]
                                ]
                            ],
                            vec![sym("call-void"), "rt_w1s_sync_arenas", sym("tc"), sym("ns")],
                            vec![sym("ret")]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("old_used"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>="), sym("ob"), sym("os")], vec![sym("-"), sym("ob"), sym("os")], 0]
                        ],
                        vec![
                            sym("extra_need"),
                            sym("i64"),
                            vec![sym("if"), vec![sym(">"), sym("maj_req"), 1], sym("maj_req"), 0]
                        ],
                        vec![
                            sym("need0"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("+"), sym("old_used"), sym("used_n")], sym("extra_need")],
                                4096
                            ]
                        ],
                        vec![sym("room"), sym("i64"), vec![sym("call"), "rt_w1s_req_room", sym("extra_need")]],
                        vec![
                            sym("need"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>"), sym("room"), sym("need0")], sym("room"), sym("need0")]
                        ],
                        vec![sym("semi0"), sym("i64"), vec![sym("tc-load"), sym("semi-size")]],
                        vec![
                            sym("new_sz"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("u<"), vec![sym("+"), sym("semi0"), sym("nsz")], 65536],
                                65536,
                                vec![sym("+"), sym("semi0"), sym("nsz")]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u<"), sym("new_sz"), sym("need")],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("new_sz"), 4294967296],
                            vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                        ],
                        vec![sym("set!"), sym("new_sz"), vec![sym("shl"), sym("new_sz"), 1]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("new_old"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("new_old"), 0], vec![sym("u>"), sym("new_old"), -4096]],
                            vec![
                                sym("let"),
                                vec![vec![sym("min_sz"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("need0"), 4095], -4096]]],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("min_sz"), sym("new_sz")],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("new_sz"), sym("min_sz")],
                                        vec![sym("set!"), sym("new_old"), vec![sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("new_old"), 0], vec![sym("u>"), sym("new_old"), -4096]],
                            vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tmp_slot"), sym("ptr"), vec![sym("alloca"), 8]],
                                vec![sym("to_slot"), sym("i64"), vec![sym("ptr->i64"), sym("tmp_slot")]]
                            ],
                            vec![sym("store"), sym("i64"), sym("tmp_slot"), 0, sym("new_old")],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_scan_all_roots",
                                sym("tc"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                1,
                                0
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("scan"), sym("i64"), sym("new_old")]],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("u<"),
                                        sym("scan"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("scan"),
                                        vec![
                                            sym("call"),
                                            "rt_w1s_gc_scan_obj_2gen",
                                            sym("scan"),
                                            sym("ns"),
                                            sym("ne"),
                                            sym("os"),
                                            sym("oe"),
                                            sym("to_slot"),
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1s_gc_sweep_syms_2gen",
                                sym("tc"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                1
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1s_fut_weak_sweep",
                                sym("tc"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                1
                            ],
                            vec![sym("call-void"), "rt_w1s_sbin_sweep", sym("tc")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("final_to"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                                ],
                                vec![sym("tc-store"), sym("old-start"), sym("new_old")],
                                vec![sym("tc-store"), sym("old-end"), vec![sym("+"), sym("new_old"), sym("new_sz")]],
                                vec![sym("tc-store"), sym("old-bump"), sym("final_to")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("live_o"), sym("i64"), vec![sym("-"), sym("final_to"), sym("new_old")]],
                                        vec![sym("s_need"), sym("i64"), vec![sym("shl"), sym("live_o"), 1]],
                                        vec![
                                            sym("s_cur"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("=="), sym("semi0"), 0], sym("new_sz"), sym("semi0")]
                                        ]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("u<="), sym("s_cur"), sym("s_need")],
                                        vec![sym("set!"), sym("s_cur"), vec![sym("shl"), sym("s_cur"), 1]]
                                    ],
                                    vec![sym("tc-store"), sym("semi-size"), sym("s_cur")],
                                    vec![sym("tc-store"), sym("gc-bytes-live"), sym("live_o")]
                                ],
                                vec![sym("tc-store"), sym("remset-count"), 0],
                                vec![sym("tc-store"), sym("is-major"), 0],
                                vec![
                                    sym("tc-store"),
                                    sym("gc-major-cnt"),
                                    vec![sym("+"), vec![sym("tc-load"), sym("gc-major-cnt")], 1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("alt_s"), 0],
                                        vec![sym("!="), sym("alt_s"), sym("os")],
                                        vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("ns"), 0],
                                            vec![sym("u>"), vec![sym("-"), sym("alt_e"), sym("alt_s")], sym("nsz")]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_w1s_nursery_unmap", sym("ns"), sym("ne")],
                                            vec![sym("set!"), sym("ns"), sym("alt_s")],
                                            vec![sym("set!"), sym("ne"), sym("alt_e")],
                                            vec![sym("tc-store"), sym("nursery-start"), sym("alt_s")],
                                            vec![sym("tc-store"), sym("nursery-end"), sym("alt_e")],
                                            vec![sym("tc-store"), sym("nursery-size"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                                        ],
                                        vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                                    ]
                                ],
                                vec![sym("tc-store"), sym("old-alt-start"), 0],
                                vec![sym("tc-store"), sym("old-alt-end"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("ns"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("ne"), vec![sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]],
                                        vec![sym("tc-store"), sym("nursery-end"), sym("ne")],
                                        vec![sym("hp-set"), sym("ns")],
                                        vec![sym("hl-set"), sym("ne")],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]], 0, sym("ne")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0, sym("ns")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]], 0, sym("ns")]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_w1s_sync_arenas", sym("tc"), sym("ns")]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("ysz"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("!="), sym("ns"), 0], vec![sym("-"), sym("ne"), sym("ns")], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1s_old_trim",
                                        sym("new_old"),
                                        sym("new_sz"),
                                        vec![sym("-"), sym("final_to"), sym("new_old")],
                                        sym("extra_need"),
                                        sym("ysz")
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_req_room",
            vec![vec![sym("req"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("req"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![vec![sym("r4"), sym("i64"), vec![sym("shl"), sym("req"), 2]]],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 320]],
                            0
                        ],
                        2
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cap"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    sym("req"),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 336]],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("if"), vec![sym("u<"), sym("cap"), sym("r4")], sym("cap"), sym("r4")]]
                    ]
                ],
                vec![sym("ret"), sym("r4")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_old_trim",
            vec![
                vec![sym("new_old"), sym("i64")],
                vec![sym("new_sz"), sym("i64")],
                vec![sym("live_o"), sym("i64")],
                vec![sym("req"), sym("i64")],
                vec![sym("young"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("nsz"), sym("i64"), vec![sym("tc-load"), sym("nursery-size")]],
                    vec![
                        sym("yz"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("u>"), sym("young"), sym("nsz")], sym("young"), sym("nsz")]
                    ],
                    vec![
                        sym("k0"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), sym("live_o"), vec![sym("call"), "rt_w1s_req_room", sym("req")]],
                            4096
                        ]
                    ],
                    vec![sym("semi"), sym("i64"), vec![sym("tc-load"), sym("semi-size")]],
                    vec![
                        sym("k1"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("if"), vec![sym("u>"), sym("semi"), sym("k0")], sym("semi"), sym("k0")],
                            sym("yz")
                        ]
                    ],
                    vec![sym("keep"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("k1"), 4095], -4096]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("keep"), sym("new_sz")],
                    vec![
                        sym("progn"),
                        vec![
                            sym("sys-void"),
                            sym("munmap"),
                            vec![sym("+"), sym("new_old"), sym("keep")],
                            vec![sym("-"), sym("new_sz"), sym("keep")]
                        ],
                        vec![sym("tc-store"), sym("old-end"), vec![sym("+"), sym("new_old"), sym("keep")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_gc_grow_for",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cur_s"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("cur_e"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("cur_hp"), sym("i64"), vec![sym("hp-get")]],
                    vec![
                        sym("live"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("cur_s"), 0], vec![sym("u>="), sym("cur_hp"), sym("cur_s")]],
                            vec![sym("-"), sym("cur_hp"), sym("cur_s")],
                            0
                        ]
                    ],
                    vec![sym("need"), sym("i64"), vec![sym("+"), sym("live"), sym("nbytes")]],
                    vec![
                        sym("cur_sz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("cur_s"), 0], vec![sym("u>"), sym("cur_e"), sym("cur_s")]],
                            vec![sym("-"), sym("cur_e"), sym("cur_s")],
                            65536
                        ]
                    ],
                    vec![
                        sym("new_sz"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("u<"), sym("cur_sz"), 65536], 65536, sym("cur_sz")]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("new_sz"), sym("need")],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("new_sz"), 2147483648],
                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                    ],
                    vec![sym("set!"), sym("new_sz"), vec![sym("shl"), sym("new_sz"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("alt_s"), sym("i64"), vec![sym("tc-load"), sym("old-alt-start")]],
                        vec![sym("alt_e"), sym("i64"), vec![sym("tc-load"), sym("old-alt-end")]],
                        vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("alt_s"), 0],
                            vec![sym("u>"), sym("alt_e"), sym("alt_s")],
                            vec![sym("!="), sym("alt_s"), sym("os")]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]],
                            vec![sym("tc-store"), sym("old-alt-start"), 0],
                            vec![sym("tc-store"), sym("old-alt-end"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("cur_s"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("tc-store"), sym("nursery-start"), sym("m")],
                            vec![sym("tc-store"), sym("nursery-end"), vec![sym("+"), sym("m"), sym("new_sz")]],
                            vec![sym("tc-store"), sym("nursery-size"), sym("new_sz")],
                            vec![sym("hp-set"), sym("m")],
                            vec![sym("hl-set"), vec![sym("+"), sym("m"), sym("new_sz")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 368]],
                                        0,
                                        vec![sym("+"), sym("m"), sym("new_sz")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0, sym("m")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 416]], 0, sym("m")]
                                ]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("tc-store"), sym("old-alt-start"), sym("m")],
                            vec![sym("tc-store"), sym("old-alt-end"), vec![sym("+"), sym("m"), sym("new_sz")]],
                            vec![sym("call-void"), "rt_gc_entry"]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_perm_alloc",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("u>"), sym("nbytes"), 536870912],
                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("sz"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("nbytes"), 0],
                            8,
                            vec![sym("and"), vec![sym("+"), sym("nbytes"), 7], -8]
                        ]
                    ],
                    vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_lock"]]],
                    vec![
                        sym("lkp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 432]]
                    ]
                ],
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
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("lkp"),
                    0,
                    vec![sym("or"), vec![sym("load"), sym("i64"), sym("lkp"), 0], 1]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("pp_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_ptr"]]],
                        vec![sym("pe_addr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_end"]]],
                        vec![sym("p"), sym("i64"), vec![sym("load"), sym("i64"), sym("pp_addr"), 0]],
                        vec![sym("pend"), sym("i64"), vec![sym("load"), sym("i64"), sym("pe_addr"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), vec![sym("+"), sym("p"), sym("sz")], sym("pend")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("chunk"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("sz"), 8388608],
                                        8388608,
                                        vec![sym("and"), vec![sym("+"), sym("sz"), 4095], -4096]
                                    ]
                                ],
                                vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("chunk"), 3, 34, -1, 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("lkp"),
                                        0,
                                        vec![sym("and"), vec![sym("load"), sym("i64"), sym("lkp"), 0], -2]
                                    ],
                                    vec![sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                                    vec![sym("call-void"), "rt_gc_oom"],
                                    vec![sym("ret"), 0]
                                ]
                            ],
                            vec![sym("set!"), sym("p"), sym("m")],
                            vec![sym("set!"), sym("pend"), vec![sym("+"), sym("m"), sym("chunk")]],
                            vec![sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp_addr"), 0, vec![sym("+"), sym("p"), sym("sz")]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("lkp"),
                        0,
                        vec![sym("and"), vec![sym("load"), sym("i64"), sym("lkp"), 0], -2]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                    vec![sym("ret"), sym("p")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_freeze_val_rec",
            vec![vec![sym("v"), sym("i64")], vec![sym("depth"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("if"),
                vec![sym(">"), sym("depth"), 1024],
                vec![sym("progn"), vec![sym("call-void"), "rt_sb_stack_err"], vec![sym("ret"), sym("v")]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("v"), 7]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("v"), 7]],
                    vec![sym("ret"), sym("v")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("v"), sym("tg")]],
                        vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                        vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                        vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                        vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]],
                        vec![
                            sym("in_n"),
                            sym("b1"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("ns"), 0],
                                vec![sym("u>="), sym("obj"), sym("ns")],
                                vec![sym("u<"), sym("obj"), sym("ne")]
                            ]
                        ],
                        vec![
                            sym("in_o"),
                            sym("b1"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("os"), 0],
                                vec![sym("u>="), sym("obj"), sym("os")],
                                vec![sym("u<"), sym("obj"), sym("oe")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("not"), vec![sym("or"), sym("in_n"), sym("in_o")]],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("tg"), 2],
                                    vec![
                                        sym("=="),
                                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0], 248],
                                        144
                                    ]
                                ],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("obj"), 16]], 8, 1]
                            ],
                            vec![sym("ret"), sym("v")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                            vec![sym("ret"), vec![sym("or"), vec![sym("-"), sym("hdr"), 1], sym("tg")]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]],
                                vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]],
                                vec![sym("dst"), sym("i64"), vec![sym("call"), "rt_w1s_perm_alloc", sym("totb")]]
                            ],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), sym("dst")],
                                vec![sym("i64->ptr"), sym("obj")],
                                sym("totb")
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0, vec![sym("or"), sym("dst"), 1]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sub"), 8],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("cur_dst"), sym("i64"), sym("dst")]],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), 1, 1],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("cv"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_dst"), 8]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("fcv"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w1s_freeze_val_rec", sym("cv"), vec![sym("+"), sym("depth"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("cur_dst"), 8]],
                                                    0,
                                                    sym("fcv")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("dv"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur_dst"), 16]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("and"), sym("dv"), 7], 1],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("dobj"), sym("i64"), vec![sym("-"), sym("dv"), 1]],
                                                        vec![
                                                            sym("din_n"),
                                                            sym("b1"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("!="), sym("ns"), 0],
                                                                vec![sym("u>="), sym("dobj"), sym("ns")],
                                                                vec![sym("u<"), sym("dobj"), sym("ne")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("din_o"),
                                                            sym("b1"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("!="), sym("os"), 0],
                                                                vec![sym("u>="), sym("dobj"), sym("os")],
                                                                vec![sym("u<"), sym("dobj"), sym("oe")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), sym("din_n"), sym("din_o")],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("dhdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dobj")], 0]]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), vec![sym("and"), sym("dhdr"), 1], 0],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![
                                                                        sym("store"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("cur_dst"), 16]],
                                                                        0,
                                                                        vec![sym("or"), vec![sym("-"), sym("dhdr"), 1], 1]
                                                                    ],
                                                                    vec![sym("break")]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("ndst"), sym("i64"), vec![sym("call"), "rt_w1s_perm_alloc", 24]]],
                                                                vec![sym("memcpy"), vec![sym("i64->ptr"), sym("ndst")], vec![sym("i64->ptr"), sym("dobj")], 24],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), sym("dobj")],
                                                                    0,
                                                                    vec![sym("or"), sym("ndst"), 1]
                                                                ],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("cur_dst"), 16]],
                                                                    0,
                                                                    vec![sym("or"), sym("ndst"), 1]
                                                                ],
                                                                vec![sym("set!"), sym("cur_dst"), sym("ndst")],
                                                                vec![sym("continue")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("fdv"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w1s_freeze_val_rec", sym("dv"), vec![sym("+"), sym("depth"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("cur_dst"), 16]],
                                                    0,
                                                    sym("fdv")
                                                ]
                                            ],
                                            vec![sym("break")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("sub"), 24],
                                        vec![sym("=="), sym("sub"), 40],
                                        vec![sym("=="), sym("sub"), 120],
                                        vec![sym("=="), sym("sub"), 152],
                                        vec![sym("=="), sym("sub"), 176],
                                        vec![sym("=="), sym("sub"), 200]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("fv1"),
                                                sym("i64"),
                                                vec![
                                                    sym("call"),
                                                    "rt_w1s_freeze_val_rec",
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 8]], 0],
                                                    vec![sym("+"), sym("depth"), 1]
                                                ]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 8]], 0, sym("fv1")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sub"), 168],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("fv2"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_w1s_freeze_val_rec",
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 16]], 0],
                                                        vec![sym("+"), sym("depth"), 1]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 16]], 0, sym("fv2")]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sub"), 32],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("off"), sym("i64"), 32]],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("u<"), sym("off"), sym("totb")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("fv3"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_w1s_freeze_val_rec",
                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("off")]], 0],
                                                                    vec![sym("+"), sym("depth"), 1]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("off")]],
                                                            0,
                                                            sym("fv3")
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("sub"), 104],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("n"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 8]], 0]
                                                        ],
                                                        vec![sym("i"), sym("i64"), 0]
                                                    ],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("<"), sym("i"), sym("n")],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![
                                                                    sym("ev"),
                                                                    sym("i64"),
                                                                    vec![
                                                                        sym("loadx"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 16]],
                                                                        sym("i"),
                                                                        8,
                                                                        0
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("fev"),
                                                                    sym("i64"),
                                                                    vec![sym("call"), "rt_w1s_freeze_val_rec", sym("ev"), vec![sym("+"), sym("depth"), 1]]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("storex"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 16]],
                                                                sym("i"),
                                                                8,
                                                                0,
                                                                sym("fev")
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("sub"), 232],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("off"), sym("i64"), 16]],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("u<"), sym("off"), sym("totb")],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("fv4"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_w1s_freeze_val_rec",
                                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("off")]], 0],
                                                                            vec![sym("+"), sym("depth"), 1]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("off")]],
                                                                    0,
                                                                    sym("fv4")
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("or"), sym("dst"), sym("tg")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_freeze_val",
            vec![vec![sym("v"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("tailcall"), "rt_w1s_freeze_val_rec", sym("v"), 0]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fwd_range",
            vec![vec![sym("s"), sym("i64")], vec![sym("e"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                    vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]],
                    vec![sym("cur"), sym("i64"), sym("s")]
                ],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("cur"), sym("e")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("v"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("tg"), sym("i64"), vec![sym("and"), sym("v"), 7]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("tg"), 0], vec![sym("!="), sym("v"), 7]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("obj"), sym("i64"), vec![sym("-"), sym("v"), sym("tg")]],
                                    vec![
                                        sym("in_n"),
                                        sym("b1"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("ns"), 0],
                                            vec![sym("u>="), sym("obj"), sym("ns")],
                                            vec![sym("u<"), sym("obj"), sym("ne")]
                                        ]
                                    ],
                                    vec![
                                        sym("in_o"),
                                        sym("b1"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("os"), 0],
                                            vec![sym("u>="), sym("obj"), sym("os")],
                                            vec![sym("u<"), sym("obj"), sym("oe")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), sym("in_n"), sym("in_o")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("cur")],
                                                0,
                                                vec![sym("or"), vec![sym("-"), sym("hdr"), 1], sym("tg")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fwd_all_roots",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("cur_fp"), sym("i64"), vec![sym("fp-get")]]
                ],
                vec![
                    sym("while"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("cur_fp"), 0],
                        vec![sym("=="), vec![sym("and"), sym("cur_fp"), 7], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("nslots"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur_fp"), 8]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">"), sym("nslots"), 0], vec![sym("<"), sym("nslots"), 65536]],
                            vec![
                                sym("call-void"),
                                "rt_w1s_fwd_range",
                                vec![sym("-"), sym("cur_fp"), vec![sym("*"), vec![sym("+"), sym("nslots"), 1], 8]],
                                vec![sym("-"), sym("cur_fp"), 8]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("cur_fp"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur_fp")], 0]
                    ]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1s_fwd_range",
                    vec![sym("+"), sym("tc"), 232],
                    vec![sym("+"), sym("tc"), 264]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1s_fwd_range",
                    vec![sym("+"), sym("tc"), 65480],
                    vec![sym("+"), sym("tc"), 65488]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1s_fwd_range",
                    vec![sym("+"), sym("tc"), 69744],
                    vec![sym("+"), sym("tc"), 69800]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("jrs"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 280]], 0]
                        ],
                        vec![
                            sym("jre"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 288]], 0]
                        ],
                        vec![
                            sym("jrs2"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 480]], 0]
                        ],
                        vec![
                            sym("jre2"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 488]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("jrs"), 0], vec![sym("u<"), sym("jrs"), sym("jre")]],
                        vec![sym("call-void"), "rt_w1s_fwd_range", sym("jrs"), sym("jre")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("jrs2"), 0], vec![sym("u<"), sym("jrs2"), sym("jre2")]],
                        vec![sym("call-void"), "rt_w1s_fwd_range", sym("jrs2"), sym("jre2")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("jnode"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]], 0]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("jnode"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cs"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554408]], 0]
                                    ],
                                    vec![
                                        sym("ce"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554416]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("u<"), sym("cs"), sym("ce")],
                                        vec![sym("!="), sym("cs"), sym("jrs")],
                                        vec![sym("!="), sym("cs"), sym("jrs2")]
                                    ],
                                    vec![sym("call-void"), "rt_w1s_fwd_range", sym("cs"), sym("ce")]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("jnode"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("jnode"), 33554424]], 0]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("eargc"), sym("i64"), vec![sym("tc-load"), sym("extra-argc")]]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("eargc"), 0],
                        vec![
                            sym("call-void"),
                            "rt_w1s_fwd_range",
                            vec![sym("+"), sym("tc"), 512],
                            vec![sym("+"), sym("tc"), vec![sym("+"), 512, vec![sym("*"), sym("eargc"), 8]]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("non-main")], 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sr_s"), sym("i64"), vec![sym("sym-addr"), "rt_static_roots_start"]],
                            vec![sym("sr_e"), sym("i64"), vec![sym("sym-addr"), "rt_static_roots_end"]],
                            vec![sym("mg_s"), sym("i64"), vec![sym("sym-addr"), "xa_mut_globals_start"]],
                            vec![sym("mg_e"), sym("i64"), vec![sym("sym-addr"), "xa_mut_globals_end"]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("sr_s"), sym("sr_e")],
                            vec![sym("call-void"), "rt_w1s_fwd_range", sym("sr_s"), sym("sr_e")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("mg_s"), sym("mg_e")],
                            vec![sym("call-void"), "rt_w1s_fwd_range", sym("mg_s"), sym("mg_e")]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("rcnt"), sym("i64"), vec![sym("tc-load"), sym("remset-count")]],
                        vec![sym("rbuf"), sym("i64"), vec![sym("tc-load"), sym("remset-buf")]],
                        vec![sym("ri"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("rbuf"), 0], vec![sym(">"), sym("rcnt"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("ri"), sym("rcnt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("slot_addr"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("slot_addr"), 1], 0],
                                    vec![sym("call-void"), "rt_w1s_fwd_obj", vec![sym("-"), sym("slot_addr"), 1]],
                                    vec![sym("call-void"), "rt_w1s_fwd_range", sym("slot_addr"), vec![sym("+"), sym("slot_addr"), 8]]
                                ]
                            ],
                            vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fwd_obj",
            vec![vec![sym("p"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0]],
                    vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]],
                    vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]]
                ],
                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0], vec![sym("ret")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sub"), 8],
                    vec![
                        sym("call-void"),
                        "rt_w1s_fwd_range",
                        vec![sym("+"), sym("p"), 8],
                        vec![sym("+"), sym("p"), 24]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("sub"), 24],
                            vec![sym("=="), sym("sub"), 40],
                            vec![sym("=="), sym("sub"), 120],
                            vec![sym("=="), sym("sub"), 152],
                            vec![sym("=="), sym("sub"), 176],
                            vec![sym("=="), sym("sub"), 200]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1s_fwd_range",
                            vec![sym("+"), sym("p"), 8],
                            vec![sym("+"), sym("p"), 16]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sub"), 32],
                            vec![
                                sym("call-void"),
                                "rt_w1s_fwd_range",
                                vec![sym("+"), sym("p"), 32],
                                vec![sym("+"), sym("p"), sym("totb")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sub"), 104],
                                vec![
                                    sym("call-void"),
                                    "rt_w1s_fwd_range",
                                    vec![sym("+"), sym("p"), 16],
                                    vec![
                                        sym("+"),
                                        sym("p"),
                                        vec![
                                            sym("+"),
                                            16,
                                            vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8], 3]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sub"), 168],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1s_fwd_range",
                                        vec![sym("+"), sym("p"), 16],
                                        vec![sym("+"), sym("p"), 24]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sub"), 232],
                                        vec![
                                            sym("call-void"),
                                            "rt_w1s_fwd_range",
                                            vec![sym("+"), sym("p"), 16],
                                            vec![sym("+"), sym("p"), sym("totb")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_freeze_const_globals",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]], 0],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("i64"), vec![sym("sym-addr"), "xa_const_globals_start"]],
                    vec![sym("end"), sym("i64"), vec![sym("sym-addr"), "xa_const_globals_end"]]
                ],
                vec![
                    sym("while"),
                    vec![sym("u<"), sym("cur"), sym("end")],
                    vec![
                        sym("let"),
                        vec![vec![sym("v"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("v"), 7], 0], vec![sym("!="), sym("v"), 7]],
                            vec![
                                sym("let"),
                                vec![vec![sym("fv"), sym("i64"), vec![sym("call"), "rt_w1s_freeze_val", sym("v")]]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("fv")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("+"), sym("cur"), 8]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tv_addr"), sym("i64"), vec![sym("sym-addr"), "rt_val_t"]],
                        vec![sym("tv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tv_addr")], 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("tv"), 0], vec![sym("!="), sym("tv"), 7]],
                        vec![
                            sym("let"),
                            vec![vec![sym("ftv"), sym("i64"), vec![sym("call"), "rt_w1s_freeze_val", sym("tv")]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tv_addr")], 0, sym("ftv")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w1s_fwd_all_roots"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                        vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                        vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                        vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]],
                        vec![sym("has_heap_sym"), sym("i64"), 0],
                        vec![sym("prev_addr"), sym("i64"), vec![sym("+"), sym("tc"), 104]],
                        vec![sym("sym_cur"), sym("i64"), vec![sym("tc-load"), sym("weak-sym-head")]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("sym_cur"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("nxt"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sym_cur"), 24]], 0]
                                ],
                                vec![
                                    sym("in_col"),
                                    sym("b1"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("ns"), 0],
                                            vec![sym("u>="), sym("sym_cur"), sym("ns")],
                                            vec![sym("u<"), sym("sym_cur"), sym("ne")]
                                        ],
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("os"), 0],
                                            vec![sym("u>="), sym("sym_cur"), sym("os")],
                                            vec![sym("u<"), sym("sym_cur"), sym("oe")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                sym("in_col"),
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("hdr"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sym_cur")], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("moved"), sym("i64"), vec![sym("-"), sym("hdr"), 1]]],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev_addr")], 0, sym("moved")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("moved"), 24]],
                                                0,
                                                sym("nxt")
                                            ],
                                            vec![sym("set!"), sym("prev_addr"), vec![sym("+"), sym("moved"), 24]]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("has_heap_sym"), 1],
                                            vec![sym("set!"), sym("prev_addr"), vec![sym("+"), sym("sym_cur"), 24]]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("prev_addr"), vec![sym("+"), sym("sym_cur"), 24]]
                            ],
                            vec![sym("set!"), sym("sym_cur"), sym("nxt")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                0
                            ],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("bkts"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                                ],
                                vec![sym("bkt"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("bkt"), 16384],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("pa"), sym("i64"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("bkt"), 3]]],
                                        vec![sym("sc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("sc"), 0],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("snxt"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 24]], 0]
                                                ],
                                                vec![
                                                    sym("in_col"),
                                                    sym("b1"),
                                                    vec![
                                                        sym("or"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("ns"), 0],
                                                            vec![sym("u>="), sym("sc"), sym("ns")],
                                                            vec![sym("u<"), sym("sc"), sym("ne")]
                                                        ],
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("os"), 0],
                                                            vec![sym("u>="), sym("sc"), sym("os")],
                                                            vec![sym("u<"), sym("sc"), sym("oe")]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                sym("in_col"),
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 0]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("moved"), sym("i64"), vec![sym("-"), sym("hdr"), 1]]],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("moved")],
                                                            vec![
                                                                sym("store"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("+"), sym("moved"), 24]],
                                                                0,
                                                                sym("snxt")
                                                            ],
                                                            vec![sym("set!"), sym("pa"), vec![sym("+"), sym("moved"), 24]]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("set!"), sym("has_heap_sym"), 1],
                                                            vec![sym("set!"), sym("pa"), vec![sym("+"), sym("sc"), 24]]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("pa"), vec![sym("+"), sym("sc"), 24]]
                                            ],
                                            vec![sym("set!"), sym("sc"), sym("snxt")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("bkt"), vec![sym("+"), sym("bkt"), 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("has_heap_sym"), 0],
                                vec![sym("tc-store"), sym("weak-sym-dirty"), 0]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]],
                    0,
                    1
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_sigaction_ign_pipe",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sa"), sym("ptr"), vec![sym("alloca"), 32]]],
                vec![sym("memset"), sym("sa"), 0, 32],
                vec![sym("store"), sym("i64"), sym("sa"), 0, 1],
                vec![sym("sys-void"), sym("rt_sigaction"), 13, vec![sym("ptr->i64"), sym("sa")], 0, 8]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_sig_dfl_child",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sa"), sym("ptr"), vec![sym("alloca"), 32]]],
                vec![sym("memset"), sym("sa"), 0, 32],
                vec![sym("sys-void"), sym("rt_sigaction"), 13, vec![sym("ptr->i64"), sym("sa")], 0, 8],
                vec![sym("sys-void"), sym("rt_sigaction"), 25, vec![sym("ptr->i64"), sym("sa")], 0, 8]
            ]
        ],
        vec![
            sym("routine"),
            "rt_init_main_stk",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("rlim"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![sym("sys"), sym("getrlimit"), 3, vec![sym("ptr->i64"), sym("rlim")]]
                    ]
                ],
                vec![sym("if"), vec![sym("!="), sym("rc"), 0], vec![sym("ret")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("slim0"), sym("i64"), vec![sym("load"), sym("i64"), sym("rlim"), 0]],
                        vec![
                            sym("slim"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>"), sym("slim0"), 1073741824], 1073741824, sym("slim0")]
                        ],
                        vec![
                            sym("envp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("envp")], 0], 0],
                        vec![sym("set!"), sym("envp"), vec![sym("+"), sym("envp"), 8]]
                    ],
                    vec![sym("set!"), sym("envp"), vec![sym("+"), sym("envp"), 8]],
                    vec![
                        sym("let"),
                        vec![vec![sym("execfn"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("atype"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("envp")], 0]],
                                    vec![sym("aval"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("envp")], 8]]
                                ],
                                vec![sym("set!"), sym("envp"), vec![sym("+"), sym("envp"), 16]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("atype"), 31],
                                    vec![sym("progn"), vec![sym("set!"), sym("execfn"), sym("aval")], vec![sym("break")]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("atype"), 0], vec![sym("break")]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("top"), sym("i64"), 0]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("execfn"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("p"), sym("i64"), sym("execfn")]],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("!="),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]],
                                                0
                                            ],
                                            vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                                        ],
                                        vec![sym("set!"), sym("top"), vec![sym("+"), sym("p"), 1]]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("top"),
                                    vec![
                                        sym("+"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]], 0],
                                        vec![sym("+"), vec![sym("shr"), sym("slim"), 2], 16384]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("top"), vec![sym("and"), vec![sym("+"), sym("top"), 4103], -4096]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("bot"), sym("i64"), vec![sym("-"), sym("top"), sym("slim")]],
                                    vec![
                                        sym("rsv"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym("u<"), sym("slim"), 1048576], vec![sym("shr"), sym("slim"), 2], 262144]
                                    ],
                                    vec![sym("lim"), sym("i64"), vec![sym("+"), sym("bot"), sym("rsv")]],
                                    vec![
                                        sym("argv0"),
                                        sym("i64"),
                                        vec![
                                            sym("-"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]], 0],
                                            8
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("lim"), sym("argv0")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_main_stk_limit"]],
                                            0,
                                            sym("lim")
                                        ],
                                        vec![sym("tc-store"), sym("stack-limit"), sym("lim")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_cli_args",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("ret"),
                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_user_cli_list"]], 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_argv",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("argc"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argc"]], 0]
                    ],
                    vec![
                        sym("argv_base"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]], 0]
                    ],
                    vec![sym("i"), sym("i64"), vec![sym("-"), sym("argc"), 1]],
                    vec![sym("acc"), sym("val"), vec![None]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">="), sym("i"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("cstr"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv_base")], sym("i"), 8, 0]
                            ],
                            vec![sym("s"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("cstr")]]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
                        vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_time_ns",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![sym("sys"), sym("clock_gettime"), 1, vec![sym("ptr->i64"), sym("ts")]]
                    ],
                    vec![sym("sec"), sym("i64"), vec![sym("load"), sym("i64"), sym("ts"), 0]],
                    vec![sym("nsec"), sym("i64"), vec![sym("load"), sym("i64"), sym("ts"), 8]],
                    vec![sym("tot"), sym("i64"), vec![sym("+"), vec![sym("*"), sym("sec"), 1000000000], sym("nsec")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("tot"), 0],
                        vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("tot"), 3], 3], sym("tot")]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("tot"), 3]]]
                ],
                vec![sym("ret"), vec![sym("call-rt"), "rt_u64_to_val", sym("tot")]]
            ]
        ]
    ]
}

/// Returns Wave 1 System capability-checked file I/O, mmap-file, ELF chunk output,
/// filesystem syscalls (stat/mkdir/rename/unlink/readdir), and path-restricted sys-exec routines.
pub fn xa_air_rt_w1s_os_io_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1s_io_err",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_io"]]
        ],
        vec![
            sym("routine"),
            "rt_w1s_chk_cap",
            vec![vec![sym("need"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("need"), 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("tc-load"), sym("caps-mask")], sym("need")], sym("need")]
                    ],
                    vec![sym("call-void"), "rt_sb_cap_err"]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_sb_tick",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_sandbox_tick"]
        ],
        vec![
            sym("routine"),
            "rt_w1s_str_check_no_nul",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 2]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("slen")],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 16]], sym("i")]
                                ],
                                0
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret")]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_str_alloc_large",
            vec![vec![sym("nbytes"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("nbytes"), 0], vec![sym("u>"), sym("nbytes"), 536870888]],
                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("nbytes"), 0],
                vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("nbytes"), 24], -8]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("nbytes")],
                vec![
                    sym("store"),
                    sym("i8"),
                    sym("pp"),
                    vec![sym("+"), 16, sym("nbytes")],
                    vec![sym("trunc"), sym("i8"), 0]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_str_from_buf",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("out"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("u>"), sym("n"), 67108864],
                            vec![sym("call"), "rt_w1s_str_alloc_large", sym("n")],
                            vec![sym("call"), "rt_str_alloc", sym("n")]
                        ]
                    ]
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]],
                    vec![sym("i64->ptr"), sym("buf")],
                    sym("n")
                ],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_str_from_cstr",
            vec![vec![sym("p"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), 0]],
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
                vec![sym("tailcall"), "rt_w1s_str_from_buf", sym("p"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_write_all_chk",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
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
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("ret"), -1]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_mmap_anon",
            vec![vec![sym("nbytes"), sym("i64")], vec![sym("noreserve"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("flags"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("noreserve"), 0], 16418, 34]],
                    vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, sym("flags"), -1, 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                    vec![sym("ret"), -1]
                ],
                vec![sym("ret"), sym("m")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_grow_buf",
            vec![
                vec![sym("old_p"), sym("i64")],
                vec![sym("used"), sym("i64")],
                vec![sym("cap"), sym("i64")],
                vec![sym("other_cap"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ncap"), sym("i64"), vec![sym("shl"), sym("cap"), 1]]],
                vec![sym("if"), vec![sym("<="), sym("ncap"), 0], vec![sym("ret"), -1]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![
                                sym("used_sb"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    vec![sym("hp-get")],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                ]
                            ],
                            vec![
                                sym("mlft"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("u>"), sym("used_sb"), sym("mlft")], vec![sym("ret"), -2]],
                        vec![
                            sym("let"),
                            vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("mlft"), sym("used_sb")]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u>"), sym("ncap"), sym("rem")],
                                    vec![sym("u>"), sym("other_cap"), sym("rem")],
                                    vec![sym("u>"), vec![sym("+"), sym("ncap"), sym("other_cap")], sym("rem")]
                                ],
                                vec![sym("ret"), -2]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nbuf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                    vec![sym("if"), vec![sym("<="), sym("nbuf"), 0], vec![sym("ret"), -1]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("used"), 0],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), sym("nbuf")],
                            vec![sym("i64->ptr"), sym("old_p")],
                            sym("used")
                        ]
                    ],
                    vec![sym("sys-void"), sym("munmap"), sym("old_p"), sym("cap")],
                    vec![sym("ret"), sym("nbuf")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_read_stream",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                    0,
                    vec![sym("+"), sym("fd"), 1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("m"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 67112960, 1]]],
                    vec![
                        sym("if"),
                        vec![sym("<="), sym("m"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("call-void"), "rt_w1s_io_err"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, sym("m")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 67112960],
                    vec![
                        sym("let"),
                        vec![vec![sym("off"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("rem"), sym("i64"), vec![sym("-"), 67108865, sym("off")]],
                                    vec![
                                        sym("chunk"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym(">"), sym("rem"), 65536], 65536, sym("rem")]
                                    ],
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![sym("sys"), sym("read"), sym("fd"), vec![sym("+"), sym("m"), sym("off")], sym("chunk")]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("rc"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("m"), 67112960],
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("call-void"), "rt_w1s_io_err"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("off"), 67108864],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("m"), 67112960],
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_rf_toolarge"]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                        vec![sym("sys-void"), sym("close"), sym("fd")],
                        vec![
                            sym("let"),
                            vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("m"), sym("off")]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                            vec![sym("sys-void"), sym("munmap"), sym("m"), 67112960],
                            vec![sym("ret"), sym("s")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_stat_at",
            vec![
                vec![sym("dirfd"), sym("i64")],
                vec![sym("cpath"), sym("i64")],
                vec![sym("stx_flags"), sym("i64")],
                vec![sym("fstat_flags"), sym("i64")],
                vec![sym("out"), sym("ptr")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 256]]],
                vec![sym("memset"), sym("buf"), 0, 256],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![
                                sym("sys"),
                                sym("statx"),
                                sym("dirfd"),
                                sym("cpath"),
                                sym("stx_flags"),
                                2047,
                                vec![sym("ptr->i64"), sym("buf")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rc"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                0,
                                vec![
                                    sym("and"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("buf"), 28]],
                                    65535
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("out"), 8, vec![sym("load"), sym("i64"), sym("buf"), 40]],
                            vec![sym("store"), sym("i64"), sym("out"), 16, vec![sym("load"), sym("i64"), sym("buf"), 112]],
                            vec![sym("store"), sym("i64"), sym("out"), 24, vec![sym("load"), sym("i64"), sym("buf"), 32]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                32,
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 136]], 32],
                                    vec![
                                        sym("and"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 140]],
                                        4294967295
                                    ]
                                ]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("rc"), -38], vec![sym("=="), sym("rc"), -1]],
                        vec![
                            sym("progn"),
                            vec![sym("memset"), sym("buf"), 0, 256],
                            vec![
                                sym("set!"),
                                sym("rc"),
                                vec![
                                    sym("sys"),
                                    sym("newfstatat"),
                                    sym("dirfd"),
                                    sym("cpath"),
                                    vec![sym("ptr->i64"), sym("buf")],
                                    sym("fstat_flags")
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("st_dev"), sym("i64"), vec![sym("load"), sym("i64"), sym("buf"), 0]],
                                        vec![
                                            sym("maj"),
                                            sym("i64"),
                                            vec![
                                                sym("or"),
                                                vec![sym("and"), vec![sym("shr"), sym("st_dev"), 8], 4095],
                                                vec![sym("and"), vec![sym("shr"), sym("st_dev"), 32], 4294963200]
                                            ]
                                        ],
                                        vec![
                                            sym("min"),
                                            sym("i64"),
                                            vec![
                                                sym("or"),
                                                vec![sym("and"), sym("st_dev"), 255],
                                                vec![sym("and"), vec![sym("shr"), sym("st_dev"), 12], 4294967040]
                                            ]
                                        ],
                                        vec![
                                            sym("mode"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("arch-id")], 0],
                                                vec![
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 24]],
                                                    4294967295
                                                ],
                                                vec![
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 16]],
                                                    4294967295
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("out"), 0, sym("mode")],
                                    vec![sym("store"), sym("i64"), sym("out"), 8, vec![sym("load"), sym("i64"), sym("buf"), 48]],
                                    vec![sym("store"), sym("i64"), sym("out"), 16, vec![sym("load"), sym("i64"), sym("buf"), 88]],
                                    vec![sym("store"), sym("i64"), sym("out"), 24, vec![sym("load"), sym("i64"), sym("buf"), 8]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("out"),
                                        32,
                                        vec![sym("or"), vec![sym("shl"), sym("maj"), 32], sym("min")]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("rc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_stat_fd",
            vec![vec![sym("fd"), sym("i64")], vec![sym("out"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("emp_c"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_empty"]], 2], 16]
                    ]
                ],
                vec![sym("tailcall"), "rt_w1s_stat_at", sym("fd"), sym("emp_c"), 4096, 4096, sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_stat_path",
            vec![
                vec![sym("cpath"), sym("i64")],
                vec![sym("nofollow"), sym("i64")],
                vec![sym("out"), sym("ptr")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("stx_fl"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("nofollow"), 0], 2304, 2048]],
                    vec![sym("fstat_fl"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("nofollow"), 0], 256, 0]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1s_stat_at",
                    -100,
                    sym("cpath"),
                    sym("stx_fl"),
                    sym("fstat_fl"),
                    sym("out")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_read_file",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![
                        sym("oflags"),
                        sym("i64"),
                        vec![sym("+"), 524288, vec![sym("if"), vec![sym("=="), sym("sb"), 2], 2048, 0]]
                    ],
                    vec![
                        sym("fd"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("openat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("fd"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                        vec![sym("src"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                        vec![
                            sym("mode"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                        ],
                        vec![
                            sym("fsize"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 8]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("src"), 0],
                            vec![sym("=="), vec![sym("and"), sym("mode"), 61440], 16384]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("call-void"), "rt_w1s_io_err"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sb"), 2],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("call-void"), "rt_w1s_io_err"],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1s_read_stream", sym("fd")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("fsize"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sb"), 2],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1s_read_stream", sym("fd")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("fsize"), 268435456],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("call-void"), "rt_w1s_io_err"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sb"), 2],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("fsize"), 24], -8]],
                                vec![
                                    sym("used_sb"),
                                    sym("i64"),
                                    vec![
                                        sym("-"),
                                        vec![sym("hp-get")],
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                    ]
                                ],
                                vec![
                                    sym("mlft"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u>"), sym("used_sb"), sym("mlft")],
                                    vec![sym("u>"), sym("totb"), vec![sym("-"), sym("mlft"), sym("used_sb")]]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                            0,
                            vec![sym("+"), sym("fd"), 1]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1s_str_alloc_large", sym("fsize")]],
                                vec![sym("off"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("off"), sym("fsize")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("buf"),
                                            sym("i64"),
                                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16, sym("off")]
                                        ],
                                        vec![
                                            sym("rc"),
                                            sym("i64"),
                                            vec![sym("sys"), sym("read"), sym("fd"), sym("buf"), vec![sym("-"), sym("fsize"), sym("off")]]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("rc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("call-void"), "rt_w1s_io_err"],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oo")], 8, sym("off")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                    sym("off"),
                                    vec![sym("trunc"), sym("i8"), 0]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_write_file",
            vec![vec![sym("path"), sym("val")], vec![sym("content"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("path")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("content")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![
                        sym("oflags"),
                        sym("i64"),
                        vec![sym("+"), 524865, vec![sym("if"), vec![sym("=="), sym("sb"), 2], 2048, 0]]
                    ],
                    vec![
                        sym("fd"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("openat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            420
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("fd"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sb"), 2],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                            vec![sym("src"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                            vec![
                                sym("mode"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("src"), 0],
                                vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]],
                        vec![
                            sym("wrc"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_write_all_chk", sym("fd"), vec![sym("+"), sym("co"), 16], sym("slen")]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("wrc"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("ret"), vec![sym("true")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_append_file",
            vec![vec![sym("path"), sym("val")], vec![sym("content"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("path")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("content")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![
                        sym("base_flags"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 656449, 558145]
                    ],
                    vec![
                        sym("oflags"),
                        sym("i64"),
                        vec![sym("+"), sym("base_flags"), vec![sym("if"), vec![sym("=="), sym("sb"), 2], 2048, 0]]
                    ],
                    vec![
                        sym("fd"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("openat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            420
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("fd"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sb"), 2],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                            vec![sym("src"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                            vec![
                                sym("mode"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("src"), 0],
                                vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]],
                        vec![
                            sym("wrc"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_write_all_chk", sym("fd"), vec![sym("+"), sym("co"), 16], sym("slen")]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("wrc"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("ret"), vec![sym("true")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_mmap_file",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_sb_mmap"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("fd"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("openat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            526336,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("fd"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                        vec![sym("src"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                        vec![
                            sym("mode"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                        ],
                        vec![
                            sym("fsize"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 8]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("src"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("call-void"), "rt_w1s_io_err"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_mmf_notreg"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("fsize"), 536870888],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("call-void"), "rt_w1s_io_err"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("fsize"), 0],
                        vec![sym("tailcall"), "rt_w1s_read_stream", sym("fd")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                            0,
                            vec![sym("+"), sym("fd"), 1]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1s_str_alloc_large", sym("fsize")]],
                                vec![sym("off"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("off"), sym("fsize")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("buf"),
                                            sym("i64"),
                                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16, sym("off")]
                                        ],
                                        vec![
                                            sym("rc"),
                                            sym("i64"),
                                            vec![sym("sys"), sym("read"), sym("fd"), sym("buf"), vec![sym("-"), sym("fsize"), sym("off")]]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("rc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("call-void"), "rt_w1s_io_err"],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oo")], 8, sym("off")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                    sym("off"),
                                    vec![sym("trunc"), sym("i8"), 0]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_rl_lookahead",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![
                    vec![sym("bp"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("seen_cr"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("read"), sym("fd"), sym("bp"), 1]]],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), 0],
                            vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("seen_cr"), 0], 2, 1]]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), 4]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("b"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("bp")], 0]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("b"), 10],
                                vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("seen_cr"), 0], 2, 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("!="), sym("b"), 13], vec![sym("!="), sym("seen_cr"), 0]],
                                vec![sym("ret"), 3]
                            ],
                            vec![sym("set!"), sym("seen_cr"), 1]
                        ]
                    ]
                ],
                vec![sym("ret"), 3]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_rl_poison",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("call-void"), "rt_w1s_proc_lock"],
            vec![
                sym("if"),
                vec![sym("=="), sym("ctx"), 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_rl_stdin_poison"]],
                    0,
                    1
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
                                    vec![sym("shl"), vec![sym("and"), sym("ctx"), 63], 5]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("ctx")],
                        vec![
                            sym("let"),
                            vec![vec![sym("ofd"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 24]]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("ofd"), 0],
                                vec![sym("store"), sym("i64"), sym("sp"), 24, vec![sym("or"), sym("ofd"), 4294967296]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_w1s_proc_unlock"]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fd_read_line",
            vec![vec![sym("fd"), sym("i64")], vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("ctx"), 0],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_rl_stdin_poison"]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_rl_toolarge"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("used_sb"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    vec![sym("hp-get")],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                ]
                            ],
                            vec![
                                sym("mlft"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("used_sb"), sym("mlft")],
                                vec![sym("u>"), 65536, vec![sym("-"), sym("mlft"), sym("used_sb")]]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_sandbox_mem_err"], vec![sym("ret"), vec![None]]]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]]],
                    vec![
                        sym("if"),
                        vec![sym("<="), sym("buf"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("cap"), sym("i64"), 65536],
                            vec![sym("n"), sym("i64"), 0],
                            vec![sym("got"), sym("i64"), 0],
                            vec![sym("lim"), sym("i64"), 0]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, sym("buf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, sym("cap")],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("n"), sym("cap")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("u>="), sym("cap"), 16777216],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("lim"), vec![sym("call"), "rt_w1s_rl_lookahead", sym("fd")]],
                                            vec![sym("break")]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("ncap"), sym("i64"), vec![sym("shl"), sym("cap"), 1]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("used_sb"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("-"),
                                                            vec![sym("hp-get")],
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("mlft"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("u>"), sym("used_sb"), sym("mlft")],
                                                        vec![
                                                            sym("u>"),
                                                            vec![sym("+"), sym("cap"), sym("ncap")],
                                                            vec![sym("-"), sym("mlft"), sym("used_sb")]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                        vec![sym("call-void"), "rt_sandbox_mem_err"],
                                                        vec![sym("ret"), vec![None]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("nbuf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("nbuf"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                    vec![sym("call-void"), "rt_w1s_io_err"],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![sym("memcpy"), vec![sym("i64->ptr"), sym("nbuf")], vec![sym("i64->ptr"), sym("buf")], sym("n")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, sym("nbuf")],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]],
                                                0,
                                                sym("ncap")
                                            ],
                                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                            vec![sym("set!"), sym("buf"), sym("nbuf")],
                                            vec![sym("set!"), sym("cap"), sym("ncap")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![sym("sys"), sym("read"), sym("fd"), vec![sym("+"), sym("buf"), sym("n")], 1]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("rc"), 0],
                                    vec![sym("progn"), vec![sym("set!"), sym("got"), 0], vec![sym("break")]]
                                ],
                                vec![sym("set!"), sym("got"), 1],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("n")]
                                        ],
                                        10
                                    ],
                                    vec![sym("break")]
                                ],
                                vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("lim"), 3],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                vec![sym("call-void"), "rt_w1s_rl_poison", sym("ctx")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_rl_toolarge"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("lim"), 4], vec![sym("set!"), sym("got"), 0]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("got"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("lim"), 2],
                                vec![
                                    sym("and"),
                                    vec![sym(">"), sym("n"), 0],
                                    vec![
                                        sym("=="),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], vec![sym("-"), sym("n"), 1]]
                                        ],
                                        13
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("n"), vec![sym("-"), sym("n"), 1]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("n"), 0],
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("used_sb"),
                                        sym("i64"),
                                        vec![
                                            sym("-"),
                                            vec![sym("hp-get")],
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("mlft"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u>"), sym("used_sb"), sym("mlft")],
                                        vec![
                                            sym("u>"),
                                            vec![sym("+"), sym("cap"), vec![sym("and"), vec![sym("+"), sym("n"), 24], -8]],
                                            vec![sym("-"), sym("mlft"), sym("used_sb")]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        vec![sym("call-void"), "rt_sandbox_mem_err"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            vec![sym("ret"), sym("s")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_read_line",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![sym("tailcall"), "rt_w1s_fd_read_line", 0, 0]
        ],
        vec![
            sym("routine"),
            "rt_w1s_unpack_chunks",
            vec![
                vec![sym("dst_start"), sym("i64")],
                vec![sym("chunks"), sym("val")],
                vec![sym("dst_end"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("i64"), sym("dst_start")],
                    vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("chunks")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("el"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 8]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("el"), 7], 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("v"), sym("i64"), vec![sym("sar"), sym("el"), 3]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("v"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("zc"), sym("i64"), vec![sym("-"), 0, sym("v")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>"), sym("zc"), vec![sym("-"), sym("dst_end"), sym("p")]],
                                            vec![sym("ret"), -1]
                                        ],
                                        vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), sym("zc")]]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("cnt"), sym("i64"), vec![sym("shr"), sym("v"), 56]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("u>"), sym("cnt"), 7],
                                                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dst_end"), sym("p")]]
                                            ],
                                            vec![sym("ret"), -1]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("k"), sym("i64"), 0],
                                                vec![sym("val_u"), sym("i64"), vec![sym("shr"), vec![sym("shl"), sym("v"), 8], 8]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("k"), sym("cnt")],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    vec![sym("i64->ptr"), sym("p")],
                                                    0,
                                                    vec![sym("trunc"), sym("i8"), sym("val_u")]
                                                ],
                                                vec![sym("set!"), sym("val_u"), vec![sym("shr"), sym("val_u"), 8]],
                                                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]],
                                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("el"), 7], 2],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("sobj"), sym("i64"), vec![sym("-"), sym("el"), 2]],
                                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sobj")], 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), sym("slen"), vec![sym("-"), sym("dst_end"), sym("p")]],
                                        vec![sym("ret"), -1]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("slen"), 0],
                                        vec![
                                            sym("memcpy"),
                                            vec![sym("i64->ptr"), sym("p")],
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("sobj"), 16]],
                                            sym("slen")
                                        ]
                                    ],
                                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), sym("slen")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("and"), sym("el"), 7], 5],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("vobj"), sym("i64"), vec![sym("-"), sym("el"), 5]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vobj")], 0], 248],
                                                104
                                            ],
                                            vec![sym("ret"), -1]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vobj")], 8], 2],
                                            vec![sym("ret"), -1]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("pv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vobj")], 16]],
                                                vec![sym("rv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("vobj")], 24]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("!="), vec![sym("and"), sym("pv"), 7], 5],
                                                    vec![sym("!="), vec![sym("and"), sym("rv"), 7], 5]
                                                ],
                                                vec![sym("ret"), -1]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("pobj"), sym("i64"), vec![sym("-"), sym("pv"), 5]],
                                                    vec![sym("robj"), sym("i64"), vec![sym("-"), sym("rv"), 5]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pobj")], 0], 248],
                                                            136
                                                        ],
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("robj")], 0], 248],
                                                            136
                                                        ]
                                                    ],
                                                    vec![sym("ret"), -1]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pobj")], 8]],
                                                        vec![sym("rlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("robj")], 8]]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("<"), sym("plen"), 0],
                                                            vec![sym("<"), sym("rlen"), 0],
                                                            vec![sym("!="), vec![sym("and"), sym("rlen"), 1], 0],
                                                            vec![sym("u>"), sym("plen"), 67108864],
                                                            vec![sym("u>"), sym("rlen"), 67108864]
                                                        ],
                                                        vec![sym("ret"), -1]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("pi"), sym("i64"), 0], vec![sym("ri"), sym("i64"), 0]],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("<"), sym("pi"), sym("plen")],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("v"), sym("i64"), 0]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("<"), sym("ri"), sym("rlen")],
                                                                        vec![
                                                                            sym("=="),
                                                                            sym("pi"),
                                                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("robj")], sym("ri"), 8, 16]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![
                                                                            sym("set!"),
                                                                            sym("v"),
                                                                            vec![
                                                                                sym("loadx"),
                                                                                sym("i64"),
                                                                                vec![sym("i64->ptr"), sym("robj")],
                                                                                vec![sym("+"), sym("ri"), 1],
                                                                                8,
                                                                                16
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("ri"), vec![sym("+"), sym("ri"), 2]]
                                                                    ],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("v"),
                                                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("pobj")], sym("pi"), 8, 16]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("pi"), vec![sym("+"), sym("pi"), 1]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<"), sym("v"), 0],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("zc"), sym("i64"), vec![sym("-"), 0, sym("v")]]],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("u>"), sym("zc"), vec![sym("-"), sym("dst_end"), sym("p")]],
                                                                            vec![sym("ret"), -1]
                                                                        ],
                                                                        vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), sym("zc")]]
                                                                    ],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("cnt"), sym("i64"), vec![sym("shr"), sym("v"), 56]]],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![
                                                                                sym("or"),
                                                                                vec![sym("u>"), sym("cnt"), 7],
                                                                                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dst_end"), sym("p")]]
                                                                            ],
                                                                            vec![sym("ret"), -1]
                                                                        ],
                                                                        vec![
                                                                            sym("let"),
                                                                            vec![
                                                                                vec![
                                                                                    sym("val_u"),
                                                                                    sym("i64"),
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![sym("=="), sym("cnt"), 0],
                                                                                        0,
                                                                                        vec![sym("and"), sym("v"), vec![sym("-"), vec![sym("shl"), 1, vec![sym("shl"), sym("cnt"), 3]], 1]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym(">="), vec![sym("-"), sym("dst_end"), sym("p")], 8],
                                                                                vec![
                                                                                    sym("progn"),
                                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0, sym("val_u")],
                                                                                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), sym("cnt")]]
                                                                                ],
                                                                                vec![
                                                                                    sym("let"),
                                                                                    vec![vec![sym("k"), sym("i64"), 0]],
                                                                                    vec![
                                                                                        sym("while"),
                                                                                        vec![sym("<"), sym("k"), sym("cnt")],
                                                                                        vec![
                                                                                            sym("store"),
                                                                                            sym("i8"),
                                                                                            vec![sym("i64->ptr"), sym("p")],
                                                                                            0,
                                                                                            vec![sym("trunc"), sym("i8"), sym("val_u")]
                                                                                        ],
                                                                                        vec![sym("set!"), sym("val_u"), vec![sym("shr"), sym("val_u"), 8]],
                                                                                        vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]],
                                                                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("if"), vec![sym("!="), sym("ri"), sym("rlen")], vec![sym("ret"), -1]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("ret"), -1]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("!="), sym("cur"), 7], vec![sym("ret"), -1]],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_write_elf_raw",
            vec![vec![sym("path"), sym("val")], vec![sym("chunks"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("chunks")], 7], 1],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("chunks")], 1]],
                    vec![sym("hdr_w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]],
                    vec![sym("tail"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("co")], 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hdr_w"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tsz"), sym("i64"), vec![sym("sar"), sym("hdr_w"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("tsz"), 0], vec![sym("u>"), sym("tsz"), 268435456]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("msz"), sym("i64"), vec![sym("+"), sym("tsz"), 4096]],
                            vec![sym("buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", sym("msz"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("buf"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("call"),
                                    "rt_w1s_unpack_chunks",
                                    sym("buf"),
                                    sym("tail"),
                                    vec![sym("+"), sym("buf"), sym("tsz")]
                                ],
                                0
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                                vec![
                                    sym("oflags"),
                                    sym("i64"),
                                    vec![sym("+"), 524865, vec![sym("if"), vec![sym("=="), sym("sb"), 2], 2048, 0]]
                                ],
                                vec![
                                    sym("fd"),
                                    sym("i64"),
                                    vec![
                                        sym("sys"),
                                        sym("openat"),
                                        -100,
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                                        sym("oflags"),
                                        493
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                    vec![sym("call-void"), "rt_w1s_io_err"],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sb"), 2],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                                        vec![sym("src"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                                        vec![
                                            sym("mode"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("<"), sym("src"), 0],
                                            vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                            vec![sym("call-void"), "rt_w1s_io_err"],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("wrc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_w1s_write_all_chk", sym("fd"), sym("buf"), sym("tsz")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("wrc"), 0],
                                    vec![sym("sys-void"), sym("fchmod"), sym("fd"), 493]
                                ],
                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("wrc"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                ],
                                vec![sym("ret"), vec![sym("true")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_stat",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                    vec![
                        sym("cpath"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16]
                    ],
                    vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_w1s_stat_path", sym("cpath"), 0, sym("st")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("rc"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("rc"), -2],
                            vec![sym("=="), sym("rc"), -20],
                            vec![sym("=="), sym("rc"), -36]
                        ],
                        vec![sym("ret"), vec![None]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                        vec![sym("fsize"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 8]],
                        vec![sym("mtime"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 16]],
                        vec![
                            sym("dir_v"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("mode"), 61440], 16384],
                                vec![sym("true")],
                                vec![None]
                            ]
                        ],
                        vec![sym("l1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("dir_v"), vec![None]]],
                        vec![
                            sym("l2"),
                            sym("val"),
                            vec![sym("call"), "rt_b_cons", vec![sym("fix-word"), vec![sym("shl"), sym("mode"), 3]], sym("l1")]
                        ],
                        vec![sym("mt_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("mtime")]],
                        vec![sym("l3"), sym("val"), vec![sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                        vec![sym("sz_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("fsize")]]
                    ],
                    vec![sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_lstat",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                    vec![
                        sym("cpath"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16]
                    ],
                    vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_w1s_stat_path", sym("cpath"), 1, sym("st")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("rc"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("rc"), -2],
                            vec![sym("=="), sym("rc"), -20],
                            vec![sym("=="), sym("rc"), -36]
                        ],
                        vec![sym("ret"), vec![None]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                        vec![sym("fsize"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 8]],
                        vec![sym("mtime"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 16]],
                        vec![
                            sym("dir_v"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("mode"), 61440], 16384],
                                vec![sym("true")],
                                vec![None]
                            ]
                        ],
                        vec![sym("l1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("dir_v"), vec![None]]],
                        vec![
                            sym("l2"),
                            sym("val"),
                            vec![sym("call"), "rt_b_cons", vec![sym("fix-word"), vec![sym("shl"), sym("mode"), 3]], sym("l1")]
                        ],
                        vec![sym("mt_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("mtime")]],
                        vec![sym("l3"), sym("val"), vec![sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                        vec![sym("sz_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("fsize")]]
                    ],
                    vec![sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_readlink",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 4096]],
                    vec![sym("buf_i"), sym("i64"), vec![sym("ptr->i64"), sym("buf")]],
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("readlinkat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            sym("buf_i"),
                            4096
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("rc"), 0], vec![sym(">="), sym("rc"), 4096]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("ret"), vec![sym("call"), "rt_w1s_str_from_buf", sym("buf_i"), sym("rc")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_getcwd",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![
                sym("let*"),
                vec![
                    vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 4096]],
                    vec![sym("buf_i"), sym("i64"), vec![sym("ptr->i64"), sym("buf")]],
                    vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("getcwd"), sym("buf_i"), 4096]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("<"), sym("rc"), 2],
                        vec![sym("!="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("buf"), 0]], 47]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("call"), "rt_w1s_str_from_buf", sym("buf_i"), vec![sym("-"), sym("rc"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_write_stdout",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("so"), sym("i64"), vec![sym("-"), sym("ws"), 2]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                        vec![
                            sym("wrc"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_write_all_chk", 1, vec![sym("+"), sym("so"), 16], sym("slen")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("wrc"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("ret"), vec![sym("true")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_mkdir",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("mkdirat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            493
                        ]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("rc"), 0], vec![sym("=="), sym("rc"), -17]],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_rename",
            vec![vec![sym("src"), sym("val")], vec![sym("dst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("src")],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("dst")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("renameat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("src")], 2], 16],
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 2], 16]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("true")], vec![None]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_unlink",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("unlinkat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            0
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("true")], vec![None]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_readdir",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("oflags"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 540672, 589824]
                    ],
                    vec![
                        sym("fd"),
                        sym("i64"),
                        vec![
                            sym("sys"),
                            sym("openat"),
                            -100,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![sym("buf_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                        vec![sym("acc"), sym("val"), vec![None]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                        0,
                        vec![sym("+"), sym("fd"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("let"),
                            vec![vec![sym("nread"), sym("i64"), vec![sym("sys"), sym("getdents64"), sym("fd"), sym("buf_i"), 4096]]],
                            vec![sym("if"), vec![sym("=="), sym("nread"), -4], vec![sym("continue")]],
                            vec![sym("if"), vec![sym("<="), sym("nread"), 0], vec![sym("break")]],
                            vec![
                                sym("let"),
                                vec![vec![sym("pos"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("pos"), sym("nread")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("ent"), sym("i64"), vec![sym("+"), sym("buf_i"), sym("pos")]],
                                            vec![
                                                sym("b0"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ent")], 16]]
                                            ],
                                            vec![
                                                sym("b1"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ent")], 17]]
                                            ],
                                            vec![sym("reclen"), sym("i64"), vec![sym("or"), sym("b0"), vec![sym("shl"), sym("b1"), 8]]]
                                        ],
                                        vec![sym("if"), vec![sym("<="), sym("reclen"), 0], vec![sym("break")]],
                                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), sym("reclen")]],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("name_p"), sym("i64"), vec![sym("+"), sym("ent"), 19]],
                                                vec![
                                                    sym("c0"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 0]]
                                                ],
                                                vec![sym("skip"), sym("i64"), 0]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("c0"), 46],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("c1"),
                                                            sym("i64"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 1]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("c1"), 0],
                                                        vec![sym("set!"), sym("skip"), 1],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("c1"), 46],
                                                                vec![
                                                                    sym("=="),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 2]],
                                                                    0
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("skip"), 1]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("skip"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("name_p")]]],
                                                    vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("s"), sym("acc")]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![sym("ret"), sym("acc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_close_gt2",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym(">"), sym("fd"), 2], vec![sym("sys-void"), sym("close"), sym("fd")]]
        ],
        vec![
            sym("routine"),
            "rt_w1s_exec_try_pfx",
            vec![
                vec![sym("pfx"), sym("val")],
                vec![sym("cmd_cstr"), sym("i64")],
                vec![sym("pbuf"), sym("i64")],
                vec![sym("av_ptr"), sym("i64")],
                vec![sym("envp"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("pfx")], 2]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                    vec![sym("clen"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![
                        sym("!="),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd_cstr")], sym("clen")]
                        ],
                        0
                    ],
                    vec![sym("set!"), sym("clen"), vec![sym("+"), sym("clen"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), vec![sym("+"), sym("plen"), sym("clen"), 1], 512],
                    vec![sym("ret")]
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), sym("pbuf")],
                    vec![sym("i64->ptr"), vec![sym("+"), sym("po"), 16]],
                    sym("plen")
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("pbuf"), sym("plen")]],
                    vec![sym("i64->ptr"), sym("cmd_cstr")],
                    vec![sym("+"), sym("clen"), 1]
                ],
                vec![sym("sys-void"), sym("execve"), sym("pbuf"), sym("av_ptr"), sym("envp")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_sys_exec",
            vec![vec![sym("argv"), sym("val")], vec![sym("stdin_str"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("stdin_str")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("argv")], 7], 1],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("av_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 2064]]],
                    vec![sym("cur"), sym("val"), sym("argv")],
                    vec![sym("argc"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("argc"), 256],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("elem"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
                        vec![
                            sym("storex"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("av_buf")],
                            sym("argc"),
                            8,
                            0,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("elem")], 2], 16]
                        ],
                        vec![sym("set!"), sym("argc"), vec![sym("+"), sym("argc"), 1]],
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
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], sym("argc"), 8, 0, 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p1"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                        vec![sym("p2"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                        vec![sym("p3"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                        vec![sym("r1"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p1"), 524288]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("r1"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("r2"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p2"), 524288]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("r2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 0]]
                                ],
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 4]]
                                ],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("r3"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p3"), 524288]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("r3"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 0]]
                                ],
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 4]]
                                ],
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 0]]
                                ],
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 4]]
                                ],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("in_rd"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 0]]
                            ],
                            vec![
                                sym("in_wr"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 4]]
                            ],
                            vec![
                                sym("out_rd"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 0]]
                            ],
                            vec![
                                sym("out_wr"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 4]]
                            ],
                            vec![
                                sym("err_rd"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p3")], 0]]
                            ],
                            vec![
                                sym("err_wr"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p3")], 4]]
                            ],
                            vec![sym("pid"), sym("i64"), vec![sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pid"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("close"), sym("in_rd")],
                                vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                vec![sym("sys-void"), sym("close"), sym("out_rd")],
                                vec![sym("sys-void"), sym("close"), sym("out_wr")],
                                vec![sym("sys-void"), sym("close"), sym("err_rd")],
                                vec![sym("sys-void"), sym("close"), sym("err_wr")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("pid"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cmd0"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0]
                                    ],
                                    vec![
                                        sym("envp"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ],
                                    vec![sym("pbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]]
                                ],
                                vec![sym("call-void"), "rt_w1s_sig_dfl_child"],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("in_rd"), 0],
                                    vec![sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("out_wr"), 1],
                                    vec![sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("err_wr"), 2],
                                    vec![sym("sys-void"), sym("dup3"), sym("err_wr"), 2, 0]
                                ],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("err_rd")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("err_wr")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("has_slash"), sym("i64"), 0], vec![sym("clen"), sym("i64"), 0]],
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
                                        sym("if"),
                                        vec![sym("!="), sym("has_slash"), 0],
                                        vec![sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("clen"), 0],
                                            vec![
                                                sym("progn"),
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
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_w1s_sexec_pre"]],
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
                        vec![sym("sys-void"), sym("close"), sym("err_wr")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("sobj0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("stdin_str")], 2]],
                                vec![
                                    sym("sin_len"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sobj0")], 8]
                                ],
                                vec![sym("sin_off"), sym("i64"), 0],
                                vec![sym("in_open"), sym("i64"), 0],
                                vec![sym("out_open"), sym("i64"), 1],
                                vec![sym("err_open"), sym("i64"), 1],
                                vec![sym("out_buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                vec![sym("out_used"), sym("i64"), 0],
                                vec![sym("out_cap"), sym("i64"), 65536],
                                vec![sym("err_buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                vec![sym("err_used"), sym("i64"), 0],
                                vec![sym("err_cap"), sym("i64"), 65536],
                                vec![sym("grow_rc"), sym("i64"), 0],
                                vec![sym("pfd"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 24]]],
                                vec![sym("wst"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("sin_len"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("fcntl"), sym("in_wr"), 4, 2048],
                                    vec![sym("set!"), sym("in_open"), 1]
                                ],
                                vec![sym("sys-void"), sym("close"), sym("in_wr")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("out_buf"), 0], vec![sym("<="), sym("err_buf"), 0]],
                                vec![sym("set!"), sym("grow_rc"), -1],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), vec![sym("or"), sym("out_open"), sym("err_open"), sym("in_open")], 0],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        0,
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("if"), vec![sym("!="), sym("out_open"), 0], sym("out_rd"), -1]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        4,
                                        vec![sym("trunc"), sym("i16"), vec![sym("if"), vec![sym("!="), sym("out_open"), 0], 1, 0]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        6,
                                        vec![sym("trunc"), sym("i16"), 0]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        8,
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("if"), vec![sym("!="), sym("err_open"), 0], sym("err_rd"), -1]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        12,
                                        vec![sym("trunc"), sym("i16"), vec![sym("if"), vec![sym("!="), sym("err_open"), 0], 1, 0]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        14,
                                        vec![sym("trunc"), sym("i16"), 0]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        16,
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("if"), vec![sym("!="), sym("in_open"), 0], sym("in_wr"), -1]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        20,
                                        vec![sym("trunc"), sym("i16"), vec![sym("if"), vec![sym("!="), sym("in_open"), 0], 4, 0]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("pfd")],
                                        22,
                                        vec![sym("trunc"), sym("i16"), 0]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("ppoll"), sym("pfd"), 3, 0, 0, 8]]],
                                        vec![sym("if"), vec![sym("=="), sym("prc"), -4], vec![sym("continue")]],
                                        vec![sym("if"), vec![sym("<"), sym("prc"), 0], vec![sym("break")]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("in_open"), 0],
                                                vec![
                                                    sym("!="),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd")], 22]],
                                                        65535
                                                    ],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("rem_in"), sym("i64"), vec![sym("-"), sym("sin_len"), sym("sin_off")]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<="), sym("rem_in"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                                        vec![sym("set!"), sym("in_open"), 0]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("wrc"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("sys"),
                                                                    sym("write"),
                                                                    sym("in_wr"),
                                                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("stdin_str")], 2], 16, sym("sin_off")],
                                                                    sym("rem_in")
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("and"), vec![sym("!="), sym("wrc"), -4], vec![sym("!="), sym("wrc"), -11]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("<="), sym("wrc"), 0],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                                                    vec![sym("set!"), sym("in_open"), 0]
                                                                ],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("set!"), sym("sin_off"), vec![sym("+"), sym("sin_off"), sym("wrc")]],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("u>="), sym("sin_off"), sym("sin_len")],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                                                            vec![sym("set!"), sym("in_open"), 0]
                                                                        ]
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
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("out_open"), 0],
                                                vec![
                                                    sym("!="),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd")], 6]],
                                                        65535
                                                    ],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u>"), vec![sym("+"), sym("out_used"), 4096], sym("out_cap")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("nb"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_w1s_grow_buf",
                                                                    sym("out_buf"),
                                                                    sym("out_used"),
                                                                    sym("out_cap"),
                                                                    sym("err_cap")
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("nb"), 0],
                                                            vec![sym("progn"), vec![sym("set!"), sym("grow_rc"), sym("nb")], vec![sym("break")]]
                                                        ],
                                                        vec![sym("set!"), sym("out_buf"), sym("nb")],
                                                        vec![sym("set!"), sym("out_cap"), vec![sym("shl"), sym("out_cap"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("rrc"),
                                                            sym("i64"),
                                                            vec![sym("sys"), sym("read"), sym("out_rd"), vec![sym("+"), sym("out_buf"), sym("out_used")], 4096]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("rrc"), -4],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("rrc"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("sys-void"), sym("close"), sym("out_rd")],
                                                                vec![sym("set!"), sym("out_open"), 0]
                                                            ],
                                                            vec![sym("set!"), sym("out_used"), vec![sym("+"), sym("out_used"), sym("rrc")]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("err_open"), 0],
                                                vec![
                                                    sym("!="),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd")], 14]],
                                                        65535
                                                    ],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u>"), vec![sym("+"), sym("err_used"), 4096], sym("err_cap")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("nb"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_w1s_grow_buf",
                                                                    sym("err_buf"),
                                                                    sym("err_used"),
                                                                    sym("err_cap"),
                                                                    sym("out_cap")
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("nb"), 0],
                                                            vec![sym("progn"), vec![sym("set!"), sym("grow_rc"), sym("nb")], vec![sym("break")]]
                                                        ],
                                                        vec![sym("set!"), sym("err_buf"), sym("nb")],
                                                        vec![sym("set!"), sym("err_cap"), vec![sym("shl"), sym("err_cap"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("rrc"),
                                                            sym("i64"),
                                                            vec![sym("sys"), sym("read"), sym("err_rd"), vec![sym("+"), sym("err_buf"), sym("err_used")], 4096]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("rrc"), -4],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("rrc"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("sys-void"), sym("close"), sym("err_rd")],
                                                                vec![sym("set!"), sym("err_open"), 0]
                                                            ],
                                                            vec![sym("set!"), sym("err_used"), vec![sym("+"), sym("err_used"), sym("rrc")]]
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
                                vec![sym("!="), sym("in_open"), 0],
                                vec![sym("sys-void"), sym("close"), sym("in_wr")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("out_open"), 0],
                                vec![sym("sys-void"), sym("close"), sym("out_rd")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("err_open"), 0],
                                vec![sym("sys-void"), sym("close"), sym("err_rd")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("grow_rc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("kill"), sym("pid"), 9],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), vec![sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0], -4],
                                        vec![sym("set!"), sym("grow_rc"), sym("grow_rc")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("out_buf"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("err_buf"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("grow_rc"), -2],
                                        vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                        vec![sym("call-void"), "rt_w1s_io_err"]
                                    ],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wst")], 0, 0],
                            vec![
                                sym("while"),
                                vec![sym("=="), vec![sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0], -4],
                                vec![sym("set!"), sym("pid"), sym("pid")]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("status"),
                                        sym("i64"),
                                        vec![
                                            sym("and"),
                                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("wst")], 0]],
                                            65535
                                        ]
                                    ],
                                    vec![sym("sig"), sym("i64"), vec![sym("and"), sym("status"), 127]],
                                    vec![
                                        sym("code"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sig"), 0],
                                            vec![sym("and"), vec![sym("shr"), sym("status"), 8], 255],
                                            vec![sym("-"), 0, sym("sig")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u>"), sym("out_used"), 536870880],
                                        vec![sym("u>"), sym("err_used"), 536870880]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("out_buf"), 0],
                                            vec![sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("err_buf"), 0],
                                            vec![sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                        ],
                                        vec![sym("call-void"), "rt_prim_oob"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                            vec![sym("need"), sym("i64"), vec![sym("+"), sym("out_used"), sym("err_used"), 256]],
                                            vec![
                                                sym("used_sb"),
                                                sym("i64"),
                                                vec![
                                                    sym("-"),
                                                    vec![sym("hp-get")],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("mlft"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("u>"), sym("used_sb"), sym("mlft")],
                                                vec![sym("u>"), sym("need"), vec![sym("-"), sym("mlft"), sym("used_sb")]]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("out_buf"), 0],
                                                    vec![sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("err_buf"), 0],
                                                    vec![sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                                ],
                                                vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                vec![sym("ret"), vec![None]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("=="), sym("err_used"), 0], vec![sym(">"), sym("err_buf"), 0]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")],
                                            vec![sym("set!"), sym("err_buf"), 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("out_buf"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]],
                                                0,
                                                sym("out_buf")
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]],
                                                0,
                                                sym("out_cap")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("err_buf"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65504]],
                                                0,
                                                sym("err_buf")
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65512]],
                                                0,
                                                sym("err_cap")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("out_s"),
                                                sym("val"),
                                                vec![sym("call"), "rt_w1s_str_from_buf", sym("out_buf"), sym("out_used")]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("out_buf"), 0],
                                            vec![sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("err_s"),
                                                    sym("val"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("err_used"), 0],
                                                        vec![sym("data"), "rt_d_empty"],
                                                        vec![sym("call"), "rt_w1s_str_from_buf", sym("err_buf"), sym("err_used")]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65504]], 0, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65512]], 0, 0],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("err_buf"), 0],
                                                vec![sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("l1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("err_s"), vec![None]]],
                                                    vec![sym("l2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("out_s"), sym("l1")]]
                                                ],
                                                vec![
                                                    sym("tailcall"),
                                                    "rt_b_cons",
                                                    vec![sym("fix-word"), vec![sym("shl"), sym("code"), 3]],
                                                    sym("l2")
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
}

/// Returns Wave 1 System Unix domain socket builtins (listen/connect/accept/read-line/write/close)
/// with a lock-protected FD table, capability checks, and ppoll-based bounded timeouts.
pub fn xa_air_rt_w1s_unix_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1s_ux_sb_chk",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1s_chk_cap", 8]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ux_lock",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_ux_fd_lock"]]],
                    vec![
                        sym("lkp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 432]]
                    ]
                ],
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
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("lkp"),
                    0,
                    vec![sym("or"), vec![sym("load"), sym("i64"), sym("lkp"), 0], 16]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ux_unlock",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("lkp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 432]]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("lkp"),
                    0,
                    vec![sym("and"), vec![sym("load"), sym("i64"), sym("lkp"), 0], -17]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_ux_fd_lock"]],
                    0,
                    0
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ux_fd_publish",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym("u>="), sym("fd"), 4096]],
                vec![
                    sym("progn"),
                    vec![sym("if"), vec![sym(">="), sym("fd"), 0], vec![sym("sys-void"), sym("close"), sym("fd")]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![sym("call-void"), "rt_w1s_ux_lock"],
            vec![
                sym("let*"),
                vec![
                    vec![sym("gp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_ux_fd_generation"]]],
                    vec![sym("gen"), sym("i64"), vec![sym("load"), sym("i64"), sym("gp"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("gen"), 281474976710655],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1s_ux_unlock"],
                        vec![sym("sys-void"), sym("close"), sym("fd")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![sym("set!"), sym("gen"), vec![sym("+"), sym("gen"), 1]],
                vec![sym("store"), sym("i64"), sym("gp"), 0, sym("gen")],
                vec![
                    sym("let"),
                    vec![vec![sym("handle"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("gen"), 12], sym("fd")]]],
                    vec![
                        sym("storex"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_unix_fd_tab"]],
                        sym("fd"),
                        8,
                        0,
                        sym("handle")
                    ],
                    vec![sym("call-void"), "rt_w1s_ux_unlock"],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("handle"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ux_fd_get",
            vec![vec![sym("handle_i"), sym("i64")], vec![sym("remove_p"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("handle_i"), 4096], vec![sym("ret"), -1]],
            vec![
                sym("let"),
                vec![vec![sym("fd"), sym("i64"), vec![sym("and"), sym("handle_i"), 4095]]],
                vec![sym("call-void"), "rt_w1s_ux_lock"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tab"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_unix_fd_tab"]]],
                        vec![sym("cur"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("tab"), sym("fd"), 8, 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("cur"), sym("handle_i")],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_ux_unlock"], vec![sym("ret"), -1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("remove_p"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("storex"), sym("i64"), sym("tab"), sym("fd"), 8, 0, 0],
                            vec![sym("call-void"), "rt_w1s_ux_unlock"],
                            vec![sym("ret"), sym("fd")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("dupfd"), sym("i64"), vec![sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                            vec![sym("call-void"), "rt_w1s_ux_unlock"],
                            vec![sym("ret"), sym("dupfd")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fill_sockaddr",
            vec![vec![sym("addr"), sym("i64")], vec![sym("path"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("memset"), vec![sym("i64->ptr"), sym("addr")], 0, 112],
            vec![
                sym("store"),
                sym("i16"),
                vec![sym("i64->ptr"), sym("addr")],
                0,
                vec![sym("trunc"), sym("i16"), 1]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("slen"), 0],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("addr"), 2]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("po"), 16]],
                        sym("slen")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_now_ns",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![sym("sys"), sym("clock_gettime"), 1, vec![sym("ptr->i64"), sym("ts")]]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), sym("rc")]],
                vec![
                    sym("ret"),
                    vec![
                        sym("+"),
                        vec![sym("*"), vec![sym("load"), sym("i64"), sym("ts"), 0], 1000000000],
                        vec![sym("load"), sym("i64"), sym("ts"), 8]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ppoll_fd",
            vec![vec![sym("fd"), sym("i64")], vec![sym("events"), sym("i64")], vec![sym("tmo_ns"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("pfd"), sym("ptr"), vec![sym("alloca"), 8]],
                    vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]
                ],
                vec![sym("store"), sym("i32"), sym("pfd"), 0, vec![sym("trunc"), sym("i32"), sym("fd")]],
                vec![sym("store"), sym("i16"), sym("pfd"), 4, vec![sym("trunc"), sym("i16"), sym("events")]],
                vec![sym("store"), sym("i16"), sym("pfd"), 6, vec![sym("trunc"), sym("i16"), 0]],
                vec![sym("store"), sym("i64"), sym("ts"), 0, vec![sym("sdiv"), sym("tmo_ns"), 1000000000]],
                vec![sym("store"), sym("i64"), sym("ts"), 8, vec![sym("srem"), sym("tmo_ns"), 1000000000]],
                vec![
                    sym("ret"),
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
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_listen",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("path")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("slen"), 1], vec![sym(">"), sym("slen"), 107]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    vec![
                        sym("let"),
                        vec![vec![sym("sfd"), sym("i64"), vec![sym("sys"), sym("socket"), 1, 524289, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("sfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("sfd"), 4096],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sa"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 112]]],
                                vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                                vec![
                                    sym("path_cstr"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16]
                                ]
                            ],
                            vec![sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("bind"), sym("sfd"), sym("sa"), 110], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("call"), "rt_w1s_stat_path", sym("path_cstr"), 1, sym("st")], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                                    vec![sym("ino"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 24]],
                                    vec![sym("dev"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 32]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 49152],
                                    vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), vec![sym("sys"), sym("fchmodat"), -100, sym("path_cstr"), 384, 0], 0],
                                        vec![sym("<"), vec![sym("sys"), sym("listen"), sym("sfd"), 16], 0]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("call"), "rt_w1s_stat_path", sym("path_cstr"), 1, sym("st")], 0],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("cur_mode"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                                                    vec![sym("cur_ino"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 24]],
                                                    vec![sym("cur_dev"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 32]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), vec![sym("and"), sym("cur_mode"), 61440], 49152],
                                                        vec![sym("=="), sym("cur_ino"), sym("ino")],
                                                        vec![sym("=="), sym("cur_dev"), sym("dev")]
                                                    ],
                                                    vec![sym("sys-void"), sym("unlinkat"), -100, sym("path_cstr"), 0]
                                                ]
                                            ]
                                        ],
                                        vec![sym("sys-void"), sym("close"), sym("sfd")],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("pub"), sym("val"), vec![sym("call"), "rt_w1s_ux_fd_publish", sym("sfd")]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("val->i64"), sym("pub")], 7],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("pc2"),
                                                    sym("i64"),
                                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("call"), "rt_w1s_stat_path", sym("pc2"), 1, sym("st")], 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("cur_mode"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                                                        vec![sym("cur_ino"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 24]],
                                                        vec![sym("cur_dev"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 32]]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), vec![sym("and"), sym("cur_mode"), 61440], 49152],
                                                            vec![sym("=="), sym("cur_ino"), sym("ino")],
                                                            vec![sym("=="), sym("cur_dev"), sym("dev")]
                                                        ],
                                                        vec![sym("sys-void"), sym("unlinkat"), -100, sym("pc2"), 0]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("ret"), sym("pub")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_connect",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("path")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("slen"), 1], vec![sym(">"), sym("slen"), 107]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    vec![
                        sym("let"),
                        vec![vec![sym("sfd"), sym("i64"), vec![sym("sys"), sym("socket"), 1, 524289, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("sfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("sfd"), 4096],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sa"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 112]]],
                                vec![sym("rc"), sym("i64"), -4]
                            ],
                            vec![sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            vec![
                                sym("while"),
                                vec![sym("=="), sym("rc"), -4],
                                vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("connect"), sym("sfd"), sym("sa"), 110]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("rc"), 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("tailcall"), "rt_w1s_ux_fd_publish", sym("sfd")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_accept",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("lfd"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("lfd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("cfd"), sym("i64"), -4]],
                        vec![
                            sym("while"),
                            vec![sym("=="), sym("cfd"), -4],
                            vec![sym("set!"), sym("cfd"), vec![sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 524288]]
                        ],
                        vec![sym("sys-void"), sym("close"), sym("lfd")],
                        vec![sym("if"), vec![sym("<"), sym("cfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![sym("tailcall"), "rt_w1s_ux_fd_publish", sym("cfd")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ux_read_line_impl",
            vec![vec![sym("h"), sym("val")], vec![sym("max_b"), sym("i64")], vec![sym("tmo_ms"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("fd"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![sym("deadline"), sym("i64"), -1]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                            0,
                            vec![sym("+"), sym("fd"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("tmo_ms"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("now"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("dl"), sym("i64")], vec![sym("ovf"), sym("b1")]],
                                    vec![sym("add-ovf"), sym("now"), vec![sym("*"), sym("tmo_ms"), 1000000]],
                                    vec![
                                        sym("if"),
                                        sym("ovf"),
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("deadline"), sym("dl")]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("cap"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym(">="), sym("tmo_ms"), 0], vec![sym("+"), sym("max_b"), 1], sym("max_b")]
                                ],
                                vec![sym("buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", sym("cap"), 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("buf"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, sym("buf")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, sym("cap")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("n"), sym("i64"), 0],
                                    vec![sym("got"), sym("i64"), 0],
                                    vec![sym("failed"), sym("i64"), 0],
                                    vec![sym("peek_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                                    vec![sym("pflags"), sym("i64"), vec![sym("if"), vec![sym(">="), sym("deadline"), 0], 66, 2]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), 1, 1],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("deadline"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("left"), 0],
                                                vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>="), sym("n"), sym("cap")],
                                        vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("rem_cap"), sym("i64"), vec![sym("-"), sym("cap"), sym("n")]],
                                            vec![
                                                sym("want"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym(">"), sym("rem_cap"), 4096], 4096, sym("rem_cap")]
                                            ],
                                            vec![
                                                sym("rc"),
                                                sym("i64"),
                                                vec![sym("sys"), sym("recvfrom"), sym("fd"), sym("peek_buf"), sym("want"), sym("pflags"), 0, 0]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym(">="), sym("deadline"), 0], vec![sym("=="), sym("rc"), -11]],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<="), sym("left"), 0],
                                                    vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("prc"), sym("i64"), vec![sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 1, sym("left")]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("=="), sym("prc"), -4], vec![sym(">"), sym("prc"), 0]],
                                                        vec![sym("continue")]
                                                    ],
                                                    vec![sym("set!"), sym("failed"), 1],
                                                    vec![sym("break")]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("rc"), 0],
                                            vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rc"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">="), sym("deadline"), 0], vec![sym("=="), sym("got"), 0]],
                                                    vec![sym("set!"), sym("failed"), 1]
                                                ],
                                                vec![sym("break")]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("j"), sym("i64"), 0], vec![sym("found_nl"), sym("i64"), 0]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("j"), sym("rc")],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("=="),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("peek_buf")], sym("j")]
                                                        ],
                                                        10
                                                    ],
                                                    vec![sym("progn"), vec![sym("set!"), sym("found_nl"), 1], vec![sym("break")]]
                                                ],
                                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("consume"),
                                                        sym("i64"),
                                                        vec![sym("if"), vec![sym("!="), sym("found_nl"), 0], vec![sym("+"), sym("j"), 1], sym("rc")]
                                                    ],
                                                    vec![sym("cflags"), sym("i64"), vec![sym("if"), vec![sym(">="), sym("deadline"), 0], 64, 0]],
                                                    vec![sym("off"), sym("i64"), 0],
                                                    vec![sym("c_err"), sym("i64"), 0]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("off"), sym("consume")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("crc"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("sys"),
                                                                    sym("recvfrom"),
                                                                    sym("fd"),
                                                                    vec![sym("+"), vec![sym("+"), sym("buf"), sym("n")], sym("off")],
                                                                    vec![sym("-"), sym("consume"), sym("off")],
                                                                    sym("cflags"),
                                                                    0,
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("crc"), -4],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym(">="), sym("deadline"), 0],
                                                                        vec![sym("<="), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]], 0]
                                                                    ],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("c_err"), 1], vec![sym("break")]]
                                                                ],
                                                                vec![sym("continue")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("and"), vec![sym(">="), sym("deadline"), 0], vec![sym("=="), sym("crc"), -11]],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<="), sym("left"), 0],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("c_err"), 1], vec![sym("break")]]
                                                                ],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![vec![sym("prc"), sym("i64"), vec![sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 1, sym("left")]]],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("or"), vec![sym("=="), sym("prc"), -4], vec![sym(">"), sym("prc"), 0]],
                                                                        vec![sym("continue")]
                                                                    ],
                                                                    vec![sym("set!"), sym("c_err"), 1],
                                                                    vec![sym("break")]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("crc"), 0],
                                                            vec![sym("progn"), vec![sym("set!"), sym("c_err"), 1], vec![sym("break")]]
                                                        ],
                                                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("crc")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("c_err"), 0],
                                                    vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                                ],
                                                vec![sym("set!"), sym("got"), 1],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("found_nl"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), sym("j")]],
                                                        vec![sym("break")]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), sym("consume")]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("!="), sym("failed"), 0], vec![sym("=="), sym("got"), 0]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">"), sym("n"), 0],
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], vec![sym("-"), sym("n"), 1]]
                                            ],
                                            13
                                        ]
                                    ],
                                    vec![sym("set!"), sym("n"), vec![sym("-"), sym("n"), 1]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                    vec![sym("ret"), sym("s")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_read_line",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1s_ux_read_line_impl", sym("h"), 16777216, -1]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_read_line_bounded",
            vec![
                vec![sym("h"), sym("val")],
                vec![sym("max_bytes"), sym("val")],
                vec![sym("timeout_ms"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![
                    vec![sym("mw"), sym("i64"), vec![sym("val->i64"), sym("max_bytes")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("mw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("mb"), sym("i64"), vec![sym("sar"), sym("mw"), 3]],
                        vec![sym("tm"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("mb"), 1],
                            vec![sym(">"), sym("mb"), 16777216],
                            vec![sym("<"), sym("tm"), 1],
                            vec![sym(">"), sym("tm"), 60000]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("tailcall"), "rt_w1s_ux_read_line_impl", sym("h"), sym("mb"), sym("tm")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_write",
            vec![vec![sym("h"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]],
                    vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("s")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("sw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("fd"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("so"), sym("i64"), vec![sym("-"), sym("sw"), 2]],
                            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                            vec![sym("p"), sym("i64"), vec![sym("+"), sym("so"), 16]],
                            vec![sym("rem"), sym("i64"), sym("slen")],
                            vec![sym("ok"), sym("i64"), 1]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("rem"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![sym("sys"), sym("sendto"), sym("fd"), sym("p"), sym("rem"), 16384, 0, 0]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), sym("rc"), 0],
                                    vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                ],
                                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), sym("rc")]],
                                vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), sym("rc")]]
                            ]
                        ],
                        vec![sym("sys-void"), sym("close"), sym("fd")],
                        vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("true")], vec![None]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_write_bounded",
            vec![vec![sym("h"), sym("val")], vec![sym("s"), sym("val")], vec![sym("timeout_ms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]],
                    vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("sw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tm"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("tm"), 1], vec![sym(">"), sym("tm"), 60000]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("fd"),
                                sym("i64"),
                                vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("now"), 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("deadline"), sym("i64"), 0]],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("dl"), sym("i64")], vec![sym("ovf"), sym("b1")]],
                                    vec![sym("add-ovf"), sym("now"), vec![sym("*"), sym("tm"), 1000000]],
                                    vec![
                                        sym("if"),
                                        sym("ovf"),
                                        vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![sym("set!"), sym("deadline"), sym("dl")]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("so"), sym("i64"), vec![sym("-"), sym("sw"), 2]],
                                        vec![sym("rem"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                                        vec![sym("p"), sym("i64"), vec![sym("+"), sym("so"), 16]],
                                        vec![sym("ok"), sym("i64"), 1]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym(">"), sym("rem"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("left"), 0],
                                                vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("rc"),
                                                    sym("i64"),
                                                    vec![sym("sys"), sym("sendto"), sym("fd"), sym("p"), sym("rem"), 16448, 0, 0]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("rc"), -11],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<="), sym("left"), 0],
                                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("prc"), sym("i64"), vec![sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 4, sym("left")]]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("or"), vec![sym("=="), sym("prc"), -4], vec![sym(">"), sym("prc"), 0]],
                                                            vec![sym("continue")]
                                                        ],
                                                        vec![sym("set!"), sym("ok"), 0],
                                                        vec![sym("break")]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("rc"), 0],
                                                vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                            ],
                                            vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), sym("rc")]],
                                            vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), sym("rc")]]
                                        ]
                                    ],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("true")], vec![None]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_unix_close",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("fd"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 1]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![sym("ret"), vec![sym("true")]]
                ]
            ]
        ]
    ]
}

/// Returns Wave 1 System native parse-lisp reader (|...| symbols, dotted pairs, #(...) vectors)
/// and 88-column format-program S-expression pretty-printer routines.
pub fn xa_air_rt_w1s_lisp_io_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1s_str_join_rev",
            vec![vec![sym("rchunks"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("val->i64"), sym("rchunks")], 7],
                vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("tot"), sym("i64"), 0],
                    vec![sym("cnt"), sym("i64"), 0],
                    vec![sym("cur"), sym("val"), sym("rchunks")]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("s"),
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
                            sym("set!"),
                            sym("tot"),
                            vec![
                                sym("+"),
                                sym("tot"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                    8
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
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
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cnt"), 1],
                    vec![
                        sym("ret"),
                        vec![
                            sym("load"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("rchunks")], 1]],
                            8
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("<="), sym("tot"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("tot")]],
                        vec![sym("wp"), sym("i64"), sym("tot")],
                        vec![sym("c2"), sym("val"), sym("rchunks")]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("c2")], 7], 1],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("s"),
                                    sym("val"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                        8
                                    ]
                                ],
                                vec![sym("so"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]]
                            ],
                            vec![sym("set!"), sym("wp"), vec![sym("-"), sym("wp"), sym("slen")]],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("slen"), 0],
                                vec![
                                    sym("memcpy"),
                                    vec![
                                        sym("i64->ptr"),
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16, sym("wp")]
                                    ],
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("so"), 16]],
                                    sym("slen")
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("c2"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                    16
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_pl_unesc",
            vec![vec![sym("src"), sym("val")], vec![sym("beg"), sym("i64")], vec![sym("end_i"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("raw_len"), sym("i64"), vec![sym("-"), sym("end_i"), sym("beg")]],
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("raw_len")]],
                    vec![
                        sym("si"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("src")], 2], 16]
                    ],
                    vec![
                        sym("di"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                    ],
                    vec![sym("i"), sym("i64"), sym("beg")],
                    vec![sym("wp"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("end_i")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("c"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("si")], sym("i")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("=="), sym("c"), 92], vec![sym("<"), sym("i"), sym("end_i")]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ec"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("si")], sym("i")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("ec"), 110],
                                    vec![sym("set!"), sym("c"), 10],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("ec"), 116],
                                        vec![sym("set!"), sym("c"), 9],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("ec"), 114],
                                            vec![sym("set!"), sym("c"), 13],
                                            vec![sym("set!"), sym("c"), sym("ec")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), sym("di")],
                            sym("wp"),
                            vec![sym("trunc"), sym("i8"), sym("c")]
                        ],
                        vec![sym("set!"), sym("wp"), vec![sym("+"), sym("wp"), 1]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oo")], 8, sym("wp")],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                        sym("wp"),
                        vec![sym("trunc"), sym("i8"), 0]
                    ]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_pl_is_fl",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![
                    vec![sym("i"), sym("i64"), 0],
                    vec![
                        sym("c0"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], 0]]
                    ],
                    vec![sym("has_dot_exp"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("c0"), 45], vec![sym("=="), sym("c0"), 43]],
                    vec![sym("set!"), sym("i"), 1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("d0"), sym("i64"), sym("i")]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("d"),
                                    sym("i64"),
                                    vec![
                                        sym("-"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                        ],
                                        48
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                vec![sym("break")]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("i"), sym("d0")], vec![sym("ret"), 0]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("=="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                ],
                                46
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![
                                sym("let"),
                                vec![vec![sym("d1"), sym("i64"), sym("i")]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("n")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("d"),
                                                sym("i64"),
                                                vec![
                                                    sym("-"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                                    ],
                                                    48
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                            vec![sym("break")]
                                        ],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("i"), sym("d1")], vec![sym("ret"), 0]],
                                vec![sym("set!"), sym("has_dot_exp"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("=="),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                    ],
                                    32
                                ],
                                101
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                            vec![sym("if"), vec![sym(">="), sym("i"), sym("n")], vec![sym("ret"), 0]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ec"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("=="), sym("ec"), 45], vec![sym("=="), sym("ec"), 43]],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("d2"), sym("i64"), sym("i")]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("n")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("d"),
                                                sym("i64"),
                                                vec![
                                                    sym("-"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                                    ],
                                                    48
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                            vec![sym("break")]
                                        ],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("i"), sym("d2")], vec![sym("ret"), 0]],
                                vec![sym("set!"), sym("has_dot_exp"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("i"), sym("n")], vec![sym("!="), sym("has_dot_exp"), 0]],
                        vec![sym("ret"), 1],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_pl_cache_syms",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("s0"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_quote"]]
                    ],
                    vec![
                        sym("s1"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_qq"]]
                    ],
                    vec![
                        sym("s2"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_unq"]]
                    ],
                    vec![
                        sym("s3"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_unqs"]]
                    ],
                    vec![
                        sym("s4"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_dot"]]
                    ],
                    vec![
                        sym("s5"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_veclit"]]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69752]],
                    0,
                    sym("s0")
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69760]],
                    0,
                    sym("s1")
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69768]],
                    0,
                    sym("s2")
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69776]],
                    0,
                    sym("s3")
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69784]],
                    0,
                    sym("s4")
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69792]],
                    0,
                    sym("s5")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_pl_err",
            vec![vec![sym("msg"), sym("val")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("let"),
                vec![vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]],
                vec![sym("store"), sym("val"), sym("av"), 0, sym("msg")],
                vec![sym("call-void"), "rt_b_error", 1, sym("av")],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_parse_lisp_core",
            vec![vec![sym("src"), sym("val")], vec![sym("as_val"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("src")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("src")], 2]],
                            8
                        ]
                    ],
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("slim"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 504]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("slim"), 0],
                                vec![sym("u<="), vec![sym("fp-get")], sym("slim")]
                            ],
                            vec![sym("call-void"), "rt_sb_stack_err"]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("f"),
                                    sym("i64"),
                                    vec![
                                        sym("-"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0],
                                        vec![sym("+"), sym("slen"), 1]
                                    ]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0, sym("f")],
                            vec![sym("if"), vec![sym("<"), sym("f"), 0], vec![sym("call-void"), "rt_sandbox_fuel_err"]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69752]], 0],
                            0
                        ],
                        vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0]
                    ],
                    vec![sym("call-void"), "rt_w1s_pl_cache_syms", sym("tc")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("has_cache"),
                            sym("b1"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69752]], 0],
                                0
                            ]
                        ],
                        vec![
                            sym("sym_q"),
                            sym("val"),
                            vec![
                                sym("if"),
                                sym("has_cache"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69752]], 0],
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_quote"]]
                            ]
                        ],
                        vec![
                            sym("sym_qq"),
                            sym("val"),
                            vec![
                                sym("if"),
                                sym("has_cache"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69760]], 0],
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_qq"]]
                            ]
                        ],
                        vec![
                            sym("sym_unq"),
                            sym("val"),
                            vec![
                                sym("if"),
                                sym("has_cache"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69768]], 0],
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_unq"]]
                            ]
                        ],
                        vec![
                            sym("sym_unqs"),
                            sym("val"),
                            vec![
                                sym("if"),
                                sym("has_cache"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69776]], 0],
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_unqs"]]
                            ]
                        ],
                        vec![
                            sym("sym_dot"),
                            sym("val"),
                            vec![
                                sym("if"),
                                sym("has_cache"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69784]], 0],
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_dot"]]
                            ]
                        ],
                        vec![
                            sym("sym_veclit"),
                            sym("val"),
                            vec![
                                sym("if"),
                                sym("has_cache"),
                                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69792]], 0],
                                vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_veclit"]]
                            ]
                        ],
                        vec![sym("delim_p"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1s_pl_delim"]]],
                        vec![sym("kbuf_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                        vec![sym("kstk_ovf"), sym("val"), vec![None]],
                        vec![sym("depth"), sym("i64"), 0],
                        vec![sym("cur_k"), sym("i64"), 0],
                        vec![sym("stk"), sym("val"), vec![None]],
                        vec![sym("cur_items"), sym("val"), vec![None]],
                        vec![sym("qstk"), sym("val"), vec![None]],
                        vec![sym("cur_q"), sym("val"), vec![None]],
                        vec![sym("idx"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("slen"), 2],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("sb_p"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("src")], 2], 16]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sb_p")], 0]],
                                        35
                                    ],
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sb_p")], 1]],
                                        33
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("idx"), 2],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("idx"), sym("slen")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("ch"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sb_p")], sym("idx")]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]],
                                            vec![sym("if"), vec![sym("=="), sym("ch"), 10], vec![sym("break")]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("idx"), sym("slen")],
                        vec![sym("call-void"), "rt_w1s_sb_tick"],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("base_p"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("src")], 2], 16]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("idx"), sym("slen")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("wc"),
                                            sym("i64"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base_p")], sym("idx")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("delim_p")], sym("wc")]
                                            ],
                                            2
                                        ],
                                        vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]],
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym(">="), sym("idx"), sym("slen")], vec![sym("break")]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base_p")], sym("idx")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("c"), 59],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("idx"), sym("slen")],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base_p")], sym("idx")]
                                                    ],
                                                    10
                                                ],
                                                vec![sym("break")]
                                            ],
                                            vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("idx"), sym("slen")],
                                            vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]]
                                        ],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("c"), 39],
                                        vec![sym("=="), sym("c"), 96],
                                        vec![sym("=="), sym("c"), 44]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("qsym"),
                                                sym("val"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("c"), 39],
                                                    sym("sym_q"),
                                                    vec![sym("if"), vec![sym("=="), sym("c"), 96], sym("sym_qq"), sym("sym_unq")]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("c"), 44],
                                                vec![sym("<"), sym("idx"), sym("slen")],
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base_p")], sym("idx")]
                                                    ],
                                                    64
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("qsym"), sym("sym_unqs")],
                                                vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("cur_q"), vec![sym("call"), "rt_b_cons", sym("qsym"), sym("cur_q")]],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("is_vec_open"),
                                            sym("b1"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("c"), 35],
                                                vec![sym("<"), vec![sym("+"), sym("idx"), 1], sym("slen")],
                                                vec![
                                                    sym("=="),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base_p")], vec![sym("+"), sym("idx"), 1]]
                                                    ],
                                                    40
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("c"), 40], sym("is_vec_open")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), vec![sym("if"), sym("is_vec_open"), 2, 1]]],
                                            vec![sym("set!"), sym("stk"), vec![sym("call"), "rt_b_cons", sym("cur_items"), sym("stk")]],
                                            vec![sym("set!"), sym("cur_items"), vec![None]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("depth"), 512],
                                                vec![
                                                    sym("storex"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("kbuf_i")],
                                                    sym("depth"),
                                                    8,
                                                    0,
                                                    sym("cur_k")
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("kstk_ovf"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_b_cons",
                                                        vec![sym("fix-word"), vec![sym("shl"), sym("cur_k"), 3]],
                                                        sym("kstk_ovf")
                                                    ]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("depth"), vec![sym("+"), sym("depth"), 1]],
                                            vec![sym("set!"), sym("cur_k"), vec![sym("if"), sym("is_vec_open"), 2, 1]],
                                            vec![sym("set!"), sym("qstk"), vec![sym("call"), "rt_b_cons", sym("cur_q"), sym("qstk")]],
                                            vec![sym("set!"), sym("cur_q"), vec![None]],
                                            vec![sym("continue")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("item"), sym("val"), vec![None]],
                                        vec![sym("is_dot"), sym("i64"), 0],
                                        vec![sym("have_item"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("c"), 41],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("depth"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_w1s_pl_err", vec![sym("data"), "rt_d_w1s_pl_unexp"]],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("val->i64"), sym("cur_q")], 7],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_w1s_pl_err", vec![sym("data"), "rt_d_w1s_pl_dang"]],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("fl"), sym("i64"), sym("cur_k")],
                                                    vec![sym("fkind"), sym("i64"), vec![sym("and"), sym("fl"), 3]],
                                                    vec![sym("dot_penult"), sym("b1"), vec![sym("!="), vec![sym("and"), sym("fl"), 8], 0]],
                                                    vec![sym("ritems"), sym("val"), sym("cur_items")]
                                                ],
                                                vec![sym("set!"), sym("cur_items"), vec![sym("call"), "rt_b_car", sym("stk")]],
                                                vec![sym("set!"), sym("stk"), vec![sym("call"), "rt_b_cdr", sym("stk")]],
                                                vec![sym("set!"), sym("depth"), vec![sym("-"), sym("depth"), 1]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("depth"), 512],
                                                    vec![
                                                        sym("set!"),
                                                        sym("cur_k"),
                                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("kbuf_i")], sym("depth"), 8, 0]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("set!"),
                                                            sym("cur_k"),
                                                            vec![sym("sar"), vec![sym("val->i64"), vec![sym("call"), "rt_b_car", sym("kstk_ovf")]], 3]
                                                        ],
                                                        vec![sym("set!"), sym("kstk_ovf"), vec![sym("call"), "rt_b_cdr", sym("kstk_ovf")]]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("cur_q"), vec![sym("call"), "rt_b_car", sym("qstk")]],
                                                vec![sym("set!"), sym("qstk"), vec![sym("call"), "rt_b_cdr", sym("qstk")]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("fkind"), 2],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("if"),
                                                            sym("dot_penult"),
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("call-void"), "rt_w1s_pl_err", vec![sym("data"), "rt_d_w1s_pl_vdot"]],
                                                                vec![sym("ret"), vec![None]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("as_val"), 0],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("rev"), sym("val"), vec![sym("call"), "rt_b_reverse", sym("ritems")]]],
                                                                vec![sym("set!"), sym("item"), vec![sym("call"), "rt_b_cons", sym("sym_veclit"), sym("rev")]]
                                                            ],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("vcnt"), sym("i64"), 0], vec![sym("vc"), sym("val"), sym("ritems")]],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("vc")], 7], 1],
                                                                    vec![sym("set!"), sym("vcnt"), vec![sym("+"), sym("vcnt"), 1]],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("vc"),
                                                                        vec![
                                                                            sym("load"),
                                                                            sym("val"),
                                                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("vc")], 1]],
                                                                            16
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("let*"),
                                                                    vec![
                                                                        vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("vcnt"), 8]]],
                                                                        vec![sym("vp"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                                                                        vec![sym("vi"), sym("i64"), vec![sym("-"), sym("vcnt"), 1]],
                                                                        vec![sym("vr"), sym("val"), sym("ritems")]
                                                                    ],
                                                                    vec![
                                                                        sym("store"),
                                                                        sym("i64"),
                                                                        vec![sym("i64->ptr"), sym("vp")],
                                                                        0,
                                                                        vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 104]
                                                                    ],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("vp")], 8, sym("vcnt")],
                                                                    vec![
                                                                        sym("while"),
                                                                        vec![sym(">="), sym("vi"), 0],
                                                                        vec![
                                                                            sym("storex"),
                                                                            sym("val"),
                                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("vp"), 16]],
                                                                            sym("vi"),
                                                                            8,
                                                                            0,
                                                                            vec![
                                                                                sym("load"),
                                                                                sym("val"),
                                                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("vr")], 1]],
                                                                                8
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("set!"),
                                                                            sym("vr"),
                                                                            vec![
                                                                                sym("load"),
                                                                                sym("val"),
                                                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("vr")], 1]],
                                                                                16
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("vi"), vec![sym("-"), sym("vi"), 1]]
                                                                    ],
                                                                    vec![sym("set!"), sym("item"), vec![sym("i64->val"), vec![sym("or"), sym("vp"), 5]]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            sym("dot_penult"),
                                                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("ritems")], 7], 1],
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("and"), vec![sym("val->i64"), vec![sym("call"), "rt_b_cdr", sym("ritems")]], 7],
                                                                1
                                                            ],
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("and"), vec![sym("val->i64"), vec![sym("call"), "rt_b_cddr", sym("ritems")]], 7],
                                                                1
                                                            ],
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("val->i64"), vec![sym("call"), "rt_b_cadr", sym("ritems")]],
                                                                vec![sym("val->i64"), sym("sym_dot")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![sym("acc"), sym("val"), vec![sym("call"), "rt_b_car", sym("ritems")]],
                                                                vec![sym("rc"), sym("val"), vec![sym("call"), "rt_b_cddr", sym("ritems")]]
                                                            ],
                                                            vec![
                                                                sym("while"),
                                                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("rc")], 7], 1],
                                                                vec![
                                                                    sym("set!"),
                                                                    sym("acc"),
                                                                    vec![sym("call"), "rt_b_cons", vec![sym("call"), "rt_b_car", sym("rc")], sym("acc")]
                                                                ],
                                                                vec![sym("set!"), sym("rc"), vec![sym("call"), "rt_b_cdr", sym("rc")]]
                                                            ],
                                                            vec![sym("set!"), sym("item"), sym("acc")]
                                                        ],
                                                        vec![sym("set!"), sym("item"), vec![sym("call"), "rt_b_reverse", sym("ritems")]]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("have_item"), 1]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("have_item"), 0],
                                            vec![sym("or"), vec![sym("=="), sym("c"), 34], vec![sym("=="), sym("c"), 124]]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("term"), sym("i64"), sym("c")],
                                                vec![sym("has_esc"), sym("i64"), 0],
                                                vec![sym("beg"), sym("i64"), vec![sym("+"), sym("idx"), 1]],
                                                vec![sym("j"), sym("i64"), vec![sym("+"), sym("idx"), 1]]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("j"), sym("slen")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("ch"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base_p")], sym("j")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("if"), vec![sym("=="), sym("ch"), sym("term")], vec![sym("break")]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("ch"), 92],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("set!"), sym("has_esc"), 1],
                                                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 2]]
                                                        ],
                                                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym(">="), sym("j"), sym("slen")],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("term"), 34],
                                                        vec![sym("call-void"), "rt_w1s_pl_err", vec![sym("data"), "rt_d_w1s_pl_ustr"]],
                                                        vec![sym("call-void"), "rt_w1s_pl_err", vec![sym("data"), "rt_d_w1s_pl_ubar"]]
                                                    ],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("idx"), vec![sym("+"), sym("j"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("=="), sym("term"), 124],
                                                    vec![sym("=="), sym("has_esc"), 0],
                                                    vec![sym("<="), vec![sym("-"), sym("j"), sym("beg")], 512]
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("item"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_intern_buf_ptr",
                                                        vec![sym("+"), sym("base_p"), sym("beg")],
                                                        vec![sym("-"), sym("j"), sym("beg")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("sv"),
                                                            sym("val"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("has_esc"), 0],
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_b_substring",
                                                                    sym("src"),
                                                                    vec![sym("fix-word"), vec![sym("shl"), sym("beg"), 3]],
                                                                    vec![sym("fix-word"), vec![sym("shl"), sym("j"), 3]]
                                                                ],
                                                                vec![sym("call"), "rt_w1s_pl_unesc", sym("src"), sym("beg"), sym("j")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("term"), 34],
                                                        vec![sym("set!"), sym("item"), sym("sv")],
                                                        vec![sym("set!"), sym("item"), vec![sym("call"), "rt_b_string_to_symbol", sym("sv")]]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("have_item"), 1]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("have_item"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("beg"), sym("i64"), sym("idx")], vec![sym("j"), sym("i64"), sym("idx")]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("j"), sym("slen")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("ch"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base_p")], sym("j")]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("!="),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("delim_p")], sym("ch")]
                                                            ],
                                                            0
                                                        ],
                                                        vec![sym("break")]
                                                    ],
                                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("idx"), sym("j")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("alen"), sym("i64"), vec![sym("-"), sym("j"), sym("beg")]],
                                                    vec![sym("ap"), sym("i64"), vec![sym("+"), sym("base_p"), sym("beg")]],
                                                    vec![
                                                        sym("c0"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ap")], 0]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("alen"), 1],
                                                        vec![sym("=="), vec![sym("or"), sym("c0"), 32], 116]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("item"), vec![sym("true")]],
                                                        vec![sym("set!"), sym("have_item"), 1]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("have_item"), 0],
                                                        vec![sym("=="), sym("alen"), 3],
                                                        vec![sym("=="), vec![sym("or"), sym("c0"), 32], 110],
                                                        vec![
                                                            sym("=="),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ap")], 1]],
                                                                32
                                                            ],
                                                            105
                                                        ],
                                                        vec![
                                                            sym("=="),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ap")], 2]],
                                                                32
                                                            ],
                                                            108
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("item"), vec![None]],
                                                        vec![sym("set!"), sym("have_item"), 1]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("have_item"), 0],
                                                        vec![sym("=="), sym("alen"), 1],
                                                        vec![sym("=="), sym("c0"), 46]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("item"), sym("sym_dot")],
                                                        vec![sym("set!"), sym("is_dot"), 1],
                                                        vec![sym("set!"), sym("have_item"), 1]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("have_item"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![sym("ni"), sym("i64"), 0],
                                                            vec![sym("neg"), sym("i64"), 0],
                                                            vec![sym("is_int"), sym("i64"), 1]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("c0"), 45],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("<="), sym("alen"), 1],
                                                                vec![sym("set!"), sym("is_int"), 0],
                                                                vec![sym("progn"), vec![sym("set!"), sym("neg"), 1], vec![sym("set!"), sym("ni"), 1]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("is_int"), 0],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("acc"), sym("i64"), 0]],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("<"), sym("ni"), sym("alen")],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![
                                                                            vec![
                                                                                sym("d"),
                                                                                sym("i64"),
                                                                                vec![
                                                                                    sym("-"),
                                                                                    vec![
                                                                                        sym("zext"),
                                                                                        sym("i64"),
                                                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ap")], sym("ni")]
                                                                                    ],
                                                                                    48
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("or"), vec![sym("<"), sym("d"), 0], vec![sym(">"), sym("d"), 9]],
                                                                            vec![sym("progn"), vec![sym("set!"), sym("is_int"), 0], vec![sym("break")]]
                                                                        ],
                                                                        vec![sym("set!"), sym("acc"), vec![sym("+"), vec![sym("*"), sym("acc"), 10], sym("d")]],
                                                                        vec![sym("set!"), sym("ni"), vec![sym("+"), sym("ni"), 1]]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), sym("is_int"), 0],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("<="), sym("alen"), 18],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("!="), sym("neg"), 0],
                                                                                vec![sym("set!"), sym("acc"), vec![sym("-"), 0, sym("acc")]]
                                                                            ],
                                                                            vec![sym("set!"), sym("item"), vec![sym("fix-word"), vec![sym("shl"), sym("acc"), 3]]],
                                                                            vec![sym("set!"), sym("have_item"), 1]
                                                                        ],
                                                                        vec![
                                                                            sym("let"),
                                                                            vec![
                                                                                vec![
                                                                                    sym("sub"),
                                                                                    sym("val"),
                                                                                    vec![
                                                                                        sym("call"),
                                                                                        "rt_b_substring",
                                                                                        sym("src"),
                                                                                        vec![sym("fix-word"), vec![sym("shl"), sym("beg"), 3]],
                                                                                        vec![sym("fix-word"), vec![sym("shl"), sym("j"), 3]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            vec![sym("set!"), sym("item"), vec![sym("call"), "rt_b_string_to_number", sym("sub")]],
                                                                            vec![sym("set!"), sym("have_item"), 1]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("have_item"), 0],
                                                                vec![
                                                                    sym("or"),
                                                                    vec![sym("u<="), vec![sym("-"), sym("c0"), 48], 9],
                                                                    vec![sym("=="), sym("c0"), 45],
                                                                    vec![sym("=="), sym("c0"), 43],
                                                                    vec![sym("=="), sym("c0"), 46]
                                                                ],
                                                                vec![sym("!="), vec![sym("call"), "rt_w1s_pl_is_fl", sym("ap"), sym("alen")], 0]
                                                            ],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("sub"),
                                                                        sym("val"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_substring",
                                                                            sym("src"),
                                                                            vec![sym("fix-word"), vec![sym("shl"), sym("beg"), 3]],
                                                                            vec![sym("fix-word"), vec![sym("shl"), sym("j"), 3]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("item"), vec![sym("call-rt"), "rt_b_f64", sym("sub")]],
                                                                vec![sym("set!"), sym("have_item"), 1]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("have_item"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<="), sym("alen"), 512],
                                                                    vec![sym("set!"), sym("item"), vec![sym("call"), "rt_intern_buf_ptr", sym("ap"), sym("alen")]],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![
                                                                            vec![
                                                                                sym("sub"),
                                                                                sym("val"),
                                                                                vec![
                                                                                    sym("call"),
                                                                                    "rt_b_substring",
                                                                                    sym("src"),
                                                                                    vec![sym("fix-word"), vec![sym("shl"), sym("beg"), 3]],
                                                                                    vec![sym("fix-word"), vec![sym("shl"), sym("j"), 3]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![sym("set!"), sym("item"), vec![sym("call"), "rt_b_string_to_symbol", sym("sub")]]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("have_item"), 1]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("val->i64"), sym("cur_q")], 7],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("qc"), sym("val"), sym("cur_q")]],
                                            vec![sym("set!"), sym("is_dot"), 0],
                                            vec![
                                                sym("while"),
                                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("qc")], 7], 1],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("qhead"), sym("val"), vec![sym("call"), "rt_b_car", sym("qc")]],
                                                        vec![sym("wrap"), sym("val"), vec![sym("call"), "rt_b_cons", sym("item"), vec![None]]]
                                                    ],
                                                    vec![sym("set!"), sym("item"), vec![sym("call"), "rt_b_cons", sym("qhead"), sym("wrap")]],
                                                    vec![sym("set!"), sym("qc"), vec![sym("call"), "rt_b_cdr", sym("qc")]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("cur_q"), vec![None]]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("b8"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("cur_k"), 4], 0], 8, 0]
                                            ],
                                            vec![
                                                sym("b4"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), sym("is_dot"), 0],
                                                        vec![sym("!="), vec![sym("and"), sym("cur_k"), 64], 0]
                                                    ],
                                                    4,
                                                    0
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("cur_k"),
                                            vec![sym("or"), vec![sym("and"), sym("cur_k"), 67], sym("b8"), sym("b4"), 64]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("cur_items"), vec![sym("call"), "rt_b_cons", sym("item"), sym("cur_items")]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), sym("depth"), 0],
                            vec![sym("!="), vec![sym("val->i64"), sym("cur_q")], 7]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_pl_err", vec![sym("data"), "rt_d_w1s_pl_uncl"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_b_reverse", sym("cur_items")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_parse_lisp",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), vec![sym("entry"), "rt_parse_lisp_val"]],
            vec![sym("tailcall"), "rt_w1s_parse_lisp_core", sym("s"), 1]
        ],
        vec![
            sym("routine"),
            "rt_parse_lisp",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1s_parse_lisp_core", sym("s"), 0]
        ],
        vec![
            sym("routine"),
            "rt_w1s_spaces",
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
            vec![
                sym("let"),
                vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("n")]]],
                vec![
                    sym("memset"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]],
                    32,
                    sym("n")
                ],
                vec![sym("ret"), sym("s")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_list_len",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("v")]], vec![sym("n"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![
                            sym("val->i64"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_proper_list_p",
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), sym("cur"), 7], 1],
                    vec![
                        sym("set!"),
                        sym("cur"),
                        vec![
                            sym("val->i64"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]], 16]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("cur"), 7], 1, 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_args_list",
            vec![vec![sym("forms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("val->i64"), sym("forms")], 7],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("args"), sym("val"), vec![sym("call"), "rt_b_car", sym("forms")]],
                    vec![sym("rest"), sym("val"), vec![sym("call"), "rt_b_cdr", sym("forms")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("val->i64"), sym("rest")], 7],
                        vec![sym("=="), vec![sym("call"), "rt_w1s_proper_list_p", sym("args")], 0]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_cli_args"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![sym("ret"), sym("args")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fmt_prog_push_rev",
            vec![
                vec![sym("items"), sym("val")],
                vec![sym("ind"), sym("i64")],
                vec![sym("sep"), sym("val")],
                vec![sym("stk"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("r"), sym("val"), vec![sym("call"), "rt_b_reverse", sym("items")]],
                    vec![sym("acc"), sym("val"), sym("stk")]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("r")], 7], 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("itm"), sym("val"), vec![sym("call"), "rt_b_car", sym("r")]],
                            vec![
                                sym("job_val"),
                                sym("val"),
                                vec![sym("call"), "rt_b_cons", sym("itm"), vec![sym("fix-word"), vec![sym("shl"), sym("ind"), 3]]]
                            ],
                            vec![
                                sym("job"),
                                sym("val"),
                                vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), 8], sym("job_val")]
                            ],
                            vec![
                                sym("sep_val"),
                                sym("val"),
                                vec![sym("call"), "rt_b_cons", sym("sep"), vec![sym("i64->val"), 0]]
                            ],
                            vec![
                                sym("sep_job"),
                                sym("val"),
                                vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), 0], sym("sep_val")]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("acc"),
                            vec![
                                sym("call"),
                                "rt_b_cons",
                                sym("sep_job"),
                                vec![sym("call"), "rt_b_cons", sym("job"), sym("acc")]
                            ]
                        ],
                        vec![sym("set!"), sym("r"), vec![sym("call"), "rt_b_cdr", sym("r")]]
                    ]
                ],
                vec![sym("ret"), sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fmt_flat_list",
            vec![vec![sym("xs"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("acc"), sym("val"), vec![None]], vec![sym("cur"), sym("val"), sym("xs")]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("el"), sym("val"), vec![sym("call"), "rt_b_car", sym("cur")]],
                            vec![sym("s"), sym("val"), vec![sym("call-rt"), "rt_b_format_sexp", sym("el")]],
                            vec![sym("nxt"), sym("val"), vec![sym("call"), "rt_b_cdr", sym("cur")]]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("nxt")], 7], 1],
                            vec![
                                sym("set!"),
                                sym("acc"),
                                vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_sp"], sym("acc")]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("tailcall"), "rt_w1s_str_join_rev", sym("acc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1s_fmt_one_form",
            vec![vec![sym("form"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("k_defun"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_defun_k"]]
                    ],
                    vec![
                        sym("k_let"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_let_k"]]
                    ],
                    vec![
                        sym("k_if"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_if_k"]]
                    ],
                    vec![
                        sym("k_list"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_list_k"]]
                    ],
                    vec![
                        sym("k_catch"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_catch_k"]]
                    ],
                    vec![
                        sym("k_while"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_while_k"]]
                    ],
                    vec![
                        sym("k_progn"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_progn_k"]]
                    ],
                    vec![
                        sym("k_and"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_and_k"]]
                    ],
                    vec![
                        sym("k_or"),
                        sym("val"),
                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "rt_d_w1s_or_k"]]
                    ],
                    vec![
                        sym("init_pair"),
                        sym("val"),
                        vec![sym("call"), "rt_b_cons", sym("form"), vec![sym("i64->val"), 0]]
                    ],
                    vec![
                        sym("init_job"),
                        sym("val"),
                        vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), 8], sym("init_pair")]
                    ],
                    vec![sym("stk"), sym("val"), vec![sym("call"), "rt_b_cons", sym("init_job"), vec![None]]],
                    vec![sym("out"), sym("val"), vec![None]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("stk")], 7], 1],
                    vec![sym("call-void"), "rt_w1s_sb_tick"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("top"), sym("val"), vec![sym("call"), "rt_b_car", sym("stk")]],
                            vec![sym("rem"), sym("val"), vec![sym("call"), "rt_b_cdr", sym("stk")]],
                            vec![
                                sym("tag"),
                                sym("i64"),
                                vec![sym("sar"), vec![sym("val->i64"), vec![sym("call"), "rt_b_car", sym("top")]], 3]
                            ],
                            vec![sym("payload"), sym("val"), vec![sym("call"), "rt_b_cdr", sym("top")]],
                            vec![sym("v"), sym("val"), vec![sym("call"), "rt_b_car", sym("payload")]],
                            vec![
                                sym("ind"),
                                sym("i64"),
                                vec![sym("sar"), vec![sym("val->i64"), vec![sym("call"), "rt_b_cdr", sym("payload")]], 3]
                            ]
                        ],
                        vec![sym("set!"), sym("stk"), sym("rem")],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tag"), 0],
                            vec![sym("set!"), sym("out"), vec![sym("call"), "rt_b_cons", sym("v"), sym("out")]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("v")], 7], 1],
                                    vec![sym("=="), vec![sym("call"), "rt_w1s_proper_list_p", sym("v")], 0]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("out"),
                                    vec![sym("call"), "rt_b_cons", vec![sym("call-rt"), "rt_b_format_sexp", sym("v")], sym("out")]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("hd"), sym("val"), vec![sym("call"), "rt_b_car", sym("v")]],
                                        vec![sym("n"), sym("i64"), vec![sym("call"), "rt_w1s_list_len", sym("v")]],
                                        vec![sym("handled"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_defun")]],
                                            vec![sym(">="), sym("n"), 4]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("nm"),
                                                    sym("val"),
                                                    vec![sym("call-rt"), "rt_b_format_sexp", vec![sym("call"), "rt_b_cadr", sym("v")]]
                                                ],
                                                vec![sym("ps"), sym("val"), vec![sym("call"), "rt_b_cadr", vec![sym("call"), "rt_b_cdr", sym("v")]]],
                                                vec![
                                                    sym("body"),
                                                    sym("val"),
                                                    vec![sym("call"), "rt_b_cddr", vec![sym("call"), "rt_b_cdr", sym("v")]]
                                                ],
                                                vec![
                                                    sym("pstr"),
                                                    sym("val"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), vec![sym("val->i64"), sym("ps")], 7],
                                                        vec![sym("data"), "rt_d_w1s_fp_empty_p"],
                                                        vec![sym("call-rt"), "rt_b_format_sexp", sym("ps")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("hdr"),
                                                    sym("val"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_str_append2",
                                                        vec![
                                                            sym("call"),
                                                            "rt_str_append2",
                                                            vec![sym("data"), "rt_d_lparen"],
                                                            vec![sym("data"), "rt_d_w1s_fp_defun_p"]
                                                        ],
                                                        vec![
                                                            sym("call"),
                                                            "rt_str_append2",
                                                            sym("nm"),
                                                            vec![sym("call"), "rt_str_append2", vec![sym("data"), "rt_d_sp"], sym("pstr")]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("bflat"), sym("val"), vec![sym("call"), "rt_w1s_fmt_flat_list", sym("body")]],
                                                vec![
                                                    sym("flat"),
                                                    sym("val"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_str_append2",
                                                        sym("hdr"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_str_append2",
                                                            vec![sym("data"), "rt_d_sp"],
                                                            vec![sym("call"), "rt_str_append2", sym("bflat"), vec![sym("data"), "rt_d_rparen"]]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("flen"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("flat")], 2]],
                                                        8
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), vec![sym("+"), sym("flen"), sym("ind")], 88],
                                                vec![sym("set!"), sym("out"), vec![sym("call"), "rt_b_cons", sym("flat"), sym("out")]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("nind"), sym("i64"), vec![sym("+"), sym("ind"), 2]],
                                                        vec![
                                                            sym("pad"),
                                                            sym("val"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_str_append2",
                                                                vec![sym("data"), "rt_d_nl"],
                                                                vec![sym("call"), "rt_w1s_spaces", sym("nind")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("rp_job"),
                                                            sym("val"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_b_cons",
                                                                vec![sym("i64->val"), 0],
                                                                vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_rparen"], vec![sym("i64->val"), 0]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("stk"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_w1s_fmt_prog_push_rev",
                                                            sym("body"),
                                                            sym("nind"),
                                                            sym("pad"),
                                                            vec![sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("out"), vec![sym("call"), "rt_b_cons", sym("hdr"), sym("out")]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("handled"), 1]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("handled"), 0],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("flat"), sym("val"), vec![sym("call-rt"), "rt_b_format_sexp", sym("v")]],
                                                vec![
                                                    sym("flen"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("flat")], 2]],
                                                        8
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), vec![sym("+"), sym("flen"), sym("ind")], 88],
                                                vec![sym("set!"), sym("out"), vec![sym("call"), "rt_b_cons", sym("flat"), sym("out")]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("rp_job"),
                                                            sym("val"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_b_cons",
                                                                vec![sym("i64->val"), 0],
                                                                vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_rparen"], vec![sym("i64->val"), 0]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_let")]],
                                                            vec![sym(">="), sym("n"), 3],
                                                            vec![
                                                                sym("=="),
                                                                vec![sym("and"), vec![sym("val->i64"), vec![sym("call"), "rt_b_cadr", sym("v")]], 7],
                                                                1
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("bnds"), sym("val"), vec![sym("call"), "rt_b_cadr", sym("v")]],
                                                                vec![sym("body"), sym("val"), vec![sym("call"), "rt_b_cddr", sym("v")]],
                                                                vec![sym("bindind"), sym("i64"), vec![sym("+"), sym("ind"), 6]],
                                                                vec![sym("bodyind"), sym("i64"), vec![sym("+"), sym("ind"), 2]],
                                                                vec![
                                                                    sym("bpad"),
                                                                    sym("val"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        vec![sym("data"), "rt_d_nl"],
                                                                        vec![sym("call"), "rt_w1s_spaces", sym("bindind")]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("pad"),
                                                                    sym("val"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        vec![sym("data"), "rt_d_nl"],
                                                                        vec![sym("call"), "rt_w1s_spaces", sym("bodyind")]
                                                                    ]
                                                                ],
                                                                vec![sym("s1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                vec![
                                                                    sym("s2"),
                                                                    sym("val"),
                                                                    vec![sym("call"), "rt_w1s_fmt_prog_push_rev", sym("body"), sym("bodyind"), sym("pad"), sym("s1")]
                                                                ],
                                                                vec![sym("s3"), sym("val"), vec![sym("call"), "rt_b_cons", sym("rp_job"), sym("s2")]],
                                                                vec![
                                                                    sym("s4"),
                                                                    sym("val"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_w1s_fmt_prog_push_rev",
                                                                        vec![sym("call"), "rt_b_cdr", sym("bnds")],
                                                                        sym("bindind"),
                                                                        sym("bpad"),
                                                                        sym("s3")
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("b0"),
                                                                    sym("val"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        vec![sym("call"), "rt_b_car", sym("bnds")],
                                                                        vec![sym("fix-word"), vec![sym("shl"), sym("bindind"), 3]]
                                                                    ]
                                                                ],
                                                                vec![sym("b0_job"), sym("val"), vec![sym("call"), "rt_b_cons", vec![sym("i64->val"), 8], sym("b0")]]
                                                            ],
                                                            vec![sym("set!"), sym("stk"), vec![sym("call"), "rt_b_cons", sym("b0_job"), sym("s4")]],
                                                            vec![
                                                                sym("set!"),
                                                                sym("out"),
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_b_cons",
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        vec![sym("data"), "rt_d_lparen"],
                                                                        vec![sym("data"), "rt_d_w1s_fp_let_p"]
                                                                    ],
                                                                    sym("out")
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("handled"), 1]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), sym("handled"), 0],
                                                            vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_if")]],
                                                            vec![sym("or"), vec![sym("=="), sym("n"), 3], vec![sym("=="), sym("n"), 4]]
                                                        ],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("tst"), sym("val"), vec![sym("call"), "rt_b_cadr", sym("v")]],
                                                                vec![
                                                                    sym("thn"),
                                                                    sym("val"),
                                                                    vec![sym("call"), "rt_b_cadr", vec![sym("call"), "rt_b_cdr", sym("v")]]
                                                                ],
                                                                vec![sym("r3"), sym("val"), vec![sym("call"), "rt_b_cddr", vec![sym("call"), "rt_b_cdr", sym("v")]]],
                                                                vec![
                                                                    sym("pad"),
                                                                    sym("val"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        vec![sym("data"), "rt_d_nl"],
                                                                        vec![sym("call"), "rt_w1s_spaces", vec![sym("+"), sym("ind"), 2]]
                                                                    ]
                                                                ],
                                                                vec![sym("s1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                vec![sym("s2"), sym("val"), sym("s1")]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("r3")], 7], 1],
                                                                vec![
                                                                    sym("let*"),
                                                                    vec![
                                                                        vec![
                                                                            sym("alt_job"),
                                                                            sym("val"),
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                vec![sym("i64->val"), 8],
                                                                                vec![
                                                                                    sym("call"),
                                                                                    "rt_b_cons",
                                                                                    vec![sym("call"), "rt_b_car", sym("r3")],
                                                                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("ind"), 2], 3]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("pad_job"),
                                                                            sym("val"),
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                vec![sym("i64->val"), 0],
                                                                                vec![sym("call"), "rt_b_cons", sym("pad"), vec![sym("i64->val"), 0]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("s2"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            sym("pad_job"),
                                                                            vec![sym("call"), "rt_b_cons", sym("alt_job"), sym("s1")]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("thn_job"),
                                                                        sym("val"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            vec![sym("i64->val"), 8],
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                sym("thn"),
                                                                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("ind"), 2], 3]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("pad_job"),
                                                                        sym("val"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            vec![sym("i64->val"), 0],
                                                                            vec![sym("call"), "rt_b_cons", sym("pad"), vec![sym("i64->val"), 0]]
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("tst_job"),
                                                                        sym("val"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            vec![sym("i64->val"), 8],
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                sym("tst"),
                                                                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("ind"), 4], 3]]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("set!"),
                                                                    sym("stk"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        sym("tst_job"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            sym("pad_job"),
                                                                            vec![sym("call"), "rt_b_cons", sym("thn_job"), sym("s2")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("set!"),
                                                                    sym("out"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_str_append2",
                                                                            vec![sym("data"), "rt_d_lparen"],
                                                                            vec![sym("data"), "rt_d_w1s_fp_if_p"]
                                                                        ],
                                                                        sym("out")
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("handled"), 1]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), sym("handled"), 0],
                                                            vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_while")]],
                                                            vec![sym(">="), sym("n"), 3]
                                                        ],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("wcond"), sym("val"), vec![sym("call"), "rt_b_cadr", sym("v")]],
                                                                vec![sym("body"), sym("val"), vec![sym("call"), "rt_b_cddr", sym("v")]],
                                                                vec![sym("nind"), sym("i64"), vec![sym("+"), sym("ind"), 2]],
                                                                vec![
                                                                    sym("pad"),
                                                                    sym("val"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        vec![sym("data"), "rt_d_nl"],
                                                                        vec![sym("call"), "rt_w1s_spaces", sym("nind")]
                                                                    ]
                                                                ],
                                                                vec![sym("s1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                vec![
                                                                    sym("s2"),
                                                                    sym("val"),
                                                                    vec![sym("call"), "rt_w1s_fmt_prog_push_rev", sym("body"), sym("nind"), sym("pad"), sym("s1")]
                                                                ],
                                                                vec![
                                                                    sym("cjob"),
                                                                    sym("val"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        vec![sym("i64->val"), 8],
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            sym("wcond"),
                                                                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("ind"), 7], 3]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("stk"), vec![sym("call"), "rt_b_cons", sym("cjob"), sym("s2")]],
                                                            vec![
                                                                sym("set!"),
                                                                sym("out"),
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_b_cons",
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        vec![sym("data"), "rt_d_lparen"],
                                                                        vec![sym("data"), "rt_d_w1s_fp_while_p"]
                                                                    ],
                                                                    sym("out")
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("handled"), 1]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("handled"), 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("is_blk"), sym("i64"), 0]],
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_list")]],
                                                                        vec![sym(">="), sym("n"), 4]
                                                                    ],
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_catch")]],
                                                                        vec![sym(">="), sym("n"), 2]
                                                                    ],
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_progn")]],
                                                                        vec![sym(">="), sym("n"), 2]
                                                                    ],
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_and")]],
                                                                        vec![sym(">="), sym("n"), 3]
                                                                    ],
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("=="), vec![sym("val->i64"), sym("hd")], vec![sym("val->i64"), sym("k_or")]],
                                                                        vec![sym(">="), sym("n"), 3]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("is_blk"), 1]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("is_blk"), 0],
                                                                vec![
                                                                    sym("let*"),
                                                                    vec![
                                                                        vec![sym("nind"), sym("i64"), vec![sym("+"), sym("ind"), 2]],
                                                                        vec![
                                                                            sym("pad"),
                                                                            sym("val"),
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_str_append2",
                                                                                vec![sym("data"), "rt_d_nl"],
                                                                                vec![sym("call"), "rt_w1s_spaces", sym("nind")]
                                                                            ]
                                                                        ],
                                                                        vec![sym("s1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                        vec![sym("bname"), sym("val"), vec![sym("call"), "rt_b_symbol_to_string", sym("hd")]]
                                                                    ],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("stk"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_w1s_fmt_prog_push_rev",
                                                                            vec![sym("call"), "rt_b_cdr", sym("v")],
                                                                            sym("nind"),
                                                                            sym("pad"),
                                                                            sym("s1")
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("out"),
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            vec![sym("call"), "rt_str_append2", vec![sym("data"), "rt_d_lparen"], sym("bname")],
                                                                            sym("out")
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![sym("set!"), sym("out"), vec![sym("call"), "rt_b_cons", sym("flat"), sym("out")]]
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
                vec![sym("tailcall"), "rt_w1s_str_join_rev", sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_format_program",
            vec![vec![sym("forms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("let"),
                    vec![vec![sym("slim"), sym("i64"), vec![sym("tc-load"), sym("stack-limit")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("slim"), 0],
                            vec![sym("u<="), vec![sym("fp-get")], sym("slim")]
                        ],
                        vec![sym("call-void"), "rt_sb_stack_err"]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_w1s_sb_tick"],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("val->i64"), sym("forms")], 7],
                vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("val"), sym("forms")], vec![sym("acc"), sym("val"), vec![None]]],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("call-void"), "rt_w1s_sb_tick"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("f"), sym("val"), vec![sym("call"), "rt_b_car", sym("cur")]],
                            vec![sym("nxt"), sym("val"), vec![sym("call"), "rt_b_cdr", sym("cur")]],
                            vec![sym("fstr"), sym("val"), vec![sym("call"), "rt_w1s_fmt_one_form", sym("f")]]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("fstr"), sym("acc")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("nxt")], 7], 1],
                            vec![
                                sym("set!"),
                                sym("acc"),
                                vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_w1s_fp_nl2"], sym("acc")]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("set!"),
                    sym("acc"),
                    vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_w1s_fp_nl"], sym("acc")]
                ],
                vec![sym("tailcall"), "rt_w1s_str_join_rev", sym("acc")]
            ]
        ]
    ]
}

/// Returns Wave 1 System CLI entry helpers for loading file/source arguments and emitting
/// formatted S-exp, raw string, binary ELF, or hex-decoded ELF outputs.
pub fn xa_air_rt_w1s_cli_routines() -> Val {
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
                        sym("slen"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2]],
                            8
                        ]
                    ],
                    vec![sym("pos"), sym("i64"), 0],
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
                                vec![
                                    sym("!="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), sym("eol")]],
                                    10
                                ]
                            ],
                            vec![sym("set!"), sym("eol"), vec![sym("+"), sym("eol"), 1]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("ls"), sym("i64"), sym("pos")], vec![sym("le"), sym("i64"), sym("eol")]],
                            vec![
                                sym("set!"),
                                sym("pos"),
                                vec![sym("if"), vec![sym("<"), sym("eol"), sym("slen")], vec![sym("+"), sym("eol"), 1], sym("eol")]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("ls"), sym("le")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), sym("ls")]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("c"), 32],
                                            vec![sym("=="), sym("c"), 9],
                                            vec![sym("=="), sym("c"), 13]
                                        ],
                                        vec![sym("set!"), sym("ls"), vec![sym("+"), sym("ls"), 1]],
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym(">"), sym("le"), sym("ls")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), vec![sym("-"), sym("le"), 1]]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("c"), 32],
                                            vec![sym("=="), sym("c"), 9],
                                            vec![sym("=="), sym("c"), 13]
                                        ],
                                        vec![sym("set!"), sym("le"), vec![sym("-"), sym("le"), 1]],
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("<"), sym("ls"), sym("le")],
                                    vec![
                                        sym("!="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("bp"), sym("ls")]],
                                        35
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("fname"),
                                            sym("val"),
                                            vec![
                                                sym("call"),
                                                "rt_b_substring",
                                                sym("content"),
                                                vec![sym("fix-word"), vec![sym("shl"), sym("ls"), 3]],
                                                vec![sym("fix-word"), vec![sym("shl"), sym("le"), 3]]
                                            ]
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
                                            vec![sym("set!"), sym("forms"), sym("tl")],
                                            vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("hd"), sym("acc")]]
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
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("cstr"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sobj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sobj")], 8]],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sobj"), 16]]],
                    vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cstr")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("slen")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cc"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("cp"), sym("i")]]
                            ]
                        ],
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
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("cp"), sym("slen")]],
                        0
                    ],
                    vec![sym("ret"), 1],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_validate_u64",
            vec![vec![sym("val_cstr"), sym("i64")], vec![sym("max_v"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("val_cstr"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("val_cstr")]],
                    vec![sym("acc"), sym("i64"), 0],
                    vec![sym("n"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("c"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("n")]]
                            ]
                        ],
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
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("val_cstr"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("val_cstr")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("c0"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), 0]]
                        ]
                    ],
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
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("i")]]
                                ]
                            ],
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
            vec![
                vec![sym("flag_cstr"), sym("i64")],
                vec![sym("val_cstr"), sym("i64")],
                vec![sym("detail"), sym("val")]
            ],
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
        ],
        vec![
            sym("routine"),
            "rt_cli_is_val_flag",
            vec![vec![sym("arg"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_call"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_arg"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_args"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_filearg"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_filearg2"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_alnfile"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_alnman"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_out"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_outelf"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_outhex"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_jitaln"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_rinit"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_rstep"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_rreply"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_tsep"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_sfile"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_cli_is_bool_flag",
            vec![vec![sym("arg"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_raw"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_fmtp"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_gcst"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_prof"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_profj"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_sbw"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_compd"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_notc"]],
                    0
                ],
                vec![sym("ret"), 1]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_cli_validate_flags",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("argc"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argc"]], 0]
                    ],
                    vec![
                        sym("argv"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]], 0]
                    ],
                    vec![sym("i"), sym("i64"), 1]
                ],
                vec![sym("if"), vec![sym("=="), sym("argv"), 0], vec![sym("ret")]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("arg"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("arg"), 0], vec![sym("break")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_dd"]],
                                0
                            ],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("if"),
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
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("i"), sym("argc")],
                                    vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            sym("i64"),
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_cli_validate_u64", sym("v"), 4294967296], 0],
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
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_s"]],
                                0
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("i"), sym("argc")],
                                    vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            sym("i64"),
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_cli_validate_u64", sym("v"), 1099511627776], 0],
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
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_bench"]],
                                0
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("i"), sym("argc")],
                                    vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            sym("i64"),
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_cli_validate_u64", sym("v"), 4294967295], 0],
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
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_cli_cstr_eq_str", sym("arg"), vec![sym("data"), "rt_d_w1s_fl_intarg"]],
                                0
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("i"), sym("argc")],
                                    vec![sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            sym("i64"),
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_cli_validate_int", sym("v")], 0],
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
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_cli_is_val_flag", sym("arg")], 0],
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
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_cli_is_bool_flag", sym("arg")], 0],
                            vec![sym("progn"), vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]], vec![sym("continue")]]
                        ],
                        vec![sym("call-void"), "rt_cli_vcf_die_unknown", sym("arg")],
                        vec![sym("break")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_repl_cstr_eq",
            vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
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
                        sym("let"),
                        vec![
                            vec![
                                sym("ca"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pa"), sym("i")]]
                            ],
                            vec![
                                sym("cb"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pb"), sym("i")]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("ca"), sym("cb")], vec![sym("ret"), 0]],
                        vec![sym("if"), vec![sym("=="), sym("ca"), 0], vec![sym("ret"), 1]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_repl_readline",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("line_buf"), sym("i64")],
                vec![sym("in_buf"), sym("i64")],
                vec![sym("st_ptr"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), sym("line_buf")]],
                    vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), sym("in_buf")]],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("st_ptr")]],
                    vec![sym("n"), sym("i64"), 0],
                    vec![sym("got"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("pos"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 0]],
                            vec![sym("end_i"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 8]],
                            vec![sym("ch"), sym("i64"), -1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pos"), sym("end_i")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("set!"),
                                    sym("ch"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("ip"), sym("pos")]]
                                ],
                                vec![sym("store"), sym("i64"), sym("sp"), 0, vec![sym("+"), sym("pos"), 1]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("read"), sym("fd"), sym("in_buf"), 65536]]],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("break")]],
                                    vec![sym("store"), sym("i64"), sym("sp"), 8, sym("rc")],
                                    vec![
                                        sym("set!"),
                                        sym("ch"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("ip"), 0]]
                                    ],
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
                            sym("if"),
                            vec![sym("<"), sym("n"), 65534],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i8"), sym("lp"), sym("n"), vec![sym("trunc"), sym("i8"), sym("ch")]],
                                vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">"), sym("n"), 0],
                        vec![
                            sym("=="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lp"), vec![sym("-"), sym("n"), 1]]],
                            13
                        ]
                    ],
                    vec![sym("set!"), sym("n"), vec![sym("-"), sym("n"), 1]]
                ],
                vec![sym("store"), sym("i8"), sym("lp"), sym("n"), vec![sym("trunc"), sym("i8"), 0]],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_run_repl",
            vec![
                vec![sym("init_cstr"), sym("i64")],
                vec![sym("step_cstr"), sym("i64")],
                vec![sym("reply_cstr"), sym("i64")],
                vec![sym("tsep_cstr"), sym("i64")],
                vec![sym("sfile_cstr"), sym("i64")],
                vec![sym("raw_flag"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![
                sym("let"),
                vec![vec![sym("etab"), sym("i64"), vec![sym("sym-addr"), "xa_exports_table"]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("init_cstr"), 0], vec![sym("=="), sym("step_cstr"), 0]],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_bad_call"]],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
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
                                sym("if"),
                                vec![sym("!="), sym("reply_cstr"), 0],
                                vec![sym("call"), "rt_find_export", sym("etab"), sym("reply_cstr")],
                                vec![None]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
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
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_bad_call"]],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("state"), sym("val"), vec![sym("call"), "rt_apply_list", sym("init_clo"), vec![None]]],
                            vec![sym("fd"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sfile_cstr"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("fd"), vec![sym("sys"), sym("openat"), -100, sym("sfile_cstr"), 0, 0]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("fd"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("line_buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                vec![sym("turn_buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 1048576, 0]],
                                vec![sym("in_buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                vec![sym("rb_st_addr"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![sym("turn_num"), sym("i64"), 0],
                                vec![sym("eof_flag"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("<="), sym("line_buf"), 0],
                                    vec![sym("<="), sym("turn_buf"), 0],
                                    vec![sym("<="), sym("in_buf"), 0]
                                ],
                                vec![
                                    sym("progn"),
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
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rb_st_addr")], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rb_st_addr")], 8, 0],
                            vec![
                                sym("while"),
                                vec![sym("=="), sym("eof_flag"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tlen"), sym("i64"), 0]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("tsep_cstr"), 0],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("rlen"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_cli_repl_readline",
                                                            sym("fd"),
                                                            sym("line_buf"),
                                                            sym("in_buf"),
                                                            sym("rb_st_addr")
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("rlen"), 0],
                                                    vec![sym("progn"), vec![sym("set!"), sym("eof_flag"), 1], vec![sym("break")]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("call"), "rt_cli_repl_cstr_eq", sym("line_buf"), sym("tsep_cstr")], 0],
                                                    vec![sym("break")]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("tlen"), 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("tlen"), 1048570],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("store"),
                                                                sym("i8"),
                                                                vec![sym("i64->ptr"), sym("turn_buf")],
                                                                sym("tlen"),
                                                                vec![sym("trunc"), sym("i8"), 10]
                                                            ],
                                                            vec![sym("set!"), sym("tlen"), vec![sym("+"), sym("tlen"), 1]]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym(">"), sym("rlen"), 0],
                                                        vec![sym("<"), vec![sym("+"), sym("tlen"), sym("rlen")], 1048570]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("memcpy"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("turn_buf"), sym("tlen")]],
                                                            vec![sym("i64->ptr"), sym("line_buf")],
                                                            sym("rlen")
                                                        ],
                                                        vec![sym("set!"), sym("tlen"), vec![sym("+"), sym("tlen"), sym("rlen")]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("rlen"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_cli_repl_readline",
                                                        sym("fd"),
                                                        sym("line_buf"),
                                                        sym("in_buf"),
                                                        sym("rb_st_addr")
                                                    ]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("<"), sym("rlen"), 0], vec![sym("break")]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("rlen"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("memcpy"),
                                                        vec![sym("i64->ptr"), sym("turn_buf")],
                                                        vec![sym("i64->ptr"), sym("line_buf")],
                                                        sym("rlen")
                                                    ],
                                                    vec![sym("set!"), sym("tlen"), sym("rlen")]
                                                ]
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
                                            vec![sym("s"), sym("i64"), 0],
                                            vec![sym("e"), sym("i64"), sym("tlen")]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("s"), sym("e")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("tp"), sym("s")]]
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
                                                    vec![sym("set!"), sym("s"), vec![sym("+"), sym("s"), 1]],
                                                    vec![sym("break")]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym(">"), sym("e"), sym("s")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("tp"), vec![sym("-"), sym("e"), 1]]]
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
                                                    vec![sym("set!"), sym("e"), vec![sym("-"), sym("e"), 1]],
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
                                                vec![
                                                    sym("=="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("tp"), sym("s")]],
                                                    35
                                                ]
                                            ],
                                            vec![sym("continue")]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("-"), sym("e"), sym("s")], 4],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c0"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("tp"), sym("s")]],
                                                            32
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("c1"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("tp"), vec![sym("+"), sym("s"), 1]]],
                                                            32
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("c2"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("tp"), vec![sym("+"), sym("s"), 2]]],
                                                            32
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("c3"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("tp"), vec![sym("+"), sym("s"), 3]]],
                                                            32
                                                        ]
                                                    ]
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
                                                            sym("if"),
                                                            vec![sym("!="), sym("reply_cstr"), 0],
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
                                                vec![sym("set!"), sym("turn_num"), vec![sym("+"), sym("turn_num"), 1]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("raw_flag"), 0],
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
                                ]
                            ],
                            vec![sym("sys-void"), sym("munmap"), sym("line_buf"), 65536],
                            vec![sym("sys-void"), sym("munmap"), sym("turn_buf"), 1048576],
                            vec![sym("sys-void"), sym("munmap"), sym("in_buf"), 65536],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("sfile_cstr"), 0], vec![sym(">="), sym("fd"), 0]],
                                vec![sym("sys-void"), sym("close"), sym("fd")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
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
                        sym("npfx_clo"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_find_export",
                            sym("etab"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1s_dmn_pfx"]], 2], 16]
                        ]
                    ],
                    vec![
                        sym("ncomp_clo"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_find_export",
                            sym("etab"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1s_dmn_comp"]], 2], 16]
                        ]
                    ],
                    vec![
                        sym("neutral"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("val->i64"), sym("npfx_clo")], 0],
                                vec![sym("!="), vec![sym("val->i64"), sym("ncomp_clo")], 0]
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("pfx_clo"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("neutral"), 0],
                            sym("npfx_clo"),
                            vec![
                                sym("call"),
                                "rt_find_export",
                                sym("etab"),
                                vec![
                                    sym("+"),
                                    vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1s_pfx_build"]], 2],
                                    16
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("comp_clo"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("neutral"), 0],
                            sym("ncomp_clo"),
                            vec![
                                sym("call"),
                                "rt_find_export",
                                sym("etab"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1s_comp_pfx"]], 2], 16]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("val->i64"), sym("pfx_clo")], 0],
                        vec![sym("=="), vec![sym("val->i64"), sym("comp_clo")], 0]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_bad_call"]],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("pfx"), sym("val"), vec![sym("call"), "rt_apply_list", sym("pfx_clo"), vec![None]]]],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("let"),
                            vec![vec![sym("line"), sym("val"), vec![sym("call"), "rt_b_read_line"]]],
                            vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("line")], 7], vec![sym("break")]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("lobj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("line")], 2]],
                                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("lobj")], 8]]
                                ],
                                vec![sym("if"), vec![sym("<="), sym("slen"), 0], vec![sym("continue")]],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("lobj"), 16]]],
                                        vec![
                                            sym("b0"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lp"), 0]]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("b0"), 113], vec![sym("break")]],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("is_man"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("b0"), 109], 1, 0]],
                                            vec![sym("p1"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("p1"), sym("slen")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lp"), sym("p1")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("=="), sym("c"), 9], vec![sym("=="), sym("c"), 32]],
                                                    vec![sym("break")]
                                                ],
                                                vec![sym("set!"), sym("p1"), vec![sym("+"), sym("p1"), 1]]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym(">="), sym("p1"), sym("slen")], vec![sym("continue")]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("p2"), sym("i64"), vec![sym("+"), sym("p1"), 1]]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("p2"), sym("slen")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("c"),
                                                            sym("i64"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lp"), sym("p2")]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("or"), vec![sym("=="), sym("c"), 9], vec![sym("=="), sym("c"), 32]],
                                                        vec![sym("break")]
                                                    ],
                                                    vec![sym("set!"), sym("p2"), vec![sym("+"), sym("p2"), 1]]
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
                                                            sym("if"),
                                                            vec![sym("!="), sym("is_man"), 0],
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
        ],
        vec![
            sym("routine"),
            "rt_cli_write_elf_hex",
            vec![vec![sym("path"), sym("val")], vec![sym("hex_str"), sym("val")]],
            sym("->"),
            None,
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("hex_str")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret")]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ho0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("hex_str")], 2]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ho0")], 8]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("slen"), 1], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("nbytes"), sym("i64"), vec![sym("shr"), sym("slen"), 1]],
                        vec![sym("raw"), sym("val"), vec![sym("call"), "rt_w1s_str_alloc_large", sym("nbytes")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("nbytes"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("hp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("hex_str")], 2], 16]]
                                ],
                                vec![
                                    sym("dp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("raw")], 2], 16]]
                                ],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nbytes")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("j"), sym("i64"), vec![sym("shl"), sym("i"), 1]],
                                        vec![
                                            sym("c0"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("hp"), sym("j")]]
                                        ],
                                        vec![
                                            sym("c1"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("hp"), vec![sym("+"), sym("j"), 1]]]
                                        ],
                                        vec![sym("l0"), sym("i64"), vec![sym("or"), sym("c0"), 32]],
                                        vec![sym("l1"), sym("i64"), vec![sym("or"), sym("c1"), 32]],
                                        vec![
                                            sym("h0"),
                                            sym("i64"),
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
                                            ]
                                        ],
                                        vec![
                                            sym("h1"),
                                            sym("i64"),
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
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<"), sym("h0"), 0], vec![sym("<"), sym("h1"), 0]],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("dp"),
                                        sym("i"),
                                        vec![sym("trunc"), sym("i8"), vec![sym("or"), vec![sym("shl"), sym("h0"), 4], sym("h1")]]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("_wr"),
                                sym("val"),
                                vec![
                                    sym("call"),
                                    "rt_b_bytes_write_file",
                                    sym("raw"),
                                    sym("path"),
                                    vec![sym("fix-word"), vec![sym("shl"), 493, 3]]
                                ]
                            ]
                        ],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_cli_emit_result",
            vec![
                vec![sym("res"), sym("val")],
                vec![sym("raw_flag"), sym("i64")],
                vec![sym("out_cstr"), sym("i64")],
                vec![sym("outelf_cstr"), sym("i64")],
                vec![sym("outelfhex_cstr"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![
                sym("if"),
                vec![sym("!="), sym("outelf_cstr"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("path"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("outelf_cstr")]],
                        vec![sym("tg"), sym("i64"), vec![sym("and"), vec![sym("val->i64"), sym("res")], 7]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tg"), 1],
                        vec![
                            sym("let"),
                            vec![vec![sym("_w"), sym("val"), vec![sym("call"), "rt_b_write_elf_raw", sym("path"), sym("res")]]],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tg"), 2],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("_w"),
                                        sym("val"),
                                        vec![
                                            sym("call"),
                                            "rt_b_bytes_write_file",
                                            sym("res"),
                                            sym("path"),
                                            vec![sym("fix-word"), vec![sym("shl"), 493, 3]]
                                        ]
                                    ]
                                ],
                                vec![sym("ret")]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret")]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("outelfhex_cstr"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("path"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("outelfhex_cstr")]]],
                    vec![sym("call-void"), "rt_cli_write_elf_hex", sym("path"), sym("res")],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("out_cstr"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("path"), sym("val"), vec![sym("call"), "rt_w1s_str_from_cstr", sym("out_cstr")]],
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
                        ],
                        vec![
                            sym("_w"),
                            sym("val"),
                            vec![
                                sym("call"),
                                "rt_b_bytes_write_file",
                                sym("s"),
                                sym("path"),
                                vec![sym("fix-word"), vec![sym("shl"), 420, 3]]
                            ]
                        ]
                    ],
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

/// Returns Wave 1 System streaming subprocess pipe builtins (proc-spawn/write/read-line/wait)
/// backed by a 64-slot generation-pinned process table and the shared dynamic line reader.
pub fn xa_air_rt_w1s_proc_routines() -> Val {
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
        ],
        vec![
            sym("routine"),
            "rt_b_proc_spawn",
            vec![vec![sym("argv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("argv")], 7], 1],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("av_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 2064]]],
                    vec![sym("cur"), sym("val"), sym("argv")],
                    vec![sym("argc"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("argc"), 256],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("elem"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
                        vec![
                            sym("storex"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("av_buf")],
                            sym("argc"),
                            8,
                            0,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("elem")], 2], 16]
                        ],
                        vec![sym("set!"), sym("argc"), vec![sym("+"), sym("argc"), 1]],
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
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], sym("argc"), 8, 0, 0],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("slot_idx"), sym("i64"), -1],
                        vec![sym("handle_i"), sym("i64"), 0],
                        vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_proc_tab"]]
                    ],
                    vec![sym("call-void"), "rt_w1s_proc_lock"],
                    vec![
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
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("slot_idx"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_full"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("gp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_proc_generation"]]],
                            vec![sym("gen"), sym("i64"), vec![sym("load"), sym("i64"), sym("gp"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("gen"), 281474976710655],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_full"]],
                                vec![sym("ret"), vec![None]]
                            ]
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
                    ],
                    vec![sym("call-void"), "rt_w1s_proc_unlock"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p_in"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("p_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("r1"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p_in"), 524288]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("r1"), 0],
                            vec![
                                sym("progn"),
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
                            sym("let"),
                            vec![vec![sym("r2"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p_out"), 524288]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("r2"), 0],
                                vec![
                                    sym("progn"),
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
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("in_rd"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 0]]
                                ],
                                vec![
                                    sym("in_wr"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 4]]
                                ],
                                vec![
                                    sym("out_rd"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_out")], 0]]
                                ],
                                vec![
                                    sym("out_wr"),
                                    sym("i64"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_out")], 4]]
                                ],
                                vec![sym("pid"), sym("i64"), vec![sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("pid"), 0],
                                vec![
                                    sym("progn"),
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
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("pid"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("cmd0"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0]
                                        ],
                                        vec![
                                            sym("envp"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                                        ],
                                        vec![sym("pbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]]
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
                                        sym("let"),
                                        vec![vec![sym("has_slash"), sym("i64"), 0], vec![sym("clen"), sym("i64"), 0]],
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
                                            sym("if"),
                                            vec![sym("!="), sym("has_slash"), 0],
                                            vec![sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("clen"), 0],
                                                vec![
                                                    sym("progn"),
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
                                vec![sym("store"), sym("i64"), sym("sp"), 8, sym("pid")],
                                vec![sym("store"), sym("i64"), sym("sp"), 16, sym("in_wr")],
                                vec![sym("store"), sym("i64"), sym("sp"), 24, sym("out_rd")],
                                vec![sym("store"), sym("i64"), sym("sp"), 0, sym("handle_i")]
                            ],
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("handle_i"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_proc_write",
            vec![vec![sym("h"), sym("val")], vec![sym("data"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]],
                    vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("data")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ]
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
                            sym("if"),
                            vec![sym("=="), sym("dw"), 7],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_lock"],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("old_fd"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 16]]],
                                    vec![sym("store"), sym("i64"), sym("sp"), 16, -1],
                                    vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("old_fd"), 0],
                                        vec![sym("sys-void"), sym("close"), sym("old_fd")]
                                    ],
                                    vec![sym("ret"), vec![sym("true")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 2],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("call-void"), "rt_w1s_proc_lock"],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 16]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                    vec![sym("call-void"), "rt_w1s_io_err"],
                                    vec![sym("ret"), vec![None]]
                                ]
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
                                    sym("let*"),
                                    vec![
                                        vec![sym("so"), sym("i64"), vec![sym("-"), sym("dw"), 2]],
                                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                                        vec![
                                            sym("rc"),
                                            sym("i64"),
                                            vec![sym("call"), "rt_w1s_write_all_chk", sym("dupfd"), vec![sym("+"), sym("so"), 16], sym("slen")]
                                        ]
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
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ]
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
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 24]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                    vec![sym("call-void"), "rt_w1s_io_err"],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("shr"), sym("fd"), 32], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_rl_toolarge"]],
                                    vec![sym("ret"), vec![None]]
                                ]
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
        ],
        vec![
            sym("routine"),
            "rt_b_proc_wait",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ]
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
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1s_proc_handle"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("pid"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 8]],
                                vec![sym("in_w"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 16]],
                                vec![sym("out_raw"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 24]],
                                vec![
                                    sym("out_r"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("<"), sym("out_raw"), 0], -1, vec![sym("and"), sym("out_raw"), 2147483647]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("sp"), 0, -1],
                            vec![sym("store"), sym("i64"), sym("sp"), 8, 0],
                            vec![sym("store"), sym("i64"), sym("sp"), 16, -1],
                            vec![sym("store"), sym("i64"), sym("sp"), 24, -1],
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("if"), vec![sym(">="), sym("in_w"), 0], vec![sym("sys-void"), sym("close"), sym("in_w")]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("out_r"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("dbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 2048]]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), 1, 1],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("read"), sym("out_r"), sym("dbuf"), 2048]]],
                                            vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                            vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("break")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("wst"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                    vec![sym("wrc"), sym("i64"), 0]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wst")], 0, 0],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), 1, 1],
                                    vec![sym("set!"), sym("wrc"), vec![sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0]],
                                    vec![sym("if"), vec![sym("!="), sym("wrc"), -4], vec![sym("break")]]
                                ],
                                vec![sym("if"), vec![sym(">="), sym("out_r"), 0], vec![sym("sys-void"), sym("close"), sym("out_r")]],
                                vec![sym("call-void"), "rt_w1s_proc_lock"],
                                vec![sym("store"), sym("i64"), sym("sp"), 0, 0],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("wrc"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("status"),
                                            sym("i64"),
                                            vec![
                                                sym("and"),
                                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("wst")], 0]],
                                                65535
                                            ]
                                        ],
                                        vec![sym("sig"), sym("i64"), vec![sym("and"), sym("status"), 127]],
                                        vec![
                                            sym("code"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("sig"), 0],
                                                vec![sym("and"), vec![sym("shr"), sym("status"), 8], 255],
                                                vec![sym("+"), 128, sym("sig")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("code"), 3]]]
                                ]
                            ]
                        ]
                    ]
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
        xa_air_rt_w1s_unix_routines(),
        xa_air_rt_w1s_proc_routines(),
        xa_air_rt_w1s_lisp_io_routines(),
        xa_air_rt_w1s_cli_routines()
    )
}

