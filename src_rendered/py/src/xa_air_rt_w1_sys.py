# [Alien pure view (python) | 11 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)

# Classifies an ASCII byte as S-expression whitespace (2), delimiter (1), or atom byte (0).
def xa_air_rt_w1s_delim_code(b):
    if (al_num_eq(b, 32) or al_num_eq(b, 9) or al_num_eq(b, 10) or al_num_eq(b, 13)):
        return 2
    elif (al_num_eq(b, 40) or
        al_num_eq(b, 41) or
        al_num_eq(b, 59) or
        al_num_eq(b, 34) or
        al_num_eq(b, 39) or
        al_num_eq(b, 44) or
        al_num_eq(b, 96)):
        return 1
    else:
        return 0

# Builds the 256-byte parse-lisp delimiter classification LUT (rt_d_w1s_pl_delim) from 255 down to 0.
def xa_air_rt_w1s_delim_bytes_rev(b, acc):
    if (b < 0):
        return acc
    else:
        return xa_air_rt_w1s_delim_bytes_rev((b - 1), cons(xa_air_rt_w1s_delim_code(b), acc))

# Public export returning Wave 1 System static (data ...) forms: reader delimiter table,
# parser/formatter keyword strings, and arena/apply/OS/exec error messages.
def xa_air_rt_w1s_data():
    return cons(
        [sym("data"), "rt_d_w1s_pl_delim", "raw", xa_air_rt_w1s_delim_bytes_rev(255, None)],
        [
            [sym("data"), "rt_d_w1s_arena_depth", "string", "with-arena nesting depth exceeded"],
            [sym("data"), "rt_d_w1s_ap_pre", "string", "Arity mismatch: apply of "],
            [
                sym("data"),
                "rt_d_w1s_ap_post",
                "string",
                " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n"
            ],
            [sym("data"), "rt_d_w1s_io", "string", "File I/O error\n"],
            [sym("data"), "rt_d_w1s_sb_mmap", "string", "mmap-file not allowed in sandbox"],
            [sym("data"), "rt_d_w1s_mmf_notreg", "string", "mmap-file: not a regular file\n"],
            [sym("data"), "rt_d_w1s_rf_toolarge", "string", "read-file: input exceeds 67108864-byte limit"],
            [sym("data"), "rt_d_w1s_sb_mem", "string", "Sandbox memory limit exceeded"],
            [sym("data"), "rt_d_w1s_sexec_pre", "string", "sys-exec: cannot execute '"],
            [sym("data"), "rt_d_w1s_pspawn_pre", "string", "proc-spawn: cannot execute '"],
            [sym("data"), "rt_d_w1s_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"],
            [sym("data"), "rt_d_w1s_proc_handle", "string", "proc: invalid or closed handle\n"],
            [sym("data"), "rt_d_w1s_proc_full", "string", "proc-spawn: process table full\n"],
            [
                sym("data"),
                "rt_d_w1s_sexec_post",
                "string",
                "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)"
            ],
            [sym("data"), "rt_d_w1s_sexec_post2", "string", "'"],
            [sym("data"), "rt_d_w1s_usrbin", "string", "/usr/bin/"],
            [sym("data"), "rt_d_w1s_bin", "string", "/bin/"],
            [sym("data"), "rt_d_w1s_usrlocbin", "string", "/usr/local/bin/"],
            [sym("data"), "rt_d_w1s_quote", "string", "quote"],
            [sym("data"), "rt_d_w1s_qq", "string", "quasiquote"],
            [sym("data"), "rt_d_w1s_unq", "string", "unquote"],
            [sym("data"), "rt_d_w1s_unqs", "string", "unquote-splicing"],
            [sym("data"), "rt_d_w1s_dot", "string", "."],
            [sym("data"), "rt_d_w1s_veclit", "string", "__xa_vec_lit"],
            [sym("data"), "rt_d_w1s_pl_ubar", "string", "Unterminated |symbol|"],
            [sym("data"), "rt_d_w1s_pl_ustr", "string", "Unterminated string literal"],
            [sym("data"), "rt_d_w1s_pl_unexp", "string", "Unexpected ')'"],
            [sym("data"), "rt_d_w1s_pl_dang", "string", "Dangling quote before ')'"],
            [sym("data"), "rt_d_w1s_pl_uncl", "string", "Unclosed '(' or '#(' or dangling quote"],
            [sym("data"), "rt_d_w1s_pl_vdot", "string", "Dotted pair syntax not allowed inside vector literal"],
            [sym("data"), "rt_d_w1s_cli_args", "string", "invalid --args: expected exactly one proper list"],
            [sym("data"), "rt_d_w1s_fp_sp8", "string", "        "],
            [sym("data"), "rt_d_w1s_fp_nl", "string", "\n"],
            [sym("data"), "rt_d_w1s_fp_nl2", "string", "\n\n"],
            [sym("data"), "rt_d_w1s_fp_defun_p", "string", "defun "],
            [sym("data"), "rt_d_w1s_fp_let_p", "string", "let ("],
            [sym("data"), "rt_d_w1s_fp_if_p", "string", "if "],
            [sym("data"), "rt_d_w1s_fp_while_p", "string", "while "],
            [sym("data"), "rt_d_w1s_fp_empty_p", "string", "()"],
            [sym("data"), "rt_d_w1s_defun_k", "string", "defun"],
            [sym("data"), "rt_d_w1s_let_k", "string", "let"],
            [sym("data"), "rt_d_w1s_if_k", "string", "if"],
            [sym("data"), "rt_d_w1s_list_k", "string", "list"],
            [sym("data"), "rt_d_w1s_catch_k", "string", "catch-return"],
            [sym("data"), "rt_d_w1s_while_k", "string", "while"],
            [sym("data"), "rt_d_w1s_progn_k", "string", "progn"],
            [sym("data"), "rt_d_w1s_and_k", "string", "and"],
            [sym("data"), "rt_d_w1s_or_k", "string", "or"],
            [sym("data"), "rt_d_w1s_turn_h1", "string", "===TURN "],
            [sym("data"), "rt_d_w1s_turn_h2", "string", "===\n"],
            [sym("data"), "rt_d_w1s_turn_e1", "string", "\n===END_TURN "],
            [sym("data"), "rt_d_w1s_ok_pfx", "string", "OK "],
            [sym("data"), "rt_d_w1s_bad_call", "string", "Unknown exported function"],
            [sym("data"), "rt_d_w1s_dmn_pfx", "string", "xa-daemon-prefix"],
            [sym("data"), "rt_d_w1s_dmn_comp", "string", "xa-daemon-compile"],
            [sym("data"), "rt_d_w1s_pfx_build", "string", "xa-rt-stream-prefix"],
            [sym("data"), "rt_d_w1s_comp_pfx", "string", "xa-stream-compile-pfx"],
            [sym("data"), "rt_d_w1s_vcf_err", "string", "error: "],
            [sym("data"), "rt_d_w1s_vcf_unk", "string", "unknown option '"],
            [
                sym("data"),
                "rt_d_w1s_vcf_unk2",
                "string",
                "'\nusage: <program> [--call <fn>] [--args '(<arg> ...)'] [--gc-size <bytes>] [--bench <n>] [--gc-stats] [--profile] [-- <user args>]\n"
            ],
            [sym("data"), "rt_d_w1s_vcf_miss", "string", "missing value for '"],
            [sym("data"), "rt_d_w1s_vcf_miss2", "string", "'\n"],
            [sym("data"), "rt_d_w1s_vcf_inv", "string", "invalid value '"],
            [sym("data"), "rt_d_w1s_vcf_inv2", "string", "' for '"],
            [
                sym("data"),
                "rt_d_w1s_vcf_invgc",
                "string",
                "': expected a decimal integer from 0 to 4294967296 (sizes below 65536 use the 65536-byte minimum)\n"
            ],
            [sym("data"), "rt_d_w1s_vcf_invb", "string", "': expected a decimal integer from 0 to 4294967295\n"],
            [
                sym("data"),
                "rt_d_w1s_vcf_invs",
                "string",
                "': expected a decimal integer from 0 to 1099511627776 (sizes below 65536 use the 65536-byte minimum)\n"
            ],
            [
                sym("data"),
                "rt_d_w1s_vcf_invint",
                "string",
                "': expected an optional sign followed by decimal digits (e.g. -42)\n"
            ],
            [sym("data"), "rt_d_w1s_fl_dd", "string", "--"],
            [sym("data"), "rt_d_w1s_fl_gcsz", "string", "--gc-size"],
            [sym("data"), "rt_d_w1s_fl_gcth", "string", "--gc-thresh"],
            [sym("data"), "rt_d_w1s_fl_s", "string", "-s"],
            [sym("data"), "rt_d_w1s_fl_bench", "string", "--bench"],
            [sym("data"), "rt_d_w1s_fl_intarg", "string", "--int-arg"],
            [sym("data"), "rt_d_w1s_fl_call", "string", "--call"],
            [sym("data"), "rt_d_w1s_fl_arg", "string", "--arg"],
            [sym("data"), "rt_d_w1s_fl_args", "string", "--args"],
            [sym("data"), "rt_d_w1s_fl_filearg", "string", "--file-arg"],
            [sym("data"), "rt_d_w1s_fl_filearg2", "string", "--file-arg2"],
            [sym("data"), "rt_d_w1s_fl_alnfile", "string", "--aln-file-arg"],
            [sym("data"), "rt_d_w1s_fl_alnman", "string", "--aln-manifest"],
            [sym("data"), "rt_d_w1s_fl_out", "string", "--out"],
            [sym("data"), "rt_d_w1s_fl_outelf", "string", "--out-elf"],
            [sym("data"), "rt_d_w1s_fl_outhex", "string", "--out-elf-hex"],
            [sym("data"), "rt_d_w1s_fl_jitaln", "string", "--jit-aln"],
            [sym("data"), "rt_d_w1s_fl_rinit", "string", "--repl-init"],
            [sym("data"), "rt_d_w1s_fl_rstep", "string", "--repl-step"],
            [sym("data"), "rt_d_w1s_fl_rreply", "string", "--repl-reply"],
            [sym("data"), "rt_d_w1s_fl_tsep", "string", "--turn-sep"],
            [sym("data"), "rt_d_w1s_fl_sfile", "string", "--script-file"],
            [sym("data"), "rt_d_w1s_fl_raw", "string", "--raw"],
            [sym("data"), "rt_d_w1s_fl_fmtp", "string", "--format-program"],
            [sym("data"), "rt_d_w1s_fl_gcst", "string", "--gc-stats"],
            [sym("data"), "rt_d_w1s_fl_prof", "string", "--profile"],
            [sym("data"), "rt_d_w1s_fl_profj", "string", "--profile-json"],
            [sym("data"), "rt_d_w1s_fl_sbw", "string", "--sandbox-worker"],
            [sym("data"), "rt_d_w1s_fl_compd", "string", "--compile-daemon"],
            [sym("data"), "rt_d_w1s_fl_notc", "string", "--no-typecheck"]
        ]
    )

# Returns Wave 1 System closure allocation, funcall/apply (with >1030-arg streaming fast paths),
# list helpers (c*r, member, assoc), and FBIP in-place reverse/vec-set routines.
def xa_air_rt_w1s_hof_routines():
    return [
        [
            sym("routine"),
            "rt_alloc_clo",
            [
                [sym("fn_ptr"), sym("i64")],
                [sym("arity"), sym("i64")],
                [sym("nenv"), sym("i64")],
                [sym("self_val"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("nenv"), 0], [sym(">"), sym("nenv"), 67108864]],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("totb"), sym("i64"), [sym("+"), 40, [sym("*"), sym("nenv"), 8]]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 32]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("fn_ptr")],
                [sym("store"), sym("i64"), sym("pp"), 16, sym("arity")],
                [sym("store"), sym("i64"), sym("pp"), 24, sym("nenv")],
                [sym("store"), sym("val"), sym("pp"), 32, sym("self_val")],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nenv")],
                        [sym("storex"), sym("val"), sym("pp"), sym("i"), 8, 40, [None]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 4]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_funcall",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("<"), sym("argc"), 1],
                [sym("progn"), [sym("call-void"), "rt_err_arity"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("clo"), sym("val"), [sym("loadx"), sym("val"), sym("argv"), 0, 8, 0]]],
                [
                    sym("tailcall"),
                    "rt_call_clo",
                    sym("clo"),
                    [sym("-"), sym("argc"), 1],
                    [sym("+"), [sym("ptr->i64"), sym("argv")], 8]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_apply",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("<"), sym("argc"), 2],
                [sym("progn"), [sym("call-void"), "rt_err_arity"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                    [sym("clo"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]],
                    [
                        sym("tail"),
                        sym("val"),
                        [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], [sym("-"), sym("argc"), 1], 8, 0]
                    ]
                ],
                [
                    sym("tailcall"),
                    "rt_w1s_apply",
                    sym("clo"),
                    sym("tail"),
                    [sym("-"), sym("argc"), 2],
                    [sym("+"), sym("av"), 8],
                    1
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_large_apply_kind",
            [[sym("clo"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cw"), sym("i64"), [sym("val->i64"), sym("clo")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("cw"), 7], 4],
                    [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("entry"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cw"), 4]], 8]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_add"]], [sym("ret"), 1]],
                    [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_mul"]], [sym("ret"), 2]],
                    [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_list"]], [sym("ret"), 3]],
                    [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_vec"]], [sym("ret"), 4]],
                    [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_append"]], [sym("ret"), 5]],
                    [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_string_append"]], [sym("ret"), 6]],
                    [
                        sym("let*"),
                        [
                            [sym("nm"), sym("val"), [sym("call"), "rt_clo_name", sym("clo")]],
                            [
                                sym("m1"),
                                sym("val"),
                                [sym("call"), "rt_str_append2", [sym("data"), "rt_d_w1s_ap_pre"], sym("nm")]
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_fatal_str",
                            [sym("call"), "rt_str_append2", sym("m1"), [sym("data"), "rt_d_w1s_ap_post"]]
                        ]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_apply",
            [
                [sym("clo"), sym("val")],
                [sym("tail"), sym("val")],
                [sym("npfx"), sym("i64")],
                [sym("prefix"), sym("i64")],
                [sym("tick_p"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("cnt"), sym("i64"), sym("npfx")],
                    [sym("cur"), sym("val"), sym("tail")],
                    [sym("kind"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("cnt"), 1030],
                    [sym("set!"), sym("kind"), [sym("call"), "rt_w1s_large_apply_kind", sym("clo")]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [sym("if"), [sym("!="), sym("tick_p"), 0], [sym("call-void"), "rt_w1s_sb_tick"]],
                    [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                    [
                        sym("if"),
                        [sym("=="), sym("cnt"), 1031],
                        [sym("set!"), sym("kind"), [sym("call"), "rt_w1s_large_apply_kind", sym("clo")]]
                    ],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("val->i64"), sym("cur")], 7],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_aplist"], [sym("val->i64"), sym("cur")]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("cnt"), 33554432],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("cw"), sym("i64"), [sym("val->i64"), sym("clo")]]],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), [sym("and"), sym("cw"), 7], 4], [sym("<="), sym("cnt"), 16]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("arity"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cw"), 4]], 16]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("arity"), 0], [sym("=="), sym("arity"), sym("cnt")]],
                                [
                                    sym("let*"),
                                    [
                                        [sym("buf_i"), sym("i64"), [sym("+"), [sym("tc-load"), sym("base")], 69800]],
                                        [sym("buf"), sym("ptr"), [sym("i64->ptr"), sym("buf_i")]],
                                        [sym("i"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("npfx")],
                                        [
                                            sym("storex"),
                                            sym("val"),
                                            sym("buf"),
                                            sym("i"),
                                            8,
                                            0,
                                            [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("prefix")], sym("i"), 8, 0]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ],
                                    [sym("set!"), sym("cur"), sym("tail")],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("cnt")],
                                        [
                                            sym("storex"),
                                            sym("val"),
                                            sym("buf"),
                                            sym("i"),
                                            8,
                                            0,
                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                        ],
                                        [
                                            sym("set!"),
                                            sym("cur"),
                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ],
                                    [sym("tailcall"), "rt_call_clo", sym("clo"), sym("cnt"), sym("buf_i")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("+"), 16, [sym("*"), sym("cnt"), 8]]],
                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                        [sym("vec"), sym("val"), [sym("i64->val"), [sym("or"), sym("p"), 5]]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("cnt")],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("npfx")],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), [sym("+"), sym("p"), 16], [sym("*"), sym("i"), 8]],
                            [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("prefix")], sym("i"), 8, 0]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("set!"), sym("cur"), sym("tail")],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("cnt")],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), [sym("+"), sym("p"), 16], [sym("*"), sym("i"), 8]],
                            [
                                sym("val->i64"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 1],
                        [sym("tailcall"), "rt_variadic_add", sym("vec"), sym("cnt"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 2],
                        [sym("tailcall"), "rt_variadic_mul", sym("vec"), sym("cnt"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 3],
                        [sym("tailcall"), "rt_variadic_list", sym("vec"), sym("cnt"), 0]
                    ],
                    [sym("if"), [sym("=="), sym("kind"), 4], [sym("ret"), sym("vec")]],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 5],
                        [sym("tailcall"), "rt_variadic_append", sym("vec"), sym("cnt"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 6],
                        [sym("tailcall"), "rt_variadic_string_append", sym("vec"), sym("cnt"), 0]
                    ],
                    [sym("tailcall"), "rt_call_clo_vec", sym("clo"), sym("vec")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_apply_tp",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_b_apply", sym("argc"), sym("argv")]
        ],
        [
            sym("routine"),
            "rt_b_caar",
            [[sym("p"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [None]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 1], [sym("tailcall"), "rt_b_car", sym("p")]],
                [
                    sym("let*"),
                    [
                        [sym("inner"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 8]],
                        [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
                    ],
                    [sym("if"), [sym("=="), sym("w2"), 7], [sym("ret"), [None]]],
                    [sym("if"), [sym("!="), [sym("and"), sym("w2"), 7], 1], [sym("tailcall"), "rt_b_car", sym("inner")]],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1]], 8]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_cadr",
            [[sym("p"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [None]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 1], [sym("tailcall"), "rt_b_cdr", sym("p")]],
                [
                    sym("let*"),
                    [
                        [
                            sym("inner"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 16]
                        ],
                        [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
                    ],
                    [sym("if"), [sym("=="), sym("w2"), 7], [sym("ret"), [None]]],
                    [sym("if"), [sym("!="), [sym("and"), sym("w2"), 7], 1], [sym("tailcall"), "rt_b_car", sym("inner")]],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1]], 8]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_cdar",
            [[sym("p"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [None]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 1], [sym("tailcall"), "rt_b_car", sym("p")]],
                [
                    sym("let*"),
                    [
                        [sym("inner"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 8]],
                        [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
                    ],
                    [sym("if"), [sym("=="), sym("w2"), 7], [sym("ret"), [None]]],
                    [sym("if"), [sym("!="), [sym("and"), sym("w2"), 7], 1], [sym("tailcall"), "rt_b_cdr", sym("inner")]],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1]], 16]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_cddr",
            [[sym("p"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("p")]]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [None]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 1], [sym("tailcall"), "rt_b_cdr", sym("p")]],
                [
                    sym("let*"),
                    [
                        [
                            sym("inner"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 16]
                        ],
                        [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
                    ],
                    [sym("if"), [sym("=="), sym("w2"), 7], [sym("ret"), [None]]],
                    [sym("if"), [sym("!="), [sym("and"), sym("w2"), 7], 1], [sym("tailcall"), "rt_b_cdr", sym("inner")]],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1]], 16]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_member",
            [[sym("x"), sym("val")], [sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("cur"), sym("val"), sym("lst")]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [sym("call-void"), "rt_w1s_sb_tick"],
                    [
                        sym("let"),
                        [
                            [
                                sym("hd"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("x"), sym("hd")], 0],
                            [sym("ret"), sym("cur")]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                    ]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_assoc",
            [[sym("key"), sym("val")], [sym("alist"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("cur"), sym("val"), sym("alist")]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [sym("call-void"), "rt_w1s_sb_tick"],
                    [
                        sym("let"),
                        [
                            [
                                sym("entry"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("entry")], 7], 1],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ek"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("entry")], 1]], 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("key"), sym("ek")], 0],
                                    [sym("ret"), sym("entry")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                    ]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_rev_copy",
            [[sym("lst"), sym("val")], [sym("acc_in"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("cur"), sym("val"), sym("lst")], [sym("acc"), sym("val"), sym("acc_in")]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("hd"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ],
                            [
                                sym("tl"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                            ]
                        ],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("hd"), sym("acc")]],
                        [sym("set!"), sym("cur"), sym("tl")]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_reverse",
            [[sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_b_reverse", sym("lst")]
            ],
            [
                sym("let*"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
                    [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                    [
                        sym("lo"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("ad"), 0], [sym("u>"), sym("ab"), sym("ns")]],
                            sym("ab"),
                            sym("ns")
                        ]
                    ],
                    [sym("cur"), sym("val"), sym("lst")],
                    [sym("acc"), sym("val"), [None]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("let*"),
                        [
                            [sym("cw"), sym("i64"), [sym("val->i64"), sym("cur")]],
                            [sym("obj"), sym("i64"), [sym("-"), sym("cw"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u<"), sym("obj"), sym("lo")], [sym("u>="), sym("obj"), sym("ne")]],
                            [sym("tailcall"), "rt_w1s_rev_copy", sym("cur"), sym("acc")]
                        ],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16]]],
                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("obj")], 16, sym("acc")],
                            [sym("set!"), sym("acc"), sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_vec_set",
            [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
            ],
            [
                sym("let"),
                [
                    [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wv"), 7], 5],
                    [sym("progn"), [sym("call-void"), "rt_err_not_vec"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 0], 248],
                        104
                    ],
                    [sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("wv"), 5]],
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                        [sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
                        [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                        [
                            sym("lo"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("and"), [sym(">"), sym("ad"), 0], [sym("u>"), sym("ab"), sym("ns")]],
                                sym("ab"),
                                sym("ns")
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("obj"), sym("lo")], [sym("u>="), sym("obj"), sym("ne")]],
                        [sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("wi"), 7], 0],
                        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]]
                        ],
                        [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("i"), 0], [sym(">="), sym("i"), sym("n")]],
                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), sym("obj"), [sym("+"), 16, [sym("*"), sym("i"), 8]]],
                            [sym("val->i64"), sym("val_v")]
                        ],
                        [sym("ret"), sym("v")]
                    ]
                ]
            ]
        ]
    ]

# Returns Wave 1 System 2-generation copying GC, remembered-set write barrier, scoped arena
# enter/evacuate/exit, weak-future/shared-bin sweeping, const freezing, and startup/CLI routines.
def xa_air_rt_w1s_gc_arena_routines():
    return [
        [
            sym("routine"),
            "rt_err_arena_depth",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_arena_depth"]]
        ],
        [
            sym("routine"),
            "rt_w1s_fatal_sb_mem",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 424]], 0, 1],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_sb_mem"]]
        ],
        [
            sym("routine"),
            "rt_rem_slot",
            [[sym("slot_addr"), sym("i64")], [sym("vw"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0, sym("vw")],
            [
                sym("if"),
                [sym("or"), [sym("=="), [sym("and"), sym("vw"), 7], 0], [sym("=="), sym("vw"), 7]],
                [sym("ret")]
            ],
            [
                sym("let*"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("nsz"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]],
                    [sym("obj"), sym("i64"), [sym("and"), sym("vw"), -8]]
                ],
                [sym("if"), [sym("u>="), [sym("-"), sym("obj"), sym("ns")], sym("nsz")], [sym("ret")]],
                [
                    sym("let"),
                    [[sym("adepth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                    [
                        sym("if"),
                        [sym(">"), sym("adepth"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [sym("a0_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 63424]],
                                [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("u>="), sym("obj"), sym("a0_hp")], [sym("u<"), sym("obj"), sym("cur_hp")]],
                                [
                                    sym("let"),
                                    [[sym("abase"), sym("i64"), [sym("tc-load"), sym("arena-base")]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("u<"), sym("slot_addr"), sym("abase")],
                                            [sym("u>="), sym("slot_addr"), sym("cur_hp")]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("top_ent"),
                                                    sym("i64"),
                                                    [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), [sym("-"), sym("adepth"), 1], 5]]
                                                ],
                                                [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("top_ent")], 16]]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("top_ent")], 16, [sym("or"), sym("fl"), 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("if"), [sym("u<"), [sym("-"), sym("slot_addr"), sym("ns")], sym("nsz")], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("cnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                        [sym("cap"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
                        [sym("buf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("buf"), 0], [sym(">="), sym("cnt"), sym("cap")]],
                        [
                            sym("let*"),
                            [
                                [sym("ncap"), sym("i64"), [sym("if"), [sym("<="), sym("cap"), 0], 512, [sym("shl"), sym("cap"), 1]]],
                                [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3]],
                                [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("buf"), 0], [sym(">"), sym("cnt"), 0]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("m")],
                                    [sym("i64->ptr"), sym("buf")],
                                    [sym("shl"), sym("cnt"), 3]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("buf"), 0], [sym(">"), sym("cap"), 0]],
                                [sym("sys-void"), sym("munmap"), sym("buf"), [sym("shl"), sym("cap"), 3]]
                            ],
                            [sym("set!"), sym("buf"), sym("m")],
                            [sym("tc-store"), sym("remset-buf"), sym("m")],
                            [sym("tc-store"), sym("remset-cap"), sym("ncap")]
                        ]
                    ],
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("buf")], sym("cnt"), 8, 0, sym("slot_addr")],
                    [sym("tc-store"), sym("remset-count"), [sym("+"), sym("cnt"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_arena_enter",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [
                    sym("if"),
                    [sym("u>="), sym("depth"), 64],
                    [sym("progn"), [sym("call-void"), "rt_err_arena_depth"], [sym("ret")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [
                            sym("ent"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), sym("depth"), 5]]]
                        ],
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                        [sym("caller_fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("fp-get")]], 0]]
                    ],
                    [sym("store"), sym("i64"), sym("ent"), 0, sym("cur_hp")],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("ent"),
                        8,
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                4294967295
                            ],
                            [sym("shl"), [sym("tc-load"), sym("remset-count")], 32]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("ent"), 16, [sym("shl"), [sym("tc-load"), sym("catch-top")], 1]],
                    [sym("store"), sym("i64"), sym("ent"), 24, sym("caller_fp")],
                    [sym("tc-store"), sym("arena-base"), sym("cur_hp")],
                    [sym("tc-store"), sym("arena-depth"), [sym("+"), sym("depth"), 1]],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_arena_unwind_to",
            [[sym("fp"), sym("i64")], [sym("cb"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
                    [sym("arr"), sym("i64"), [sym("+"), [sym("tc-load"), sym("base")], 63424]],
                    [sym("new_abase"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("depth"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("ent"), sym("i64"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("depth"), 1], 5]]],
                            [sym("efp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 24]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("efp"), sym("fp")],
                            [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("efp"), sym("fp")],
                                    [sym("!="), sym("cb"), 0],
                                    [
                                        sym("u>="),
                                        [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16], 1],
                                        sym("cb")
                                    ]
                                ],
                                [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1]],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("ent")],
                                        16,
                                        [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16], 1]
                                    ],
                                    [sym("set!"), sym("new_abase"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0]],
                                    [sym("break")]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("tc-store"), sym("arena-depth"), sym("depth")],
                [sym("tc-store"), sym("arena-base"), sym("new_abase")]
            ]
        ],
        [
            sym("routine"),
            "rt_arena_unwind_to_depth",
            [[sym("target_depth"), sym("i64")], [sym("mark_dirty"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [sym("if"), [sym("u<="), sym("depth"), sym("target_depth")], [sym("ret")]],
                [sym("tc-store"), sym("arena-depth"), sym("target_depth")],
                [
                    sym("if"),
                    [sym("=="), sym("target_depth"), 0],
                    [sym("progn"), [sym("tc-store"), sym("arena-base"), 0], [sym("ret")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [
                            sym("ent"),
                            sym("i64"),
                            [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), [sym("-"), sym("target_depth"), 1], 5]]
                        ]
                    ],
                    [sym("tc-store"), sym("arena-base"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0]],
                    [
                        sym("if"),
                        [sym("!="), sym("mark_dirty"), 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("ent")],
                            16,
                            [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16], 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_sync_arenas",
            [[sym("tc"), sym("i64")], [sym("base_hp"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [sym("if"), [sym("=="), sym("depth"), 0], [sym("ret")]],
                [sym("tc-store"), sym("arena-base"), sym("base_hp")],
                [
                    sym("let"),
                    [[sym("ent"), sym("i64"), [sym("+"), sym("tc"), 63424]], [sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("depth")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0, sym("base_hp")],
                        [sym("set!"), sym("ent"), [sym("+"), sym("ent"), 32]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_rlim_inf",
            [[sym("res"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rl"), sym("ptr"), [sym("alloca"), 16]]],
                [
                    sym("if"),
                    [sym("!="), [sym("sys"), sym("prlimit64"), 0, sym("res"), 0, [sym("ptr->i64"), sym("rl")]], 0],
                    [sym("ret"), 0]
                ],
                [sym("ret"), [sym("if"), [sym("=="), [sym("load"), sym("i64"), sym("rl"), 0], -1], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_map_nursery",
            [[sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym(">"), sym("sz"), 0],
                    [sym("u<="), sym("sz"), 1073741824],
                    [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                        0
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), [sym("call"), "rt_w1s_rlim_inf", 9], 0],
                        [sym("!="), [sym("call"), "rt_w1s_rlim_inf", 2], 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("rsz"), sym("i64"), [sym("shl"), sym("sz"), 2]],
                            [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("rsz"), 3, 16418, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("m"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0, sym("m")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]],
                                    0,
                                    [sym("+"), sym("m"), sym("rsz")]
                                ],
                                [sym("ret"), sym("m")]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("ret"), [sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]
        ],
        [
            sym("routine"),
            "rt_w1s_init_heap",
            [[sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sbuf"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("store"), sym("i64"), sym("sbuf"), 0, -7046029254386353131],
                [
                    sym("let"),
                    [[sym("got"), sym("i64"), [sym("sys"), sym("getrandom"), [sym("ptr->i64"), sym("sbuf")], 8, 0]]],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
                        0,
                        [
                            sym("if"),
                            [sym("=="), sym("got"), 8],
                            [sym("load"), sym("i64"), sym("sbuf"), 0],
                            -7046029254386353131
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("tab"), sym("i64"), [sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                [sym("if"), [sym("<="), sym("tab"), 0], [sym("ret"), sym("tab")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")],
                [sym("ret"), [sym("call"), "rt_w1s_map_nursery", sym("sz")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_grow",
            [[sym("need"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [sym("ret"), 0]
            ],
            [
                sym("let*"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("step"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                    [
                        sym("rb"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
                    ],
                    [
                        sym("re"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("rb"), 0],
                        [sym("!="), sym("ns"), sym("rb")],
                        [sym("!="), [sym("hl-get")], sym("ne")],
                        [sym("<="), sym("step"), 0],
                        [sym("u<="), sym("need"), sym("ne")],
                        [sym("u>"), sym("need"), sym("re")]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("let"),
                    [[sym("nne"), sym("i64"), [sym("+"), sym("ne"), sym("step")]]],
                    [
                        sym("while"),
                        [sym("u<"), sym("nne"), sym("need")],
                        [sym("set!"), sym("nne"), [sym("+"), sym("nne"), sym("step")]]
                    ],
                    [sym("if"), [sym("u>"), sym("nne"), sym("re")], [sym("set!"), sym("nne"), sym("re")]],
                    [sym("tc-store"), sym("nursery-end"), sym("nne")],
                    [sym("hl-set"), sym("nne")],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_nursery_soft_end",
            [[sym("ns"), sym("i64")], [sym("ne"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [[sym("se"), sym("i64"), [sym("+"), sym("ns"), [sym("tc-load"), sym("nursery-size")]]]],
                [sym("if"), [sym("u>="), sym("se"), sym("ne")], [sym("ret"), sym("ne")]],
                [
                    sym("let"),
                    [
                        [
                            sym("rb"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("rb"), 0],
                            [sym("!="), sym("ns"), sym("rb")],
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        [sym("ret"), sym("ne")]
                    ],
                    [sym("ret"), sym("se")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_nursery_shrink",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0], [sym("ret")]],
            [
                sym("let*"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("se"), sym("i64"), [sym("+"), sym("ns"), [sym("tc-load"), sym("nursery-size")]]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>="), sym("se"), sym("ne")],
                        [sym("u>"), [sym("hp-get")], sym("se")],
                        [sym("!="), [sym("hl-get")], sym("ne")]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")], sym("ne")],
                    [sym("progn"), [sym("tc-store"), sym("nursery-end"), sym("se")], [sym("hl-set"), sym("se")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_nursery_unmap",
            [[sym("ns"), sym("i64")], [sym("ne"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("rbp_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]]],
                    [sym("rep_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]]],
                    [sym("rb"), sym("i64"), [sym("load-acq"), sym("i64"), sym("rbp_a"), 0]],
                    [sym("re"), sym("i64"), [sym("load-acq"), sym("i64"), sym("rep_a"), 0]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("rb"), 0],
                        [sym("=="), sym("ns"), sym("rb")],
                        [sym("u>"), sym("re"), sym("rb")]
                    ],
                    [
                        sym("progn"),
                        [sym("store-rel"), sym("i64"), sym("rbp_a"), 0, 0],
                        [sym("store-rel"), sym("i64"), sym("rep_a"), 0, 0],
                        [sym("sys-void"), sym("munmap"), sym("rb"), [sym("-"), sym("re"), sym("rb")]]
                    ],
                    [sym("sys-void"), sym("munmap"), sym("ns"), [sym("-"), sym("ne"), sym("ns")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_do_reset",
            [[sym("tc"), sym("i64")], [sym("saved_hp"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
                [sym("call-void"), "rt_w1s_fut_weak_sweep", sym("tc"), sym("saved_hp"), [sym("hp-get")], 0, 0, 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("mode"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("mode"), 2],
                    [
                        sym("progn"),
                        [sym("hp-set"), sym("saved_hp")],
                        [sym("call-void"), "rt_w1s_nursery_shrink"],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                        [
                            sym("sbhp"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("cur_hp"), sym("sbhp")],
                        [
                            sym("let"),
                            [
                                [sym("recl"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                                [
                                    sym("mlft"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), sym("recl"), sym("mlft")],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                                    [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                                0,
                                [sym("-"), sym("mlft"), sym("recl")]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("saved_hp")],
                    [sym("hp-set"), sym("saved_hp")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("sb_hl"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                            ],
                            [
                                sym("mlft2"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                            ],
                            [
                                sym("avail"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("u>="), sym("sb_hl"), sym("saved_hp")],
                                    [sym("-"), sym("sb_hl"), sym("saved_hp")],
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("mlft2"), sym("avail")],
                            [sym("hl-set"), [sym("+"), sym("saved_hp"), sym("mlft2")]],
                            [sym("hl-set"), sym("sb_hl")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_old_alloc",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("nbytes"), 536870912],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("sz"),
                        sym("i64"),
                        [sym("if"), [sym("<="), sym("nbytes"), 0], 8, [sym("and"), [sym("+"), sym("nbytes"), 7], -8]]
                    ],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("os"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                            [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("alt_s"), 0], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                                [sym("tc-store"), sym("old-alt-start"), 0],
                                [sym("tc-store"), sym("old-alt-end"), 0]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                                [sym("base_sz"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 1048576], sym("nsz"), 1048576]],
                                [sym("need_sz"), sym("i64"), [sym("and"), [sym("+"), sym("sz"), 4095], -4096]],
                                [
                                    sym("isz"),
                                    sym("i64"),
                                    [sym("if"), [sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                                ],
                                [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("isz"), 3, 34, -1, 0]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                            ],
                            [sym("tc-store"), sym("old-start"), sym("m")],
                            [sym("tc-store"), sym("old-bump"), sym("m")],
                            [sym("tc-store"), sym("old-end"), [sym("+"), sym("m"), sym("isz")]],
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("semi-size")], 0],
                                [sym("tc-store"), sym("semi-size"), sym("isz")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("oe")],
                        [
                            sym("let"),
                            [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                                [
                                    sym("let"),
                                    [
                                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                                        [
                                            sym("sbhp"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u>"), sym("cur_hp"), sym("sbhp")],
                                        [
                                            sym("let"),
                                            [
                                                [sym("used"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                                                [
                                                    sym("mlft"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("u>"), sym("used"), sym("mlft")],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                                                    [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                    [sym("ret"), 0]
                                                ]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                                                0,
                                                [sym("-"), sym("mlft"), sym("used")]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("orig_hl"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                                            ]
                                        ],
                                        [sym("if"), [sym("!="), sym("orig_hl"), 0], [sym("hl-set"), sym("orig_hl")]]
                                    ]
                                ]
                            ],
                            [sym("tc-store"), sym("is-major"), sym("sz")],
                            [sym("call-void"), "rt_gc_entry"],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                                [
                                    sym("let*"),
                                    [
                                        [sym("nhp"), sym("i64"), [sym("hp-get")]],
                                        [sym("nhl"), sym("i64"), [sym("hl-get")]],
                                        [
                                            sym("mlft2"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                        ],
                                        [
                                            sym("avail2"),
                                            sym("i64"),
                                            [sym("if"), [sym("u>="), sym("nhl"), sym("nhp")], [sym("-"), sym("nhl"), sym("nhp")], 0]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("nhl")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("nhp")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("nhp")],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("mlft2"), sym("avail2")],
                                        [sym("hl-set"), [sym("+"), sym("nhp"), sym("mlft2")]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("ob"), [sym("tc-load"), sym("old-bump")]],
                            [sym("set!"), sym("oe"), [sym("tc-load"), sym("old-end")]],
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("oe")],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                            ]
                        ]
                    ],
                    [sym("tc-store"), sym("old-bump"), [sym("+"), sym("ob"), sym("sz")]],
                    [
                        sym("tc-store"),
                        sym("gc-bytes-alloc"),
                        [sym("+"), [sym("tc-load"), sym("gc-bytes-alloc")], sym("sz")]
                    ],
                    [sym("ret"), sym("ob")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_evac_copy",
            [[sym("v"), sym("i64")], [sym("a_s"), sym("i64")], [sym("a_e"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("v"), 7]],
                    [sym("ret"), sym("v")]
                ],
                [
                    sym("let"),
                    [[sym("obj"), sym("i64"), [sym("and"), sym("v"), -8]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("obj"), sym("a_s")], [sym("u>="), sym("obj"), sym("a_e")]],
                        [sym("ret"), sym("v")]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1s_gc_copy_nursery",
                        sym("obj"),
                        sym("tg"),
                        [sym("+"), [sym("tc-load"), sym("base")], 56]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_scan_range",
            [
                [sym("start_i"), sym("i64")],
                [sym("end_i"), sym("i64")],
                [sym("a_s"), sym("i64")],
                [sym("a_e"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("start_i")]],
                [
                    sym("while"),
                    [sym("u<"), sym("cur"), sym("end_i")],
                    [
                        sym("let*"),
                        [
                            [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("nv"), sym("i64"), [sym("call"), "rt_w1s_arena_evac_copy", sym("ov"), sym("a_s"), sym("a_e")]]
                        ],
                        [sym("call-void"), "rt_rem_slot", sym("cur"), sym("nv")],
                        [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_evac_val",
            [[sym("v_i"), sym("i64")], [sym("a_s"), sym("i64")], [sym("a_e"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("ob0"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                    [
                        sym("root_i"),
                        sym("i64"),
                        [sym("call"), "rt_w1s_arena_evac_copy", sym("v_i"), sym("a_s"), sym("a_e")]
                    ],
                    [sym("scan"), sym("i64"), sym("ob0")]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("scan"), [sym("tc-load"), sym("old-bump")]],
                    [
                        sym("let*"),
                        [
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0]],
                            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                            [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 8],
                            [
                                sym("call-void"),
                                "rt_w1s_arena_scan_range",
                                [sym("+"), sym("scan"), 8],
                                [sym("+"), sym("scan"), 24],
                                sym("a_s"),
                                sym("a_e")
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("sub"), 24],
                                    [sym("=="), sym("sub"), 40],
                                    [sym("=="), sym("sub"), 120],
                                    [sym("=="), sym("sub"), 152],
                                    [sym("=="), sym("sub"), 176],
                                    [sym("=="), sym("sub"), 200]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_w1s_arena_scan_range",
                                    [sym("+"), sym("scan"), 8],
                                    [sym("+"), sym("scan"), 16],
                                    sym("a_s"),
                                    sym("a_e")
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 32],
                                    [
                                        sym("call-void"),
                                        "rt_w1s_arena_scan_range",
                                        [sym("+"), sym("scan"), 32],
                                        [sym("+"), sym("scan"), sym("totb")],
                                        sym("a_s"),
                                        sym("a_e")
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sub"), 104],
                                        [
                                            sym("let"),
                                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("scan"), 8]], 0]]],
                                            [
                                                sym("call-void"),
                                                "rt_w1s_arena_scan_range",
                                                [sym("+"), sym("scan"), 16],
                                                [sym("+"), sym("scan"), [sym("+"), 16, [sym("*"), sym("n"), 8]]],
                                                sym("a_s"),
                                                sym("a_e")
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sub"), 168],
                                            [
                                                sym("call-void"),
                                                "rt_w1s_arena_scan_range",
                                                [sym("+"), sym("scan"), 16],
                                                [sym("+"), sym("scan"), 24],
                                                sym("a_s"),
                                                sym("a_e")
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("sub"), 232],
                                                [
                                                    sym("call-void"),
                                                    "rt_w1s_arena_scan_range",
                                                    [sym("+"), sym("scan"), 16],
                                                    [sym("+"), sym("scan"), sym("totb")],
                                                    sym("a_s"),
                                                    sym("a_e")
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("evac_bytes"), sym("i64"), [sym("-"), [sym("tc-load"), sym("old-bump")], sym("ob0")]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("let*"),
                            [
                                [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                                [
                                    sym("sbhp"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                ],
                                [
                                    sym("used"),
                                    sym("i64"),
                                    [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0]
                                ],
                                [
                                    sym("charge"),
                                    sym("i64"),
                                    [sym("if"), [sym("u>"), sym("evac_bytes"), sym("used")], sym("evac_bytes"), sym("used")]
                                ],
                                [
                                    sym("mlft"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), sym("charge"), sym("mlft")],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                                    [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                    [sym("ret"), sym("root_i")]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                                0,
                                [sym("-"), sym("mlft"), sym("charge")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("a_s")],
                [sym("ret"), sym("root_i")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_remset_ptr_obj_p",
            [[sym("from"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("rcnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                    [sym("rbuf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                    [sym("ri"), sym("i64"), sym("from")],
                    [sym("wi"), sym("i64"), sym("from")],
                    [sym("found"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("rbuf"), 0], [sym(">="), sym("from"), sym("rcnt")]],
                    [sym("ret"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("ri"), sym("rcnt")],
                    [
                        sym("let"),
                        [
                            [sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]],
                            [sym("keep"), sym("i64"), 1]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("e"), 1], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("e"), 1]], 0]],
                                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), sym("hdr"), 1], 0],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("=="), sym("sub"), 8],
                                            [sym("=="), sym("sub"), 24],
                                            [sym("=="), sym("sub"), 32],
                                            [sym("=="), sym("sub"), 40],
                                            [sym("=="), sym("sub"), 104],
                                            [sym("=="), sym("sub"), 120],
                                            [sym("=="), sym("sub"), 152],
                                            [sym("=="), sym("sub"), 168],
                                            [sym("=="), sym("sub"), 176],
                                            [sym("=="), sym("sub"), 200],
                                            [sym("=="), sym("sub"), 232]
                                        ],
                                        [sym("set!"), sym("found"), 1],
                                        [sym("set!"), sym("keep"), 0]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("keep"), 0],
                            [
                                sym("progn"),
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("wi"), 8, 0, sym("e")],
                                [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 1]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                ],
                [sym("tc-store"), sym("remset-count"), sym("wi")],
                [sym("ret"), sym("found")]
            ]
        ],
        [
            sym("routine"),
            "rt_arena_exit_mv",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [sym("if"), [sym("=="), sym("depth"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("new_depth"), sym("i64"), [sym("-"), sym("depth"), 1]],
                        [sym("arr"), sym("i64"), [sym("+"), sym("tc"), 63424]],
                        [
                            sym("new_abase"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("new_depth"), 0],
                                0,
                                [
                                    sym("load"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1], 5]]],
                                    0
                                ]
                            ]
                        ]
                    ],
                    [sym("tc-store"), sym("arena-depth"), sym("new_depth")],
                    [sym("tc-store"), sym("arena-base"), sym("new_abase")],
                    [
                        sym("if"),
                        [sym(">"), sym("new_depth"), 0],
                        [
                            sym("let"),
                            [[sym("outer"), sym("i64"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1], 5]]]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("outer")],
                                16,
                                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("outer")], 16], 1]
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_nursery_shrink"]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_arena_exit",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [sym("if"), [sym("=="), sym("depth"), 0], [sym("ret"), sym("v")]],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("new_depth"), sym("i64"), [sym("-"), sym("depth"), 1]],
                        [sym("arr"), sym("i64"), [sym("+"), sym("tc"), 63424]],
                        [sym("ent"), sym("i64"), [sym("+"), sym("arr"), [sym("shl"), sym("new_depth"), 5]]],
                        [sym("saved_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0]],
                        [sym("saved_ep"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8]],
                        [sym("saved_gc"), sym("i64"), [sym("and"), sym("saved_ep"), 4294967295]],
                        [
                            sym("cur_gc"),
                            sym("i64"),
                            [
                                sym("and"),
                                [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                4294967295
                            ]
                        ],
                        [sym("flags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16]],
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                        [sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]],
                        [sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7]],
                        [sym("obj"), sym("i64"), [sym("-"), sym("vw"), sym("tg")]],
                        [
                            sym("in_arena"),
                            sym("b1"),
                            [
                                sym("and"),
                                [sym("!="), sym("tg"), 0],
                                [sym("!="), sym("vw"), 7],
                                [sym("u>="), sym("obj"), sym("saved_hp")],
                                [sym("u<"), sym("obj"), sym("cur_hp")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("and"), sym("flags"), 2], 0],
                            [sym("=="), [sym("and"), sym("flags"), 1], 0],
                            [sym("=="), sym("saved_gc"), sym("cur_gc")],
                            [sym("u>"), sym("cur_hp"), sym("saved_hp")]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1s_remset_ptr_obj_p", [sym("shr"), sym("saved_ep"), 32]], 0],
                            [sym("set!"), sym("flags"), [sym("or"), sym("flags"), 1]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("flags"), 1], 0],
                            [sym("!="), sym("saved_gc"), sym("cur_gc")],
                            [sym("u<="), sym("cur_hp"), sym("saved_hp")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_arena_exit_mv"], [sym("ret"), sym("v")]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("new_abase"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("new_depth"), 0],
                                    0,
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1], 5]]],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        [sym("tc-store"), sym("arena-depth"), sym("new_depth")],
                        [sym("tc-store"), sym("arena-base"), sym("new_abase")]
                    ],
                    [
                        sym("if"),
                        [sym("not"), sym("in_arena")],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("saved_hp")],
                            [sym("ret"), sym("v")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("max_need"), sym("i64"), [sym("-"), sym("cur_hp"), sym("saved_hp")]],
                            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("os"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                                    [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("alt_s"), 0], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                                        [sym("tc-store"), sym("old-alt-start"), 0],
                                        [sym("tc-store"), sym("old-alt-end"), 0]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                                        [sym("base_sz"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 1048576], sym("nsz"), 1048576]],
                                        [sym("need_sz"), sym("i64"), [sym("and"), [sym("+"), sym("max_need"), 4095], -4096]],
                                        [
                                            sym("isz"),
                                            sym("i64"),
                                            [sym("if"), [sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                                        ],
                                        [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("isz"), 3, 34, -1, 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), sym("v")]]
                                    ],
                                    [sym("tc-store"), sym("old-start"), sym("m")],
                                    [sym("tc-store"), sym("old-bump"), sym("m")],
                                    [sym("tc-store"), sym("old-end"), [sym("+"), sym("m"), sym("isz")]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("tc-load"), sym("semi-size")], 0],
                                        [sym("tc-store"), sym("semi-size"), sym("isz")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("u>"),
                                [sym("+"), [sym("tc-load"), sym("old-bump")], sym("max_need")],
                                [sym("tc-load"), sym("old-end")]
                            ],
                            [
                                sym("let"),
                                [[sym("kept"), sym("val"), sym("v")]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("sbhp"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("u>"), sym("cur_hp"), sym("sbhp")],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("recl"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                                                    [
                                                        sym("mlft"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("u>"), sym("recl"), sym("mlft")],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                                                        [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                        [sym("ret"), sym("kept")]
                                                    ]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                                                    0,
                                                    [sym("-"), sym("mlft"), sym("recl")]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("orig_hl"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                                                ]
                                            ],
                                            [sym("if"), [sym("!="), sym("orig_hl"), 0], [sym("hl-set"), sym("orig_hl")]]
                                        ]
                                    ]
                                ],
                                [sym("tc-store"), sym("is-major"), 1],
                                [sym("call-void"), "rt_gc_entry"],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("nhp"), sym("i64"), [sym("hp-get")]],
                                            [sym("nhl"), sym("i64"), [sym("hl-get")]],
                                            [
                                                sym("mlft2"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                            ],
                                            [
                                                sym("avail2"),
                                                sym("i64"),
                                                [sym("if"), [sym("u>="), sym("nhl"), sym("nhp")], [sym("-"), sym("nhl"), sym("nhp")], 0]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("nhl")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("nhp")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("nhp")],
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("mlft2"), sym("avail2")],
                                            [sym("hl-set"), [sym("+"), sym("nhp"), sym("mlft2")]]
                                        ]
                                    ]
                                ],
                                [sym("ret"), sym("kept")]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("evac_v"),
                                    sym("i64"),
                                    [sym("call"), "rt_w1s_arena_evac_val", [sym("val->i64"), sym("v")], sym("saved_hp"), sym("cur_hp")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("new_depth"), 0],
                                [
                                    sym("let"),
                                    [[sym("outer"), sym("i64"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1], 5]]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("outer")],
                                        16,
                                        [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("outer")], 16], 1]
                                    ]
                                ]
                            ],
                            [sym("ret"), [sym("i64->val"), sym("evac_v")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_sbin_mark",
            [[sym("m"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let"),
                            [[sym("off"), sym("i64"), [sym("shl"), sym("i"), 4]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("off")], sym("m")],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8], 1],
                                    [sym("ret")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_sbin_sweep",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16]],
                        [sym("i"), sym("i64"), 0],
                        [sym("w"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let*"),
                            [
                                [sym("off"), sym("i64"), [sym("shl"), sym("i"), 4]],
                                [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("off")]],
                                [
                                    sym("mk"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("mk"), 0],
                                [
                                    sym("let"),
                                    [[sym("woff"), sym("i64"), [sym("shl"), sym("w"), 4]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("w"), sym("i")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("m")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8], 0],
                                    [sym("set!"), sym("w"), [sym("+"), sym("w"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, -1], 1],
                                    [
                                        sym("sys-void"),
                                        sym("munmap"),
                                        sym("m"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, sym("w")]
                ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_release_blk",
            [[sym("blk"), sym("i64")], [sym("tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("blk"), 2], [sym("ret")]],
            [
                sym("let"),
                [
                    [
                        sym("old"),
                        sym("i64"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 56]], 0, -1]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("old"), 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("enc"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 40]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("and"), sym("enc"), 7], 0],
                                [sym("!="), sym("enc"), 7],
                                [sym("!="), [sym("and"), sym("enc"), -8], 0]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("em"), sym("i64"), [sym("and"), sym("enc"), -8]],
                                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("em")], 16]],
                                    [sym("eab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("em")], 8]],
                                    [
                                        sym("need_w2p"),
                                        sym("b1"),
                                        [
                                            sym("or"),
                                            [
                                                sym("and"),
                                                [sym("=="), [sym("and"), [sym("shr"), sym("fl"), 62], 1], 0],
                                                [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 60], 1], 0]
                                            ],
                                            [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 61], 1], 0],
                                            [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 58], 1], 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), sym("need_w2p"), [sym("!="), sym("tab"), 0]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("blk")],
                                            0,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16, sym("blk")],
                                        [sym("ret")]
                                    ]
                                ],
                                [sym("if"), [sym(">"), sym("eab"), 0], [sym("sys-void"), sym("munmap"), sym("em"), sym("eab")]]
                            ]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("blk"), 4096]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_reg_tc",
            [
                [sym("tc"), sym("i64")],
                [sym("fut_obj"), sym("i64")],
                [sym("blk"), sym("i64")],
                [sym("free_fn"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tab"), 0],
                    [
                        sym("let"),
                        [
                            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("len"), sym("cap")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("old_bytes"),
                                        sym("i64"),
                                        [sym("and"), [sym("+"), [sym("+"), 32, [sym("*"), sym("cap"), 24]], 4095], -4096]
                                    ],
                                    [sym("new_bytes"), sym("i64"), [sym("shl"), sym("old_bytes"), 1]],
                                    [sym("new_cap"), sym("i64"), [sym("udiv"), [sym("-"), sym("new_bytes"), 32], 24]],
                                    [sym("ntab"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("new_bytes"), 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("ntab"), 0], [sym("u>"), sym("ntab"), -4096]],
                                    [sym("ret"), 0]
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("ntab")],
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("+"), 32, [sym("*"), sym("len"), 24]]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("tab"), sym("old_bytes")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntab")], 0, sym("new_cap")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, sym("ntab")],
                                [sym("set!"), sym("tab"), sym("ntab")]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("set!"), sym("tab"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                            [sym("ret"), 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0, 169],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, sym("tab")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("len2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [
                            sym("ep"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tab"), 32], [sym("*"), sym("len2"), 24]]]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("ep"), 0, sym("fut_obj")],
                    [sym("store"), sym("i64"), sym("ep"), 8, sym("blk")],
                    [sym("store"), sym("i64"), sym("ep"), 16, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, [sym("+"), sym("len2"), 1]],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_reg",
            [[sym("fut_obj"), sym("i64")], [sym("blk"), sym("i64")], [sym("free_fn"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                "rt_w1s_fut_weak_reg_tc",
                [sym("tc-load"), sym("base")],
                sym("fut_obj"),
                sym("blk"),
                sym("free_fn")
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_unreg",
            [[sym("blk"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let"),
                            [[sym("off"), sym("i64"), [sym("*"), sym("i"), 24]]],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8]],
                                    sym("blk")
                                ],
                                [
                                    sym("let"),
                                    [[sym("last"), sym("i64"), [sym("-"), sym("len"), 1]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("i"), sym("last")],
                                        [
                                            sym("let"),
                                            [[sym("loff"), sym("i64"), [sym("*"), sym("last"), 24]]],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ep")],
                                                sym("off"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("loff")]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ep")],
                                                [sym("+"), sym("off"), 8],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("loff"), 8]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ep")],
                                                [sym("+"), sym("off"), 16],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("loff"), 16]]
                                            ]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, sym("last")],
                                    [sym("ret")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_sweep",
            [
                [sym("tc"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32]],
                        [sym("nsz"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]],
                        [sym("osz"), sym("i64"), [sym("-"), sym("oe"), sym("os")]],
                        [sym("i"), sym("i64"), 0],
                        [sym("w"), sym("i64"), 0],
                        [sym("has_old"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let*"),
                            [
                                [sym("off"), sym("i64"), [sym("*"), sym("i"), 24]],
                                [sym("fobj"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("off")]],
                                [
                                    sym("blk"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8]]
                                ],
                                [
                                    sym("in_n"),
                                    sym("b1"),
                                    [sym("and"), [sym("!="), sym("ns"), 0], [sym("u<"), [sym("-"), sym("fobj"), sym("ns")], sym("nsz")]]
                                ],
                                [
                                    sym("in_o"),
                                    sym("b1"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("is_maj"), 0],
                                        [sym("!="), sym("os"), 0],
                                        [sym("u<"), [sym("-"), sym("fobj"), sym("os")], sym("osz")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), sym("in_n"), sym("in_o")],
                                [
                                    sym("let"),
                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                        [
                                            sym("let"),
                                            [
                                                [sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1]],
                                                [sym("woff"), sym("i64"), [sym("*"), sym("w"), 24]]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("moved")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8], sym("blk")],
                                            [sym("set!"), sym("w"), [sym("+"), sym("w"), 1]]
                                        ],
                                        [sym("call-void"), "rt_w1s_fut_release_blk", sym("blk"), sym("tab")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("woff"), sym("i64"), [sym("*"), sym("w"), 24]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("w"), sym("i")],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("fobj")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8], sym("blk")]
                                        ]
                                    ],
                                    [sym("set!"), sym("w"), [sym("+"), sym("w"), 1]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("os"), 0], [sym("u<"), [sym("-"), sym("fobj"), sym("os")], sym("osz")]],
                                        [sym("set!"), sym("has_old"), 1]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, sym("w")],
                    [
                        sym("if"),
                        [sym("!="), sym("is_maj"), 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24, [sym("shl"), sym("w"), 32]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("os"), 0], [sym("!="), sym("has_old"), 0]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("tab")],
                                24,
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24], 1]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_release_all",
            [[sym("tc"), sym("i64")], [sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("call-void"),
                            "rt_w1s_fut_release_blk",
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), [sym("*"), sym("i"), 24], 8]],
                            sym("tab")
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("unmap_tab"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("bytes"),
                                    sym("i64"),
                                    [sym("and"), [sym("+"), [sym("+"), 32, [sym("*"), sym("cap"), 24]], 4095], -4096]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, 0],
                            [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_unmap_tab",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                        [
                            sym("bytes"),
                            sym("i64"),
                            [sym("and"), [sym("+"), [sym("+"), 32, [sym("*"), sym("cap"), 24]], 4095], -4096]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, 0],
                    [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_copy_2gen",
            [
                [sym("v"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("to_slot"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("v"), 7]],
                    [sym("ret"), sym("v")]
                ],
                [
                    sym("let"),
                    [[sym("obj"), sym("i64"), [sym("and"), sym("v"), -8]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("!="), sym("ns"), 0],
                                [sym("u<"), [sym("-"), sym("obj"), sym("ns")], [sym("-"), sym("ne"), sym("ns")]]
                            ],
                            [
                                sym("and"),
                                [sym("!="), sym("is_maj"), 0],
                                [sym("!="), sym("os"), 0],
                                [sym("u<"), [sym("-"), sym("obj"), sym("os")], [sym("-"), sym("oe"), sym("os")]]
                            ]
                        ],
                        [sym("tailcall"), "rt_w1s_gc_copy_nursery", sym("obj"), sym("tg"), sym("to_slot")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("tg"), 2],
                            [sym("or"), [sym("!="), sym("is_maj"), 0], [sym("=="), sym("os"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]], 69648], 0],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0], 248], 144],
                                [sym("call-void"), "rt_w1s_sbin_mark", [sym("-"), sym("obj"), 16]]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_scan_range_2gen",
            [
                [sym("s_i"), sym("i64")],
                [sym("e_i"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("to_slot"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("s_i")]],
                [
                    sym("while"),
                    [sym("u<"), sym("cur"), sym("e_i")],
                    [
                        sym("let"),
                        [[sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("ov"), 7], 0], [sym("!="), sym("ov"), 7]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("nv"),
                                        sym("i64"),
                                        [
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
                                [
                                    sym("if"),
                                    [sym("!="), sym("nv"), sym("ov")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("nv")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_scan_obj_2gen",
            [
                [sym("p"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("to_slot"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]],
                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                    [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 8],
                    [
                        sym("let"),
                        [
                            [sym("ov0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8]],
                            [sym("ov1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("ov0"), 7], 0], [sym("!="), sym("ov0"), 7]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("nv0"),
                                        sym("i64"),
                                        [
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
                                [
                                    sym("if"),
                                    [sym("!="), sym("nv0"), sym("ov0")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("nv0")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("ov1"), 7], 0], [sym("!="), sym("ov1"), 7]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("nv1"),
                                        sym("i64"),
                                        [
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
                                [
                                    sym("if"),
                                    [sym("!="), sym("nv1"), sym("ov1")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 16, sym("nv1")]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("+"), sym("p"), 24]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("next"), sym("i64"), [sym("+"), sym("p"), sym("totb")]]],
                    [sym("if"), [sym("=="), sym("sub"), 16], [sym("ret"), sym("next")]],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 104],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8]]],
                            [
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                [sym("+"), sym("p"), 16],
                                [sym("+"), sym("p"), [sym("+"), 16, [sym("shl"), sym("n"), 3]]],
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ],
                            [sym("ret"), sym("next")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 32],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                [sym("+"), sym("p"), 32],
                                sym("next"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ],
                            [sym("ret"), sym("next")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("shr"), 38305832, [sym("shr"), sym("sub"), 3]], 1], 0],
                        [
                            sym("call-void"),
                            "rt_w1s_gc_scan_range_2gen",
                            [sym("+"), sym("p"), 8],
                            [sym("+"), sym("p"), 16],
                            sym("ns"),
                            sym("ne"),
                            sym("os"),
                            sym("oe"),
                            sym("to_slot"),
                            sym("is_maj")
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 168],
                            [
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_2gen",
                                [sym("+"), sym("p"), 16],
                                [sym("+"), sym("p"), 24],
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                sym("to_slot"),
                                sym("is_maj")
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("sub"), 232],
                                [
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_2gen",
                                    [sym("+"), sym("p"), 16],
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
                    [sym("ret"), sym("next")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_copy_nursery",
            [[sym("obj"), sym("i64")], [sym("tg"), sym("i64")], [sym("to_slot"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                    [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1], sym("tg")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]],
                        [sym("dst"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]],
                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("to_slot")],
                        0,
                        [sym("+"), sym("dst"), sym("totb")]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("totb"), 24],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                            [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                            [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("op"), 16]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("totb"), 16],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                                [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("totb"), 32],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                                    [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                                    [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("op"), 16]],
                                    [sym("store"), sym("i64"), sym("dp"), 24, [sym("load"), sym("i64"), sym("op"), 24]]
                                ],
                                [sym("memcpy"), sym("dp"), sym("op"), sym("totb")]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), sym("dst"), 1]],
                    [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_scan_range_minor",
            [
                [sym("s_i"), sym("i64")],
                [sym("e_i"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("nsz"), sym("i64")],
                [sym("to_slot"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("s_i")]],
                [
                    sym("while"),
                    [sym("u<"), sym("cur"), sym("e_i")],
                    [
                        sym("let*"),
                        [
                            [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("tg"), 0], [sym("u<"), [sym("-"), sym("ov"), sym("ns")], sym("nsz")]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("cur")],
                                0,
                                [sym("call"), "rt_w1s_gc_copy_nursery", [sym("and"), sym("ov"), -8], sym("tg"), sym("to_slot")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_scan_obj_minor",
            [
                [sym("p"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("nsz"), sym("i64")],
                [sym("to_slot"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0]],
                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 8],
                    [
                        sym("let*"),
                        [
                            [sym("ov0"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8]],
                            [sym("tg0"), sym("i64"), [sym("and"), sym("ov0"), 7]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("tg0"), 0], [sym("u<"), [sym("-"), sym("ov0"), sym("ns")], sym("nsz")]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("pp"),
                                8,
                                [sym("call"), "rt_w1s_gc_copy_nursery", [sym("and"), sym("ov0"), -8], sym("tg0"), sym("to_slot")]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("ov1"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16]],
                                [sym("tg1"), sym("i64"), [sym("and"), sym("ov1"), 7]]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("tg1"), 0], [sym("u<"), [sym("-"), sym("ov1"), sym("ns")], sym("nsz")]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("pp"),
                                    16,
                                    [sym("call"), "rt_w1s_gc_copy_nursery", [sym("and"), sym("ov1"), -8], sym("tg1"), sym("to_slot")]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("+"), sym("p"), 24]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("next"), sym("i64"), [sym("+"), sym("p"), [sym("shr"), sym("hdr"), 8]]]],
                    [sym("if"), [sym("=="), sym("sub"), 16], [sym("ret"), sym("next")]],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 104],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8]]],
                            [
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                [sym("+"), sym("p"), 16],
                                [sym("+"), sym("p"), [sym("+"), 16, [sym("shl"), sym("n"), 3]]],
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ],
                            [sym("ret"), sym("next")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 32],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                [sym("+"), sym("p"), 32],
                                sym("next"),
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ],
                            [sym("ret"), sym("next")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("shr"), 38305832, [sym("shr"), sym("sub"), 3]], 1], 0],
                        [
                            sym("call-void"),
                            "rt_w1s_gc_scan_range_minor",
                            [sym("+"), sym("p"), 8],
                            [sym("+"), sym("p"), 16],
                            sym("ns"),
                            sym("nsz"),
                            sym("to_slot")
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 168],
                            [
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                [sym("+"), sym("p"), 16],
                                [sym("+"), sym("p"), 24],
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("sub"), 232],
                                [
                                    sym("call-void"),
                                    "rt_w1s_gc_scan_range_minor",
                                    [sym("+"), sym("p"), 16],
                                    sym("next"),
                                    sym("ns"),
                                    sym("nsz"),
                                    sym("to_slot")
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("next")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_scan_all_roots_minor",
            [
                [sym("tc"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("nsz"), sym("i64")],
                [sym("to_slot"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur_fp"), sym("i64"), [sym("fp-get")]]],
                [
                    sym("while"),
                    [sym("and"), [sym("!="), sym("cur_fp"), 0], [sym("=="), [sym("and"), sym("cur_fp"), 7], 0]],
                    [
                        sym("let"),
                        [
                            [
                                sym("nslots"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("nslots"), 0], [sym("<"), sym("nslots"), 65536]],
                            [
                                sym("let"),
                                [
                                    [sym("s_beg"), sym("i64"), [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1], 8]]],
                                    [sym("s_end"), sym("i64"), [sym("-"), sym("cur_fp"), 8]]
                                ],
                                [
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
                    [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0]]
                ]
            ],
            [
                sym("call-void"),
                "rt_w1s_gc_scan_range_minor",
                [sym("+"), sym("tc"), 232],
                [sym("+"), sym("tc"), 264],
                sym("ns"),
                sym("nsz"),
                sym("to_slot")
            ],
            [
                sym("call-void"),
                "rt_w1s_gc_scan_range_minor",
                [sym("+"), sym("tc"), 65480],
                [sym("+"), sym("tc"), 65488],
                sym("ns"),
                sym("nsz"),
                sym("to_slot")
            ],
            [
                sym("call-void"),
                "rt_w1s_gc_scan_range_minor",
                [sym("+"), sym("tc"), 69744],
                [sym("+"), sym("tc"), 69800],
                sym("ns"),
                sym("nsz"),
                sym("to_slot")
            ],
            [
                sym("let"),
                [
                    [
                        sym("jrs"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                    ],
                    [
                        sym("jre"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                    ],
                    [
                        sym("jrs2"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0]
                    ],
                    [
                        sym("jre2"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("jrs"), 0], [sym("u<"), sym("jrs"), sym("jre")]],
                    [
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_minor",
                        sym("jrs"),
                        sym("jre"),
                        sym("ns"),
                        sym("nsz"),
                        sym("to_slot")
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("jrs2"), 0], [sym("u<"), sym("jrs2"), sym("jre2")]],
                    [
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_minor",
                        sym("jrs2"),
                        sym("jre2"),
                        sym("ns"),
                        sym("nsz"),
                        sym("to_slot")
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("jnode"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("jnode"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cs"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554408]], 0]
                                ],
                                [
                                    sym("ce"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554416]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("u<"), sym("cs"), sym("ce")],
                                    [sym("!="), sym("cs"), sym("jrs")],
                                    [sym("!="), sym("cs"), sym("jrs2")]
                                ],
                                [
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
                        [
                            sym("set!"),
                            sym("jnode"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554424]], 0]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
                [
                    sym("if"),
                    [sym(">"), sym("eargc"), 0],
                    [
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_minor",
                        [sym("+"), sym("tc"), 512],
                        [sym("+"), sym("tc"), [sym("+"), 512, [sym("*"), sym("eargc"), 8]]],
                        sym("ns"),
                        sym("nsz"),
                        sym("to_slot")
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("non-main")], 0],
                [
                    sym("progn"),
                    [
                        sym("let"),
                        [
                            [sym("sr_s"), sym("i64"), [sym("sym-addr"), "rt_static_roots_start"]],
                            [sym("sr_e"), sym("i64"), [sym("sym-addr"), "rt_static_roots_end"]],
                            [sym("mg_s"), sym("i64"), [sym("sym-addr"), "xa_mut_globals_start"]],
                            [sym("mg_e"), sym("i64"), [sym("sym-addr"), "xa_mut_globals_end"]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("sr_s"), sym("sr_e")],
                            [
                                sym("call-void"),
                                "rt_w1s_gc_scan_range_minor",
                                sym("sr_s"),
                                sym("sr_e"),
                                sym("ns"),
                                sym("nsz"),
                                sym("to_slot")
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("mg_s"), sym("mg_e")],
                            [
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
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [sym("cg_s"), sym("i64"), [sym("sym-addr"), "xa_const_globals_start"]],
                                [sym("cg_e"), sym("i64"), [sym("sym-addr"), "xa_const_globals_end"]]
                            ],
                            [
                                sym("if"),
                                [sym("u<"), sym("cg_s"), sym("cg_e")],
                                [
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
            [
                sym("let"),
                [
                    [sym("rcnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                    [sym("rbuf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                    [sym("ri"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("rbuf"), 0], [sym(">"), sym("rcnt"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("ri"), sym("rcnt")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("slot_addr"),
                                    sym("i64"),
                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("slot_addr"), 1], 0],
                                [
                                    sym("let"),
                                    [[sym("wob"), sym("i64"), [sym("-"), sym("slot_addr"), 1]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wob")], 0], 1], 0],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("_wnx"),
                                                    sym("i64"),
                                                    [sym("call"), "rt_w1s_gc_scan_obj_minor", sym("wob"), sym("ns"), sym("nsz"), sym("to_slot")]
                                                ]
                                            ],
                                            [sym("set!"), sym("_wnx"), 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0]],
                                        [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("tg"), 0], [sym("!="), sym("ov"), 7]],
                                        [
                                            sym("let"),
                                            [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                                            [
                                                sym("if"),
                                                [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("slot_addr")],
                                                    0,
                                                    [sym("call"), "rt_w1s_gc_copy_nursery", sym("obj"), sym("tg"), sym("to_slot")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_sweep_syms_2gen",
            [
                [sym("tc"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("prev_addr"), sym("i64"), [sym("+"), sym("tc"), 104]],
                    [sym("cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("nxt"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 24]], 0]
                            ],
                            [
                                sym("in_col"),
                                sym("b1"),
                                [
                                    sym("or"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("ns"), 0],
                                        [sym("u>="), sym("cur"), sym("ns")],
                                        [sym("u<"), sym("cur"), sym("ne")]
                                    ],
                                    [
                                        sym("and"),
                                        [sym("!="), sym("is_maj"), 0],
                                        [sym("!="), sym("os"), 0],
                                        [sym("u>="), sym("cur"), sym("os")],
                                        [sym("u<"), sym("cur"), sym("oe")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            sym("in_col"),
                            [
                                sym("let"),
                                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                    [
                                        sym("let"),
                                        [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0, sym("moved")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24]], 0, sym("nxt")],
                                        [sym("set!"), sym("prev_addr"), [sym("+"), sym("moved"), 24]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0, sym("nxt")],
                                        [
                                            sym("let"),
                                            [[sym("wsp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_weak_swept"]]]],
                                            [sym("store"), sym("i64"), sym("wsp"), 0, [sym("+"), [sym("load"), sym("i64"), sym("wsp"), 0], 1]]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("prev_addr"), [sym("+"), sym("cur"), 24]]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                    0
                ],
                [
                    sym("let"),
                    [[sym("dirty"), sym("i64"), [sym("tc-load"), sym("weak-sym-dirty")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("dirty"), 1], 0],
                            [sym("and"), [sym("!="), sym("is_maj"), 0], [sym("!="), [sym("and"), sym("dirty"), 2], 0]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("bkts"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                                ],
                                [sym("bkt"), sym("i64"), 0],
                                [sym("any_surv"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("bkt"), 16384],
                                [
                                    sym("let*"),
                                    [
                                        [sym("pa"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]]],
                                        [sym("scur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0]]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("scur"), 0],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("snxt"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("scur"), 24]], 0]
                                                ],
                                                [
                                                    sym("in_col"),
                                                    sym("b1"),
                                                    [
                                                        sym("or"),
                                                        [
                                                            sym("and"),
                                                            [sym("!="), sym("ns"), 0],
                                                            [sym("u>="), sym("scur"), sym("ns")],
                                                            [sym("u<"), sym("scur"), sym("ne")]
                                                        ],
                                                        [
                                                            sym("and"),
                                                            [sym("!="), sym("is_maj"), 0],
                                                            [sym("!="), sym("os"), 0],
                                                            [sym("u>="), sym("scur"), sym("os")],
                                                            [sym("u<"), sym("scur"), sym("oe")]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                sym("in_col"),
                                                [
                                                    sym("let"),
                                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scur")], 0]]],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                                        [
                                                            sym("let"),
                                                            [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1]]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("moved")],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24]], 0, sym("snxt")],
                                                            [sym("set!"), sym("pa"), [sym("+"), sym("moved"), 24]],
                                                            [sym("set!"), sym("any_surv"), 1]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("snxt")],
                                                            [
                                                                sym("let"),
                                                                [[sym("wsp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_weak_swept"]]]],
                                                                [sym("store"), sym("i64"), sym("wsp"), 0, [sym("+"), [sym("load"), sym("i64"), sym("wsp"), 0], 1]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [sym("set!"), sym("pa"), [sym("+"), sym("scur"), 24]]
                                            ],
                                            [sym("set!"), sym("scur"), sym("snxt")]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("bkt"), [sym("+"), sym("bkt"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("is_maj"), 0],
                                [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0], 2, 0]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("old-start")], 0],
                                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0], 1, 0]],
                                    [
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("any_surv"), 0], [sym("!="), [sym("and"), sym("dirty"), 2], 0]],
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
        [
            sym("routine"),
            "rt_gc_scan_obj",
            [
                [sym("p"), sym("i64")],
                [sym("from_s"), sym("i64")],
                [sym("from_e"), sym("i64")],
                [sym("to_ptr_slot"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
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
        [
            sym("routine"),
            "rt_w1s_gc_scan_all_roots",
            [
                [sym("tc"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("to_slot"), sym("i64")],
                [sym("is_maj"), sym("i64")],
                [sym("scan_rem"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur_fp"), sym("i64"), [sym("fp-get")]]],
                [
                    sym("while"),
                    [sym("and"), [sym("!="), sym("cur_fp"), 0], [sym("=="), [sym("and"), sym("cur_fp"), 7], 0]],
                    [
                        sym("let"),
                        [
                            [
                                sym("nslots"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("nslots"), 0], [sym("<"), sym("nslots"), 65536]],
                            [
                                sym("let"),
                                [
                                    [sym("s_beg"), sym("i64"), [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1], 8]]],
                                    [sym("s_end"), sym("i64"), [sym("-"), sym("cur_fp"), 8]]
                                ],
                                [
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
                    [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0]]
                ]
            ],
            [
                sym("call-void"),
                "rt_w1s_gc_scan_range_2gen",
                [sym("+"), sym("tc"), 232],
                [sym("+"), sym("tc"), 264],
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                sym("is_maj")
            ],
            [
                sym("call-void"),
                "rt_w1s_gc_scan_range_2gen",
                [sym("+"), sym("tc"), 65480],
                [sym("+"), sym("tc"), 65488],
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                sym("is_maj")
            ],
            [
                sym("call-void"),
                "rt_w1s_gc_scan_range_2gen",
                [sym("+"), sym("tc"), 69744],
                [sym("+"), sym("tc"), 69800],
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                sym("is_maj")
            ],
            [
                sym("let"),
                [
                    [
                        sym("jrs"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                    ],
                    [
                        sym("jre"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                    ],
                    [
                        sym("jrs2"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0]
                    ],
                    [
                        sym("jre2"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("jrs"), 0], [sym("u<"), sym("jrs"), sym("jre")]],
                    [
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
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("jrs2"), 0], [sym("u<"), sym("jrs2"), sym("jre2")]],
                    [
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
                [
                    sym("let"),
                    [
                        [
                            sym("jnode"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("jnode"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cs"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554408]], 0]
                                ],
                                [
                                    sym("ce"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554416]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("u<"), sym("cs"), sym("ce")],
                                    [sym("!="), sym("cs"), sym("jrs")],
                                    [sym("!="), sym("cs"), sym("jrs2")]
                                ],
                                [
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
                        [
                            sym("set!"),
                            sym("jnode"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554424]], 0]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
                [
                    sym("if"),
                    [sym(">"), sym("eargc"), 0],
                    [
                        sym("call-void"),
                        "rt_w1s_gc_scan_range_2gen",
                        [sym("+"), sym("tc"), 512],
                        [sym("+"), sym("tc"), [sym("+"), 512, [sym("*"), sym("eargc"), 8]]],
                        sym("ns"),
                        sym("ne"),
                        sym("os"),
                        sym("oe"),
                        sym("to_slot"),
                        sym("is_maj")
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("non-main")], 0],
                [
                    sym("progn"),
                    [
                        sym("let"),
                        [
                            [sym("sr_s"), sym("i64"), [sym("sym-addr"), "rt_static_roots_start"]],
                            [sym("sr_e"), sym("i64"), [sym("sym-addr"), "rt_static_roots_end"]],
                            [sym("mg_s"), sym("i64"), [sym("sym-addr"), "xa_mut_globals_start"]],
                            [sym("mg_e"), sym("i64"), [sym("sym-addr"), "xa_mut_globals_end"]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("sr_s"), sym("sr_e")],
                            [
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
                        [
                            sym("if"),
                            [sym("u<"), sym("mg_s"), sym("mg_e")],
                            [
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
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [sym("cg_s"), sym("i64"), [sym("sym-addr"), "xa_const_globals_start"]],
                                [sym("cg_e"), sym("i64"), [sym("sym-addr"), "xa_const_globals_end"]]
                            ],
                            [
                                sym("if"),
                                [sym("u<"), sym("cg_s"), sym("cg_e")],
                                [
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
            [
                sym("if"),
                [sym("!="), sym("scan_rem"), 0],
                [
                    sym("let"),
                    [
                        [sym("rcnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                        [sym("rbuf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                        [sym("ri"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("rbuf"), 0], [sym(">"), sym("rcnt"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("ri"), sym("rcnt")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("slot_addr"),
                                        sym("i64"),
                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("slot_addr"), 1], 0],
                                    [
                                        sym("let"),
                                        [[sym("wob"), sym("i64"), [sym("-"), sym("slot_addr"), 1]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("is_maj"), 0],
                                                [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wob")], 0], 1], 0]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("_wnx"),
                                                        sym("i64"),
                                                        [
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
                                                [sym("set!"), sym("_wnx"), 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0]]],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), [sym("and"), sym("ov"), 7], 0], [sym("!="), sym("ov"), 7]],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("nv"),
                                                        sym("i64"),
                                                        [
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
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("nv"), sym("ov")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0, sym("nv")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_run",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("sz0"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                    [
                        sym("nsz"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("sz0"), 0],
                            [sym("if"), [sym("u>"), sym("ne"), sym("ns")], [sym("-"), sym("ne"), sym("ns")], 65536],
                            sym("sz0")
                        ]
                    ],
                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                    [
                        sym("used_n"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>="), sym("cur_hp"), sym("ns")]],
                            [sym("-"), sym("cur_hp"), sym("ns")],
                            0
                        ]
                    ],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                    [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                    [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                    [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                    [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
                    [sym("maj_req"), sym("i64"), [sym("tc-load"), sym("is-major")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("maj_req"), 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0], 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("sb_bytes"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0]
                                    ],
                                    [
                                        sym("sb_cnt"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0]
                                    ],
                                    [sym("sb_thresh"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 16777216], sym("nsz"), 16777216]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("u>="), sym("sb_bytes"), sym("sb_thresh")], [sym("u>="), sym("sb_cnt"), 128]],
                                    [sym("set!"), sym("maj_req"), 1]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ftab"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("maj_req"), 0], [sym("!="), sym("ftab"), 0]],
                                [
                                    sym("let"),
                                    [
                                        [sym("flen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ftab")], 8]],
                                        [sym("fhd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ftab")], 24]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [
                                                sym("and"),
                                                [sym(">="), sym("flen"), 64],
                                                [sym(">="), sym("flen"), [sym("shl"), [sym("shr"), sym("fhd"), 32], 1]]
                                            ],
                                            [sym(">="), [sym("and"), sym("fhd"), 4294967295], 64]
                                        ],
                                        [sym("set!"), sym("maj_req"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("tc-store"),
                    sym("gc-bytes-alloc"),
                    [sym("+"), [sym("tc-load"), sym("gc-bytes-alloc")], sym("used_n")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("os"), 0], [sym("!="), sym("ns"), 0], [sym("=="), sym("maj_req"), 0]],
                    [
                        sym("let*"),
                        [
                            [
                                sym("init_osz"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("u>="), sym("nsz"), 1048576]],
                                    [sym("shl"), sym("nsz"), 1],
                                    [sym("if"), [sym("u<"), sym("nsz"), 65536], 65536, sym("nsz")]
                                ]
                            ],
                            [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("init_osz"), 3, 34, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                        ],
                        [sym("tc-store"), sym("old-start"), sym("m")],
                        [sym("tc-store"), sym("old-bump"), sym("m")],
                        [sym("tc-store"), sym("old-end"), [sym("+"), sym("m"), sym("init_osz")]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("semi-size")], 0],
                            [sym("tc-store"), sym("semi-size"), sym("init_osz")]
                        ],
                        [sym("set!"), sym("os"), sym("m")],
                        [sym("set!"), sym("ob"), sym("m")],
                        [sym("set!"), sym("oe"), [sym("+"), sym("m"), sym("init_osz")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("os"), 0], [sym("=="), sym("ns"), 0]],
                    [
                        sym("let"),
                        [[sym("to_s"), sym("i64"), sym("alt_s")], [sym("to_e"), sym("i64"), sym("alt_e")]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("to_s"), 0],
                                [sym("u<"), [sym("-"), sym("to_e"), sym("to_s")], sym("nsz")]
                            ],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("to_s"), 0], [sym("u>"), sym("to_e"), sym("to_s")]],
                                    [sym("sys-void"), sym("munmap"), sym("to_s"), [sym("-"), sym("to_e"), sym("to_s")]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("nsz"), 3, 34, -1, 0]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                                    ],
                                    [sym("set!"), sym("to_s"), sym("m")],
                                    [sym("set!"), sym("to_e"), [sym("+"), sym("m"), sym("nsz")]]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("to_slot"), sym("i64"), [sym("+"), sym("tc"), 56]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0, sym("to_s")],
                            [
                                sym("let"),
                                [[sym("new_hp"), sym("i64"), sym("to_s")]],
                                [sym("tc-store"), sym("nursery-start"), sym("to_s")],
                                [sym("tc-store"), sym("nursery-end"), sym("to_e")],
                                [sym("tc-store"), sym("nursery-size"), [sym("-"), sym("to_e"), sym("to_s")]],
                                [sym("tc-store"), sym("old-alt-start"), sym("ns")],
                                [sym("tc-store"), sym("old-alt-end"), sym("ne")],
                                [sym("tc-store"), sym("old-bump"), 0],
                                [sym("tc-store"), sym("is-major"), 0],
                                [sym("tc-store"), sym("remset-count"), 0],
                                [sym("tc-store"), sym("gc-minor-cnt"), [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], 1]],
                                [sym("tc-store"), sym("gc-bytes-live"), [sym("-"), sym("new_hp"), sym("to_s")]],
                                [sym("hp-set"), sym("new_hp")],
                                [sym("hl-set"), sym("to_e")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("to_e")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("new_hp")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("new_hp")]
                                    ]
                                ],
                                [sym("call-void"), "rt_w1s_sync_arenas", sym("tc"), sym("new_hp")],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("maj_req"), 0],
                        [sym("!="), sym("ns"), 0],
                        [sym("!="), sym("os"), 0],
                        [sym("u<="), [sym("+"), sym("ob"), sym("used_n")], sym("oe")]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("to_slot"), sym("i64"), [sym("+"), sym("tc"), 56]],
                            [sym("scan_s"), sym("i64"), sym("ob")],
                            [sym("nsz_cur"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1s_gc_scan_all_roots_minor",
                            sym("tc"),
                            sym("ns"),
                            sym("nsz_cur"),
                            sym("to_slot")
                        ],
                        [
                            sym("let"),
                            [[sym("scan"), sym("i64"), sym("scan_s")]],
                            [
                                sym("while"),
                                [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]],
                                [
                                    sym("set!"),
                                    sym("scan"),
                                    [sym("call"), "rt_w1s_gc_scan_obj_minor", sym("scan"), sym("ns"), sym("nsz_cur"), sym("to_slot")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_gc_sweep_syms_2gen", sym("tc"), sym("ns"), sym("ne"), 0, 0, 0],
                        [
                            sym("call-void"),
                            "rt_w1s_fut_weak_sweep",
                            sym("tc"),
                            sym("ns"),
                            sym("ne"),
                            sym("os"),
                            sym("oe"),
                            0
                        ],
                        [
                            sym("let"),
                            [[sym("new_ob"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]]],
                            [sym("tc-store"), sym("remset-count"), 0],
                            [sym("tc-store"), sym("gc-minor-cnt"), [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], 1]],
                            [sym("tc-store"), sym("gc-bytes-live"), [sym("-"), sym("new_ob"), sym("os")]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("alt_s"), 0],
                                    [sym("!="), sym("alt_s"), sym("os")],
                                    [sym("u>"), sym("alt_e"), sym("alt_s")]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("u>"), [sym("-"), sym("alt_e"), sym("alt_s")], sym("nsz")],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w1s_nursery_unmap", sym("ns"), sym("ne")],
                                            [sym("set!"), sym("ns"), sym("alt_s")],
                                            [sym("set!"), sym("ne"), sym("alt_e")],
                                            [sym("tc-store"), sym("nursery-start"), sym("alt_s")],
                                            [sym("tc-store"), sym("nursery-end"), sym("alt_e")],
                                            [sym("tc-store"), sym("nursery-size"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                                        ],
                                        [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                                    ],
                                    [sym("tc-store"), sym("old-alt-start"), 0],
                                    [sym("tc-store"), sym("old-alt-end"), 0]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("soft_end"), sym("i64"), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("soft_end"), sym("ne")],
                                    [sym("tc-store"), sym("nursery-end"), sym("soft_end")]
                                ],
                                [sym("set!"), sym("ne"), sym("soft_end")]
                            ],
                            [sym("hp-set"), sym("ns")],
                            [sym("hl-set"), sym("ne")],
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("ne")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("ns")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("ns")]
                                ]
                            ],
                            [sym("call-void"), "rt_w1s_sync_arenas", sym("tc"), sym("ns")],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("old_used"),
                            sym("i64"),
                            [sym("if"), [sym("u>="), sym("ob"), sym("os")], [sym("-"), sym("ob"), sym("os")], 0]
                        ],
                        [sym("extra_need"), sym("i64"), [sym("if"), [sym(">"), sym("maj_req"), 1], sym("maj_req"), 0]],
                        [
                            sym("need0"),
                            sym("i64"),
                            [sym("+"), [sym("+"), [sym("+"), sym("old_used"), sym("used_n")], sym("extra_need")], 4096]
                        ],
                        [sym("room"), sym("i64"), [sym("call"), "rt_w1s_req_room", sym("extra_need")]],
                        [
                            sym("need"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), sym("room"), sym("need0")], sym("room"), sym("need0")]
                        ],
                        [sym("semi0"), sym("i64"), [sym("tc-load"), sym("semi-size")]],
                        [
                            sym("new_sz"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("u<"), [sym("+"), sym("semi0"), sym("nsz")], 65536],
                                65536,
                                [sym("+"), sym("semi0"), sym("nsz")]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("new_sz"), sym("need")],
                        [
                            sym("if"),
                            [sym("u>="), sym("new_sz"), 4294967296],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                        ],
                        [sym("set!"), sym("new_sz"), [sym("shl"), sym("new_sz"), 1]]
                    ],
                    [
                        sym("let"),
                        [[sym("new_old"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("new_old"), 0], [sym("u>"), sym("new_old"), -4096]],
                            [
                                sym("let"),
                                [[sym("min_sz"), sym("i64"), [sym("and"), [sym("+"), sym("need0"), 4095], -4096]]],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("min_sz"), sym("new_sz")],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("new_sz"), sym("min_sz")],
                                        [sym("set!"), sym("new_old"), [sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("new_old"), 0], [sym("u>"), sym("new_old"), -4096]],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("tmp_slot"), sym("ptr"), [sym("alloca"), 8]],
                                [sym("to_slot"), sym("i64"), [sym("ptr->i64"), sym("tmp_slot")]]
                            ],
                            [sym("store"), sym("i64"), sym("tmp_slot"), 0, sym("new_old")],
                            [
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
                            [
                                sym("let"),
                                [[sym("scan"), sym("i64"), sym("new_old")]],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]],
                                    [
                                        sym("set!"),
                                        sym("scan"),
                                        [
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
                            [
                                sym("call-void"),
                                "rt_w1s_gc_sweep_syms_2gen",
                                sym("tc"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                1
                            ],
                            [
                                sym("call-void"),
                                "rt_w1s_fut_weak_sweep",
                                sym("tc"),
                                sym("ns"),
                                sym("ne"),
                                sym("os"),
                                sym("oe"),
                                1
                            ],
                            [sym("call-void"), "rt_w1s_sbin_sweep", sym("tc")],
                            [
                                sym("let"),
                                [[sym("final_to"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                                    [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                                ],
                                [sym("tc-store"), sym("old-start"), sym("new_old")],
                                [sym("tc-store"), sym("old-end"), [sym("+"), sym("new_old"), sym("new_sz")]],
                                [sym("tc-store"), sym("old-bump"), sym("final_to")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("live_o"), sym("i64"), [sym("-"), sym("final_to"), sym("new_old")]],
                                        [sym("s_need"), sym("i64"), [sym("shl"), sym("live_o"), 1]],
                                        [sym("s_cur"), sym("i64"), [sym("if"), [sym("=="), sym("semi0"), 0], sym("new_sz"), sym("semi0")]]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("u<="), sym("s_cur"), sym("s_need")],
                                        [sym("set!"), sym("s_cur"), [sym("shl"), sym("s_cur"), 1]]
                                    ],
                                    [sym("tc-store"), sym("semi-size"), sym("s_cur")],
                                    [sym("tc-store"), sym("gc-bytes-live"), sym("live_o")]
                                ],
                                [sym("tc-store"), sym("remset-count"), 0],
                                [sym("tc-store"), sym("is-major"), 0],
                                [sym("tc-store"), sym("gc-major-cnt"), [sym("+"), [sym("tc-load"), sym("gc-major-cnt")], 1]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("alt_s"), 0],
                                        [sym("!="), sym("alt_s"), sym("os")],
                                        [sym("u>"), sym("alt_e"), sym("alt_s")]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("ns"), 0],
                                            [sym("u>"), [sym("-"), sym("alt_e"), sym("alt_s")], sym("nsz")]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w1s_nursery_unmap", sym("ns"), sym("ne")],
                                            [sym("set!"), sym("ns"), sym("alt_s")],
                                            [sym("set!"), sym("ne"), sym("alt_e")],
                                            [sym("tc-store"), sym("nursery-start"), sym("alt_s")],
                                            [sym("tc-store"), sym("nursery-end"), sym("alt_e")],
                                            [sym("tc-store"), sym("nursery-size"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                                        ],
                                        [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                                    ]
                                ],
                                [sym("tc-store"), sym("old-alt-start"), 0],
                                [sym("tc-store"), sym("old-alt-end"), 0],
                                [
                                    sym("if"),
                                    [sym("!="), sym("ns"), 0],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("ne"), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]],
                                        [sym("tc-store"), sym("nursery-end"), sym("ne")],
                                        [sym("hp-set"), sym("ns")],
                                        [sym("hl-set"), sym("ne")],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("ne")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("ns")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("ns")]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_w1s_sync_arenas", sym("tc"), sym("ns")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("ysz"),
                                            sym("i64"),
                                            [sym("if"), [sym("!="), sym("ns"), 0], [sym("-"), sym("ne"), sym("ns")], 0]
                                        ]
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_w1s_old_trim",
                                        sym("new_old"),
                                        sym("new_sz"),
                                        [sym("-"), sym("final_to"), sym("new_old")],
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
        [
            sym("routine"),
            "rt_w1s_req_room",
            [[sym("req"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("req"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [[sym("r4"), sym("i64"), [sym("shl"), sym("req"), 2]]],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 320]], 0],
                        2
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("cap"),
                                sym("i64"),
                                [
                                    sym("+"),
                                    sym("req"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 336]], 0]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("if"), [sym("u<"), sym("cap"), sym("r4")], sym("cap"), sym("r4")]]
                    ]
                ],
                [sym("ret"), sym("r4")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_old_trim",
            [
                [sym("new_old"), sym("i64")],
                [sym("new_sz"), sym("i64")],
                [sym("live_o"), sym("i64")],
                [sym("req"), sym("i64")],
                [sym("young"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                    [
                        sym("yz"),
                        sym("i64"),
                        [sym("if"), [sym("u>"), sym("young"), sym("nsz")], sym("young"), sym("nsz")]
                    ],
                    [
                        sym("k0"),
                        sym("i64"),
                        [sym("+"), [sym("+"), sym("live_o"), [sym("call"), "rt_w1s_req_room", sym("req")]], 4096]
                    ],
                    [sym("semi"), sym("i64"), [sym("tc-load"), sym("semi-size")]],
                    [
                        sym("k1"),
                        sym("i64"),
                        [sym("+"), [sym("if"), [sym("u>"), sym("semi"), sym("k0")], sym("semi"), sym("k0")], sym("yz")]
                    ],
                    [sym("keep"), sym("i64"), [sym("and"), [sym("+"), sym("k1"), 4095], -4096]]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("keep"), sym("new_sz")],
                    [
                        sym("progn"),
                        [
                            sym("sys-void"),
                            sym("munmap"),
                            [sym("+"), sym("new_old"), sym("keep")],
                            [sym("-"), sym("new_sz"), sym("keep")]
                        ],
                        [sym("tc-store"), sym("old-end"), [sym("+"), sym("new_old"), sym("keep")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_gc_grow_for",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cur_s"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("cur_e"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                    [
                        sym("live"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("cur_s"), 0], [sym("u>="), sym("cur_hp"), sym("cur_s")]],
                            [sym("-"), sym("cur_hp"), sym("cur_s")],
                            0
                        ]
                    ],
                    [sym("need"), sym("i64"), [sym("+"), sym("live"), sym("nbytes")]],
                    [
                        sym("cur_sz"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("cur_s"), 0], [sym("u>"), sym("cur_e"), sym("cur_s")]],
                            [sym("-"), sym("cur_e"), sym("cur_s")],
                            65536
                        ]
                    ],
                    [sym("new_sz"), sym("i64"), [sym("if"), [sym("u<"), sym("cur_sz"), 65536], 65536, sym("cur_sz")]]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("new_sz"), sym("need")],
                    [
                        sym("if"),
                        [sym("u>="), sym("new_sz"), 2147483648],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                    ],
                    [sym("set!"), sym("new_sz"), [sym("shl"), sym("new_sz"), 1]]
                ],
                [
                    sym("let"),
                    [
                        [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                        [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
                        [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("alt_s"), 0],
                            [sym("u>"), sym("alt_e"), sym("alt_s")],
                            [sym("!="), sym("alt_s"), sym("os")]
                        ],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                            [sym("tc-store"), sym("old-alt-start"), 0],
                            [sym("tc-store"), sym("old-alt-end"), 0]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("new_sz"), 3, 34, -1, 0]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("cur_s"), 0],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("nursery-start"), sym("m")],
                            [sym("tc-store"), sym("nursery-end"), [sym("+"), sym("m"), sym("new_sz")]],
                            [sym("tc-store"), sym("nursery-size"), sym("new_sz")],
                            [sym("hp-set"), sym("m")],
                            [sym("hl-set"), [sym("+"), sym("m"), sym("new_sz")]],
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [
                                    sym("let"),
                                    [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("tc"), 368]],
                                        0,
                                        [sym("+"), sym("m"), sym("new_sz")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("m")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("m")]
                                ]
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("old-alt-start"), sym("m")],
                            [sym("tc-store"), sym("old-alt-end"), [sym("+"), sym("m"), sym("new_sz")]],
                            [sym("call-void"), "rt_gc_entry"]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_perm_alloc",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("nbytes"), 536870912],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
            ],
            [
                sym("let"),
                [
                    [
                        sym("sz"),
                        sym("i64"),
                        [sym("if"), [sym("<="), sym("nbytes"), 0], 8, [sym("and"), [sym("+"), sym("nbytes"), 7], -8]]
                    ],
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_lock"]]],
                    [sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432]]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                        [sym("if"), sym("ok"), [sym("break")]]
                    ],
                    [sym("spin-hint")]
                ],
                [sym("store"), sym("i64"), sym("lkp"), 0, [sym("or"), [sym("load"), sym("i64"), sym("lkp"), 0], 1]],
                [
                    sym("let*"),
                    [
                        [sym("pp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]]],
                        [sym("pe_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]]],
                        [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("pp_addr"), 0]],
                        [sym("pend"), sym("i64"), [sym("load"), sym("i64"), sym("pe_addr"), 0]]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), [sym("+"), sym("p"), sym("sz")], sym("pend")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("chunk"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("sz"), 8388608],
                                        8388608,
                                        [sym("and"), [sym("+"), sym("sz"), 4095], -4096]
                                    ]
                                ],
                                [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("chunk"), 3, 34, -1, 0]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("lkp"),
                                        0,
                                        [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0], -2]
                                    ],
                                    [sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                                    [sym("call-void"), "rt_gc_oom"],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [sym("set!"), sym("p"), sym("m")],
                            [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                            [sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("pp_addr"), 0, [sym("+"), sym("p"), sym("sz")]],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("lkp"),
                        0,
                        [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0], -2]
                    ],
                    [sym("store-rel"), sym("i64"), sym("lp"), 0, 0],
                    [sym("ret"), sym("p")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_freeze_val_rec",
            [[sym("v"), sym("i64")], [sym("depth"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [
                sym("if"),
                [sym(">"), sym("depth"), 1024],
                [sym("progn"), [sym("call-void"), "rt_sb_stack_err"], [sym("ret"), sym("v")]]
            ],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("v"), 7]],
                    [sym("ret"), sym("v")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]],
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                        [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                        [
                            sym("in_n"),
                            sym("b1"),
                            [
                                sym("and"),
                                [sym("!="), sym("ns"), 0],
                                [sym("u>="), sym("obj"), sym("ns")],
                                [sym("u<"), sym("obj"), sym("ne")]
                            ]
                        ],
                        [
                            sym("in_o"),
                            sym("b1"),
                            [
                                sym("and"),
                                [sym("!="), sym("os"), 0],
                                [sym("u>="), sym("obj"), sym("os")],
                                [sym("u<"), sym("obj"), sym("oe")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("not"), [sym("or"), sym("in_n"), sym("in_o")]],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("tg"), 2],
                                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0], 248], 144]
                                ],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16]], 8, 1]
                            ],
                            [sym("ret"), sym("v")]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                            [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1], sym("tg")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]],
                                [sym("dst"), sym("i64"), [sym("call"), "rt_w1s_perm_alloc", sym("totb")]]
                            ],
                            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("obj")], sym("totb")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0, [sym("or"), sym("dst"), 1]],
                            [
                                sym("if"),
                                [sym("=="), sym("sub"), 8],
                                [
                                    sym("let"),
                                    [[sym("cur_dst"), sym("i64"), sym("dst")]],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("cv"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_dst"), 8]], 0]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("fcv"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_w1s_freeze_val_rec", sym("cv"), [sym("+"), sym("depth"), 1]]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_dst"), 8]], 0, sym("fcv")]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("dv"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_dst"), 16]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("and"), sym("dv"), 7], 1],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("dobj"), sym("i64"), [sym("-"), sym("dv"), 1]],
                                                        [
                                                            sym("din_n"),
                                                            sym("b1"),
                                                            [
                                                                sym("and"),
                                                                [sym("!="), sym("ns"), 0],
                                                                [sym("u>="), sym("dobj"), sym("ns")],
                                                                [sym("u<"), sym("dobj"), sym("ne")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("din_o"),
                                                            sym("b1"),
                                                            [
                                                                sym("and"),
                                                                [sym("!="), sym("os"), 0],
                                                                [sym("u>="), sym("dobj"), sym("os")],
                                                                [sym("u<"), sym("dobj"), sym("oe")]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), sym("din_n"), sym("din_o")],
                                                        [
                                                            sym("let"),
                                                            [[sym("dhdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dobj")], 0]]],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), [sym("and"), sym("dhdr"), 1], 0],
                                                                [
                                                                    sym("progn"),
                                                                    [
                                                                        sym("store"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), [sym("+"), sym("cur_dst"), 16]],
                                                                        0,
                                                                        [sym("or"), [sym("-"), sym("dhdr"), 1], 1]
                                                                    ],
                                                                    [sym("break")]
                                                                ]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("ndst"), sym("i64"), [sym("call"), "rt_w1s_perm_alloc", 24]]],
                                                                [sym("memcpy"), [sym("i64->ptr"), sym("ndst")], [sym("i64->ptr"), sym("dobj")], 24],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dobj")], 0, [sym("or"), sym("ndst"), 1]],
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), sym("cur_dst"), 16]],
                                                                    0,
                                                                    [sym("or"), sym("ndst"), 1]
                                                                ],
                                                                [sym("set!"), sym("cur_dst"), sym("ndst")],
                                                                [sym("continue")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("fdv"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_w1s_freeze_val_rec", sym("dv"), [sym("+"), sym("depth"), 1]]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur_dst"), 16]], 0, sym("fdv")]
                                            ],
                                            [sym("break")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("=="), sym("sub"), 24],
                                        [sym("=="), sym("sub"), 40],
                                        [sym("=="), sym("sub"), 120],
                                        [sym("=="), sym("sub"), 152],
                                        [sym("=="), sym("sub"), 176],
                                        [sym("=="), sym("sub"), 200]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("fv1"),
                                                sym("i64"),
                                                [
                                                    sym("call"),
                                                    "rt_w1s_freeze_val_rec",
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), 8]], 0],
                                                    [sym("+"), sym("depth"), 1]
                                                ]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), 8]], 0, sym("fv1")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sub"), 168],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("fv2"),
                                                    sym("i64"),
                                                    [
                                                        sym("call"),
                                                        "rt_w1s_freeze_val_rec",
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), 16]], 0],
                                                        [sym("+"), sym("depth"), 1]
                                                    ]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), 16]], 0, sym("fv2")]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sub"), 32],
                                            [
                                                sym("let"),
                                                [[sym("off"), sym("i64"), 32]],
                                                [
                                                    sym("while"),
                                                    [sym("u<"), sym("off"), sym("totb")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("fv3"),
                                                                sym("i64"),
                                                                [
                                                                    sym("call"),
                                                                    "rt_w1s_freeze_val_rec",
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0],
                                                                    [sym("+"), sym("depth"), 1]
                                                                ]
                                                            ]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0, sym("fv3")]
                                                    ],
                                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("sub"), 104],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), 8]], 0]],
                                                        [sym("i"), sym("i64"), 0]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("<"), sym("i"), sym("n")],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [
                                                                    sym("ev"),
                                                                    sym("i64"),
                                                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), 16]], sym("i"), 8, 0]
                                                                ],
                                                                [
                                                                    sym("fev"),
                                                                    sym("i64"),
                                                                    [sym("call"), "rt_w1s_freeze_val_rec", sym("ev"), [sym("+"), sym("depth"), 1]]
                                                                ]
                                                            ],
                                                            [
                                                                sym("storex"),
                                                                sym("i64"),
                                                                [sym("i64->ptr"), [sym("+"), sym("dst"), 16]],
                                                                sym("i"),
                                                                8,
                                                                0,
                                                                sym("fev")
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("sub"), 232],
                                                    [
                                                        sym("let"),
                                                        [[sym("off"), sym("i64"), 16]],
                                                        [
                                                            sym("while"),
                                                            [sym("u<"), sym("off"), sym("totb")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("fv4"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w1s_freeze_val_rec",
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0],
                                                                            [sym("+"), sym("depth"), 1]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0, sym("fv4")]
                                                            ],
                                                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_freeze_val",
            [[sym("v"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("tailcall"), "rt_w1s_freeze_val_rec", sym("v"), 0]
        ],
        [
            sym("routine"),
            "rt_w1s_fwd_range",
            [[sym("s"), sym("i64")], [sym("e"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                    [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                    [sym("cur"), sym("i64"), sym("s")]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("cur"), sym("e")],
                    [
                        sym("let*"),
                        [
                            [sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("tg"), sym("i64"), [sym("and"), sym("v"), 7]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("tg"), 0], [sym("!="), sym("v"), 7]],
                            [
                                sym("let*"),
                                [
                                    [sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]],
                                    [
                                        sym("in_n"),
                                        sym("b1"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("ns"), 0],
                                            [sym("u>="), sym("obj"), sym("ns")],
                                            [sym("u<"), sym("obj"), sym("ne")]
                                        ]
                                    ],
                                    [
                                        sym("in_o"),
                                        sym("b1"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("os"), 0],
                                            [sym("u>="), sym("obj"), sym("os")],
                                            [sym("u<"), sym("obj"), sym("oe")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), sym("in_n"), sym("in_o")],
                                    [
                                        sym("let"),
                                        [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("cur")],
                                                0,
                                                [sym("or"), [sym("-"), sym("hdr"), 1], sym("tg")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fwd_all_roots",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("cur_fp"), sym("i64"), [sym("fp-get")]]
                ],
                [
                    sym("while"),
                    [sym("and"), [sym("!="), sym("cur_fp"), 0], [sym("=="), [sym("and"), sym("cur_fp"), 7], 0]],
                    [
                        sym("let"),
                        [
                            [
                                sym("nslots"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("nslots"), 0], [sym("<"), sym("nslots"), 65536]],
                            [
                                sym("call-void"),
                                "rt_w1s_fwd_range",
                                [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1], 8]],
                                [sym("-"), sym("cur_fp"), 8]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0]]
                ],
                [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("tc"), 232], [sym("+"), sym("tc"), 264]],
                [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("tc"), 65480], [sym("+"), sym("tc"), 65488]],
                [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("tc"), 69744], [sym("+"), sym("tc"), 69800]],
                [
                    sym("let"),
                    [
                        [
                            sym("jrs"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                        ],
                        [
                            sym("jre"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                        ],
                        [
                            sym("jrs2"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0]
                        ],
                        [
                            sym("jre2"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("jrs"), 0], [sym("u<"), sym("jrs"), sym("jre")]],
                        [sym("call-void"), "rt_w1s_fwd_range", sym("jrs"), sym("jre")]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("jrs2"), 0], [sym("u<"), sym("jrs2"), sym("jre2")]],
                        [sym("call-void"), "rt_w1s_fwd_range", sym("jrs2"), sym("jre2")]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("jnode"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("jnode"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cs"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554408]], 0]
                                    ],
                                    [
                                        sym("ce"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554416]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("u<"), sym("cs"), sym("ce")],
                                        [sym("!="), sym("cs"), sym("jrs")],
                                        [sym("!="), sym("cs"), sym("jrs2")]
                                    ],
                                    [sym("call-void"), "rt_w1s_fwd_range", sym("cs"), sym("ce")]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("jnode"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554424]], 0]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
                    [
                        sym("if"),
                        [sym(">"), sym("eargc"), 0],
                        [
                            sym("call-void"),
                            "rt_w1s_fwd_range",
                            [sym("+"), sym("tc"), 512],
                            [sym("+"), sym("tc"), [sym("+"), 512, [sym("*"), sym("eargc"), 8]]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("non-main")], 0],
                    [
                        sym("let"),
                        [
                            [sym("sr_s"), sym("i64"), [sym("sym-addr"), "rt_static_roots_start"]],
                            [sym("sr_e"), sym("i64"), [sym("sym-addr"), "rt_static_roots_end"]],
                            [sym("mg_s"), sym("i64"), [sym("sym-addr"), "xa_mut_globals_start"]],
                            [sym("mg_e"), sym("i64"), [sym("sym-addr"), "xa_mut_globals_end"]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("sr_s"), sym("sr_e")],
                            [sym("call-void"), "rt_w1s_fwd_range", sym("sr_s"), sym("sr_e")]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("mg_s"), sym("mg_e")],
                            [sym("call-void"), "rt_w1s_fwd_range", sym("mg_s"), sym("mg_e")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("rcnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                        [sym("rbuf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                        [sym("ri"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("rbuf"), 0], [sym(">"), sym("rcnt"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("ri"), sym("rcnt")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("slot_addr"),
                                        sym("i64"),
                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("slot_addr"), 1], 0],
                                    [sym("call-void"), "rt_w1s_fwd_obj", [sym("-"), sym("slot_addr"), 1]],
                                    [sym("call-void"), "rt_w1s_fwd_range", sym("slot_addr"), [sym("+"), sym("slot_addr"), 8]]
                                ]
                            ],
                            [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fwd_obj",
            [[sym("p"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]],
                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                    [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("hdr"), 1], 0], [sym("ret")]],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 8],
                    [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 8], [sym("+"), sym("p"), 24]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("sub"), 24],
                            [sym("=="), sym("sub"), 40],
                            [sym("=="), sym("sub"), 120],
                            [sym("=="), sym("sub"), 152],
                            [sym("=="), sym("sub"), 176],
                            [sym("=="), sym("sub"), 200]
                        ],
                        [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 8], [sym("+"), sym("p"), 16]],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 32],
                            [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 32], [sym("+"), sym("p"), sym("totb")]],
                            [
                                sym("if"),
                                [sym("=="), sym("sub"), 104],
                                [
                                    sym("call-void"),
                                    "rt_w1s_fwd_range",
                                    [sym("+"), sym("p"), 16],
                                    [
                                        sym("+"),
                                        sym("p"),
                                        [sym("+"), 16, [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8], 3]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 168],
                                    [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 16], [sym("+"), sym("p"), 24]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sub"), 232],
                                        [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 16], [sym("+"), sym("p"), sym("totb")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_freeze_const_globals",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [sym("cur"), sym("i64"), [sym("sym-addr"), "xa_const_globals_start"]],
                    [sym("end"), sym("i64"), [sym("sym-addr"), "xa_const_globals_end"]]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("cur"), sym("end")],
                    [
                        sym("let"),
                        [[sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("v"), 7], 0], [sym("!="), sym("v"), 7]],
                            [
                                sym("let"),
                                [[sym("fv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("v")]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("fv")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tv_addr"), sym("i64"), [sym("sym-addr"), "rt_val_t"]],
                        [sym("tv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tv_addr")], 0]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("tv"), 0], [sym("!="), sym("tv"), 7]],
                        [
                            sym("let"),
                            [[sym("ftv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("tv")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tv_addr")], 0, sym("ftv")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1s_fwd_all_roots"],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                        [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                        [sym("has_heap_sym"), sym("i64"), 0],
                        [sym("prev_addr"), sym("i64"), [sym("+"), sym("tc"), 104]],
                        [sym("sym_cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("sym_cur"), 0],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("nxt"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sym_cur"), 24]], 0]
                                ],
                                [
                                    sym("in_col"),
                                    sym("b1"),
                                    [
                                        sym("or"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("ns"), 0],
                                            [sym("u>="), sym("sym_cur"), sym("ns")],
                                            [sym("u<"), sym("sym_cur"), sym("ne")]
                                        ],
                                        [
                                            sym("and"),
                                            [sym("!="), sym("os"), 0],
                                            [sym("u>="), sym("sym_cur"), sym("os")],
                                            [sym("u<"), sym("sym_cur"), sym("oe")]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                sym("in_col"),
                                [
                                    sym("let"),
                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_cur")], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                        [
                                            sym("let"),
                                            [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1]]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0, sym("moved")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24]], 0, sym("nxt")],
                                            [sym("set!"), sym("prev_addr"), [sym("+"), sym("moved"), 24]]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("has_heap_sym"), 1],
                                            [sym("set!"), sym("prev_addr"), [sym("+"), sym("sym_cur"), 24]]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("prev_addr"), [sym("+"), sym("sym_cur"), 24]]
                            ],
                            [sym("set!"), sym("sym_cur"), sym("nxt")]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("bkts"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                                ],
                                [sym("bkt"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("bkt"), 16384],
                                [
                                    sym("let*"),
                                    [
                                        [sym("pa"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]]],
                                        [sym("sc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0]]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("sc"), 0],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("snxt"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 24]], 0]
                                                ],
                                                [
                                                    sym("in_col"),
                                                    sym("b1"),
                                                    [
                                                        sym("or"),
                                                        [
                                                            sym("and"),
                                                            [sym("!="), sym("ns"), 0],
                                                            [sym("u>="), sym("sc"), sym("ns")],
                                                            [sym("u<"), sym("sc"), sym("ne")]
                                                        ],
                                                        [
                                                            sym("and"),
                                                            [sym("!="), sym("os"), 0],
                                                            [sym("u>="), sym("sc"), sym("os")],
                                                            [sym("u<"), sym("sc"), sym("oe")]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                sym("in_col"),
                                                [
                                                    sym("let"),
                                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0]]],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                                        [
                                                            sym("let"),
                                                            [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1]]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("moved")],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24]], 0, sym("snxt")],
                                                            [sym("set!"), sym("pa"), [sym("+"), sym("moved"), 24]]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("set!"), sym("has_heap_sym"), 1],
                                                            [sym("set!"), sym("pa"), [sym("+"), sym("sc"), 24]]
                                                        ]
                                                    ]
                                                ],
                                                [sym("set!"), sym("pa"), [sym("+"), sym("sc"), 24]]
                                            ],
                                            [sym("set!"), sym("sc"), sym("snxt")]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("bkt"), [sym("+"), sym("bkt"), 1]]
                            ],
                            [sym("if"), [sym("=="), sym("has_heap_sym"), 0], [sym("tc-store"), sym("weak-sym-dirty"), 0]]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0, 1]
            ]
        ],
        [
            sym("routine"),
            "rt_sigaction_ign_pipe",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sa"), sym("ptr"), [sym("alloca"), 32]]],
                [sym("memset"), sym("sa"), 0, 32],
                [sym("store"), sym("i64"), sym("sa"), 0, 1],
                [sym("sys-void"), sym("rt_sigaction"), 13, [sym("ptr->i64"), sym("sa")], 0, 8]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_sig_dfl_child",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sa"), sym("ptr"), [sym("alloca"), 32]]],
                [sym("memset"), sym("sa"), 0, 32],
                [sym("sys-void"), sym("rt_sigaction"), 13, [sym("ptr->i64"), sym("sa")], 0, 8],
                [sym("sys-void"), sym("rt_sigaction"), 25, [sym("ptr->i64"), sym("sa")], 0, 8]
            ]
        ],
        [
            sym("routine"),
            "rt_init_main_stk",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("rlim"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("rc"), sym("i64"), [sym("sys"), sym("getrlimit"), 3, [sym("ptr->i64"), sym("rlim")]]]
                ],
                [sym("if"), [sym("!="), sym("rc"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [sym("slim0"), sym("i64"), [sym("load"), sym("i64"), sym("rlim"), 0]],
                        [
                            sym("slim"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), sym("slim0"), 1073741824], 1073741824, sym("slim0")]
                        ],
                        [
                            sym("envp"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("envp")], 0], 0],
                        [sym("set!"), sym("envp"), [sym("+"), sym("envp"), 8]]
                    ],
                    [sym("set!"), sym("envp"), [sym("+"), sym("envp"), 8]],
                    [
                        sym("let"),
                        [[sym("execfn"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let"),
                                [
                                    [sym("atype"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("envp")], 0]],
                                    [sym("aval"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("envp")], 8]]
                                ],
                                [sym("set!"), sym("envp"), [sym("+"), sym("envp"), 16]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("atype"), 31],
                                    [sym("progn"), [sym("set!"), sym("execfn"), sym("aval")], [sym("break")]]
                                ],
                                [sym("if"), [sym("=="), sym("atype"), 0], [sym("break")]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("top"), sym("i64"), 0]],
                            [
                                sym("if"),
                                [sym("!="), sym("execfn"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("let"),
                                        [[sym("p"), sym("i64"), sym("execfn")]],
                                        [
                                            sym("while"),
                                            [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]], 0],
                                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                                        ],
                                        [sym("set!"), sym("top"), [sym("+"), sym("p"), 1]]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("top"),
                                    [
                                        sym("+"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0],
                                        [sym("+"), [sym("shr"), sym("slim"), 2], 16384]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("top"), [sym("and"), [sym("+"), sym("top"), 4103], -4096]],
                            [
                                sym("let*"),
                                [
                                    [sym("bot"), sym("i64"), [sym("-"), sym("top"), sym("slim")]],
                                    [
                                        sym("rsv"),
                                        sym("i64"),
                                        [sym("if"), [sym("u<"), sym("slim"), 1048576], [sym("shr"), sym("slim"), 2], 262144]
                                    ],
                                    [sym("lim"), sym("i64"), [sym("+"), sym("bot"), sym("rsv")]],
                                    [
                                        sym("argv0"),
                                        sym("i64"),
                                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0], 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<"), sym("lim"), sym("argv0")],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]], 0, sym("lim")],
                                        [sym("tc-store"), sym("stack-limit"), sym("lim")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_cli_args",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_user_cli_list"]], 0]]
        ],
        [
            sym("routine"),
            "rt_b_sys_argv",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [
                sym("let*"),
                [
                    [
                        sym("argc"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0]
                    ],
                    [
                        sym("argv_base"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0]
                    ],
                    [sym("i"), sym("i64"), [sym("-"), sym("argc"), 1]],
                    [sym("acc"), sym("val"), [None]]
                ],
                [
                    sym("while"),
                    [sym(">="), sym("i"), 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("cstr"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv_base")], sym("i"), 8, 0]
                            ],
                            [sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("cstr")]]
                        ],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_time_ns",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [
                sym("let*"),
                [
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1, [sym("ptr->i64"), sym("ts")]]],
                    [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 0]],
                    [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 8]],
                    [sym("tot"), sym("i64"), [sym("+"), [sym("*"), sym("sec"), 1000000000], sym("nsec")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">="), sym("tot"), 0],
                        [sym("=="), [sym("sar"), [sym("shl"), sym("tot"), 3], 3], sym("tot")]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("tot"), 3]]]
                ],
                [sym("ret"), [sym("call-rt"), "rt_u64_to_val", sym("tot")]]
            ]
        ]
    ]

# Returns Wave 1 System capability-checked file I/O, mmap-file, ELF chunk output,
# filesystem syscalls (stat/mkdir/rename/unlink/readdir), and path-restricted sys-exec routines.
def xa_air_rt_w1s_os_io_routines():
    return [
        [
            sym("routine"),
            "rt_w1s_io_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_io"]]
        ],
        [
            sym("routine"),
            "rt_w1s_chk_cap",
            [[sym("need"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("need"), 0],
                        [sym("!="), [sym("and"), [sym("tc-load"), sym("caps-mask")], sym("need")], sym("need")]
                    ],
                    [sym("call-void"), "rt_sb_cap_err"]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_sb_tick",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_sandbox_tick"]
        ],
        [
            sym("routine"),
            "rt_w1s_str_check_no_nul",
            [[sym("s"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("obj"), 16]], sym("i")]
                                ],
                                0
                            ],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_str_alloc_large",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("nbytes"), 0], [sym("u>"), sym("nbytes"), 536870888]],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
            ],
            [sym("if"), [sym("=="), sym("nbytes"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
            [
                sym("let*"),
                [
                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("nbytes"), 24], -8]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("nbytes")],
                [sym("store"), sym("i8"), sym("pp"), [sym("+"), 16, sym("nbytes")], [sym("trunc"), sym("i8"), 0]],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_str_from_buf",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
            [
                sym("let"),
                [
                    [
                        sym("out"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("u>"), sym("n"), 67108864],
                            [sym("call"), "rt_w1s_str_alloc_large", sym("n")],
                            [sym("call"), "rt_str_alloc", sym("n")]
                        ]
                    ]
                ],
                [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                    [sym("i64->ptr"), sym("buf")],
                    sym("n")
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_str_from_cstr",
            [[sym("p"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("n"), sym("i64"), 0]],
                [
                    sym("while"),
                    [
                        sym("!="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("n")]],
                        0
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [sym("tailcall"), "rt_w1s_str_from_buf", sym("p"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_write_all_chk",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("off"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("n")],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sys"),
                                    sym("write"),
                                    sym("fd"),
                                    [sym("+"), sym("buf"), sym("off")],
                                    [sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [sym("if"), [sym("<="), sym("rc"), 0], [sym("ret"), -1]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_mmap_anon",
            [[sym("nbytes"), sym("i64")], [sym("noreserve"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("flags"), sym("i64"), [sym("if"), [sym("!="), sym("noreserve"), 0], 16418, 34]],
                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, sym("flags"), -1, 0]]
                ],
                [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), -1]],
                [sym("ret"), sym("m")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_grow_buf",
            [
                [sym("old_p"), sym("i64")],
                [sym("used"), sym("i64")],
                [sym("cap"), sym("i64")],
                [sym("other_cap"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1]]],
                [sym("if"), [sym("<="), sym("ncap"), 0], [sym("ret"), -1]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let*"),
                        [
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [
                                sym("used_sb"),
                                sym("i64"),
                                [
                                    sym("-"),
                                    [sym("hp-get")],
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                ]
                            ],
                            [
                                sym("mlft"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                            ]
                        ],
                        [sym("if"), [sym("u>"), sym("used_sb"), sym("mlft")], [sym("ret"), -2]],
                        [
                            sym("let"),
                            [[sym("rem"), sym("i64"), [sym("-"), sym("mlft"), sym("used_sb")]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("u>"), sym("ncap"), sym("rem")],
                                    [sym("u>"), sym("other_cap"), sym("rem")],
                                    [sym("u>"), [sym("+"), sym("ncap"), sym("other_cap")], sym("rem")]
                                ],
                                [sym("ret"), -2]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("nbuf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                    [sym("if"), [sym("<="), sym("nbuf"), 0], [sym("ret"), -1]],
                    [
                        sym("if"),
                        [sym(">"), sym("used"), 0],
                        [sym("memcpy"), [sym("i64->ptr"), sym("nbuf")], [sym("i64->ptr"), sym("old_p")], sym("used")]
                    ],
                    [sym("sys-void"), sym("munmap"), sym("old_p"), sym("cap")],
                    [sym("ret"), sym("nbuf")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_read_stream",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                    0,
                    [sym("+"), sym("fd"), 1]
                ],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 67112960, 1]]],
                    [
                        sym("if"),
                        [sym("<="), sym("m"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_w1s_io_err"],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("m")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 67112960],
                    [
                        sym("let"),
                        [[sym("off"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let*"),
                                [
                                    [sym("rem"), sym("i64"), [sym("-"), 67108865, sym("off")]],
                                    [sym("chunk"), sym("i64"), [sym("if"), [sym(">"), sym("rem"), 65536], 65536, sym("rem")]],
                                    [
                                        sym("rc"),
                                        sym("i64"),
                                        [sym("sys"), sym("read"), sym("fd"), [sym("+"), sym("m"), sym("off")], sym("chunk")]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("rc"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                        [sym("sys-void"), sym("munmap"), sym("m"), 67112960],
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("call-void"), "rt_w1s_io_err"],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("off"), 67108864],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                        [sym("sys-void"), sym("munmap"), sym("m"), 67112960],
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rf_toolarge"]],
                                        [sym("ret"), [None]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [
                            sym("let"),
                            [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("m"), sym("off")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                            [sym("sys-void"), sym("munmap"), sym("m"), 67112960],
                            [sym("ret"), sym("s")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_stat_at",
            [
                [sym("dirfd"), sym("i64")],
                [sym("cpath"), sym("i64")],
                [sym("stx_flags"), sym("i64")],
                [sym("fstat_flags"), sym("i64")],
                [sym("out"), sym("ptr")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("buf"), sym("ptr"), [sym("alloca"), 256]]],
                [sym("memset"), sym("buf"), 0, 256],
                [
                    sym("let"),
                    [
                        [
                            sym("rc"),
                            sym("i64"),
                            [
                                sym("sys"),
                                sym("statx"),
                                sym("dirfd"),
                                sym("cpath"),
                                sym("stx_flags"),
                                2047,
                                [sym("ptr->i64"), sym("buf")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("rc"), 0],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                0,
                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("buf"), 28]], 65535]
                            ],
                            [sym("store"), sym("i64"), sym("out"), 8, [sym("load"), sym("i64"), sym("buf"), 40]],
                            [sym("store"), sym("i64"), sym("out"), 16, [sym("load"), sym("i64"), sym("buf"), 112]],
                            [sym("store"), sym("i64"), sym("out"), 24, [sym("load"), sym("i64"), sym("buf"), 32]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("out"),
                                32,
                                [
                                    sym("or"),
                                    [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 136]], 32],
                                    [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 140]], 4294967295]
                                ]
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("rc"), -38], [sym("=="), sym("rc"), -1]],
                        [
                            sym("progn"),
                            [sym("memset"), sym("buf"), 0, 256],
                            [
                                sym("set!"),
                                sym("rc"),
                                [
                                    sym("sys"),
                                    sym("newfstatat"),
                                    sym("dirfd"),
                                    sym("cpath"),
                                    [sym("ptr->i64"), sym("buf")],
                                    sym("fstat_flags")
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("st_dev"), sym("i64"), [sym("load"), sym("i64"), sym("buf"), 0]],
                                        [
                                            sym("maj"),
                                            sym("i64"),
                                            [
                                                sym("or"),
                                                [sym("and"), [sym("shr"), sym("st_dev"), 8], 4095],
                                                [sym("and"), [sym("shr"), sym("st_dev"), 32], 4294963200]
                                            ]
                                        ],
                                        [
                                            sym("min"),
                                            sym("i64"),
                                            [
                                                sym("or"),
                                                [sym("and"), sym("st_dev"), 255],
                                                [sym("and"), [sym("shr"), sym("st_dev"), 12], 4294967040]
                                            ]
                                        ],
                                        [
                                            sym("mode"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("arch-id")], 0],
                                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 24]], 4294967295],
                                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 16]], 4294967295]
                                            ]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), sym("out"), 0, sym("mode")],
                                    [sym("store"), sym("i64"), sym("out"), 8, [sym("load"), sym("i64"), sym("buf"), 48]],
                                    [sym("store"), sym("i64"), sym("out"), 16, [sym("load"), sym("i64"), sym("buf"), 88]],
                                    [sym("store"), sym("i64"), sym("out"), 24, [sym("load"), sym("i64"), sym("buf"), 8]],
                                    [sym("store"), sym("i64"), sym("out"), 32, [sym("or"), [sym("shl"), sym("maj"), 32], sym("min")]],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("rc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_stat_fd",
            [[sym("fd"), sym("i64")], [sym("out"), sym("ptr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("emp_c"),
                        sym("i64"),
                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_empty"]], 2], 16]
                    ]
                ],
                [sym("tailcall"), "rt_w1s_stat_at", sym("fd"), sym("emp_c"), 4096, 4096, sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_stat_path",
            [[sym("cpath"), sym("i64")], [sym("nofollow"), sym("i64")], [sym("out"), sym("ptr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("stx_fl"), sym("i64"), [sym("if"), [sym("!="), sym("nofollow"), 0], 2304, 2048]],
                    [sym("fstat_fl"), sym("i64"), [sym("if"), [sym("!="), sym("nofollow"), 0], 256, 0]]
                ],
                [sym("tailcall"), "rt_w1s_stat_at", -100, sym("cpath"), sym("stx_fl"), sym("fstat_fl"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_read_file",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                    [sym("oflags"), sym("i64"), [sym("+"), 524288, [sym("if"), [sym("=="), sym("sb"), 2], 2048, 0]]],
                    [
                        sym("fd"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("openat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("fd"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                        [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                        [
                            sym("mode"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                        ],
                        [
                            sym("fsize"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 8]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("src"), 0], [sym("=="), [sym("and"), sym("mode"), 61440], 16384]],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_w1s_io_err"],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("mode"), 61440], 32768],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("=="), sym("sb"), 2],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1s_read_stream", sym("fd")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("fsize"), 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("=="), sym("sb"), 2],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [sym("data"), "rt_d_empty"]]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1s_read_stream", sym("fd")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("fsize"), 268435456],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_w1s_io_err"],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sb"), 2],
                        [
                            sym("let*"),
                            [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("fsize"), 24], -8]],
                                [
                                    sym("used_sb"),
                                    sym("i64"),
                                    [
                                        sym("-"),
                                        [sym("hp-get")],
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                    ]
                                ],
                                [
                                    sym("mlft"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("u>"), sym("used_sb"), sym("mlft")],
                                    [sym("u>"), sym("totb"), [sym("-"), sym("mlft"), sym("used_sb")]]
                                ],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                    [sym("ret"), [None]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                            0,
                            [sym("+"), sym("fd"), 1]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("fsize")]],
                                [sym("off"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("off"), sym("fsize")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("buf"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16, sym("off")]],
                                        [
                                            sym("rc"),
                                            sym("i64"),
                                            [sym("sys"), sym("read"), sym("fd"), sym("buf"), [sym("-"), sym("fsize"), sym("off")]]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("rc"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("call-void"), "rt_w1s_io_err"],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8, sym("off")],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                    sym("off"),
                                    [sym("trunc"), sym("i8"), 0]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_write_file",
            [[sym("path"), sym("val")], [sym("content"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("content")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                    [sym("oflags"), sym("i64"), [sym("+"), 524865, [sym("if"), [sym("=="), sym("sb"), 2], 2048, 0]]],
                    [
                        sym("fd"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("openat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            420
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("fd"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [
                        sym("let*"),
                        [
                            [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                            [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                            [
                                sym("mode"),
                                sym("i64"),
                                [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("mode"), 61440], 32768]],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("close"), sym("fd")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                        [
                            sym("wrc"),
                            sym("i64"),
                            [sym("call"), "rt_w1s_write_all_chk", sym("fd"), [sym("+"), sym("co"), 16], sym("slen")]
                        ]
                    ],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [
                        sym("if"),
                        [sym("<"), sym("wrc"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [sym("ret"), [sym("true")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_append_file",
            [[sym("path"), sym("val")], [sym("content"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("content")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                    [sym("base_flags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 656449, 558145]],
                    [
                        sym("oflags"),
                        sym("i64"),
                        [sym("+"), sym("base_flags"), [sym("if"), [sym("=="), sym("sb"), 2], 2048, 0]]
                    ],
                    [
                        sym("fd"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("openat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            420
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("fd"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [
                        sym("let*"),
                        [
                            [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                            [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                            [
                                sym("mode"),
                                sym("i64"),
                                [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("mode"), 61440], 32768]],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("close"), sym("fd")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                        [
                            sym("wrc"),
                            sym("i64"),
                            [sym("call"), "rt_w1s_write_all_chk", sym("fd"), [sym("+"), sym("co"), 16], sym("slen")]
                        ]
                    ],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [
                        sym("if"),
                        [sym("<"), sym("wrc"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [sym("ret"), [sym("true")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_mmap_file",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_sb_mmap"]],
                    [sym("ret"), [None]]
                ]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let"),
                [
                    [
                        sym("fd"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("openat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            526336,
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("fd"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                        [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                        [
                            sym("mode"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                        ],
                        [
                            sym("fsize"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 8]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("src"), 0],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_w1s_io_err"],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("mode"), 61440], 32768],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_mmf_notreg"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("fsize"), 536870888],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_w1s_io_err"],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("fsize"), 0], [sym("tailcall"), "rt_w1s_read_stream", sym("fd")]],
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                            0,
                            [sym("+"), sym("fd"), 1]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("fsize")]],
                                [sym("off"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("off"), sym("fsize")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("buf"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16, sym("off")]],
                                        [
                                            sym("rc"),
                                            sym("i64"),
                                            [sym("sys"), sym("read"), sym("fd"), sym("buf"), [sym("-"), sym("fsize"), sym("off")]]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("rc"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("call-void"), "rt_w1s_io_err"],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8, sym("off")],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                    sym("off"),
                                    [sym("trunc"), sym("i8"), 0]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_rl_lookahead",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [[sym("bp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]], [sym("seen_cr"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("bp"), 1]]],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), 0],
                            [sym("ret"), [sym("if"), [sym("!="), sym("seen_cr"), 0], 2, 1]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), 4]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("b"), 10],
                                [sym("ret"), [sym("if"), [sym("!="), sym("seen_cr"), 0], 2, 1]]
                            ],
                            [sym("if"), [sym("or"), [sym("!="), sym("b"), 13], [sym("!="), sym("seen_cr"), 0]], [sym("ret"), 3]],
                            [sym("set!"), sym("seen_cr"), 1]
                        ]
                    ]
                ],
                [sym("ret"), 3]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_rl_poison",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            None,
            [sym("call-void"), "rt_w1s_proc_lock"],
            [
                sym("if"),
                [sym("=="), sym("ctx"), 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_rl_stdin_poison"]], 0, 1],
                [
                    sym("let"),
                    [
                        [
                            sym("sp"),
                            sym("ptr"),
                            [
                                sym("i64->ptr"),
                                [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("ctx"), 63], 5]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0], sym("ctx")],
                        [
                            sym("let"),
                            [[sym("ofd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24]]],
                            [
                                sym("if"),
                                [sym(">="), sym("ofd"), 0],
                                [sym("store"), sym("i64"), sym("sp"), 24, [sym("or"), sym("ofd"), 4294967296]]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("call-void"), "rt_w1s_proc_unlock"]
        ],
        [
            sym("routine"),
            "rt_w1s_fd_read_line",
            [[sym("fd"), sym("i64")], [sym("ctx"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("ctx"), 0],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_rl_stdin_poison"]], 0],
                            0
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rl_toolarge"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let*"),
                        [
                            [
                                sym("used_sb"),
                                sym("i64"),
                                [
                                    sym("-"),
                                    [sym("hp-get")],
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                ]
                            ],
                            [
                                sym("mlft"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("used_sb"), sym("mlft")],
                                [sym("u>"), 65536, [sym("-"), sym("mlft"), sym("used_sb")]]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), [None]]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]]],
                    [
                        sym("if"),
                        [sym("<="), sym("buf"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("cap"), sym("i64"), 65536],
                            [sym("n"), sym("i64"), 0],
                            [sym("got"), sym("i64"), 0],
                            [sym("lim"), sym("i64"), 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("buf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, sym("cap")],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("if"),
                                [sym("=="), sym("n"), sym("cap")],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("cap"), 16777216],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("lim"), [sym("call"), "rt_w1s_rl_lookahead", sym("fd")]],
                                            [sym("break")]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("used_sb"),
                                                        sym("i64"),
                                                        [
                                                            sym("-"),
                                                            [sym("hp-get")],
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                                        ]
                                                    ],
                                                    [
                                                        sym("mlft"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("u>"), sym("used_sb"), sym("mlft")],
                                                        [sym("u>"), [sym("+"), sym("cap"), sym("ncap")], [sym("-"), sym("mlft"), sym("used_sb")]]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                        [sym("call-void"), "rt_sandbox_mem_err"],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("nbuf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                                            [
                                                sym("if"),
                                                [sym("<="), sym("nbuf"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                    [sym("call-void"), "rt_w1s_io_err"],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("memcpy"), [sym("i64->ptr"), sym("nbuf")], [sym("i64->ptr"), sym("buf")], sym("n")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("nbuf")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, sym("ncap")],
                                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                            [sym("set!"), sym("buf"), sym("nbuf")],
                                            [sym("set!"), sym("cap"), sym("ncap")]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), [sym("+"), sym("buf"), sym("n")], 1]]],
                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                                [sym("if"), [sym("<"), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("got"), 0], [sym("break")]]],
                                [sym("set!"), sym("got"), 1],
                                [
                                    sym("if"),
                                    [
                                        sym("=="),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("n")]],
                                        10
                                    ],
                                    [sym("break")]
                                ],
                                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("lim"), 3],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                [sym("call-void"), "rt_w1s_rl_poison", sym("ctx")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rl_toolarge"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("lim"), 4], [sym("set!"), sym("got"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("got"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("lim"), 2],
                                [
                                    sym("and"),
                                    [sym(">"), sym("n"), 0],
                                    [
                                        sym("=="),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("n"), 1]]
                                        ],
                                        13
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("n"), [sym("-"), sym("n"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("n"), 0], [sym("=="), [sym("tc-load"), sym("sandbox")], 2]],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("used_sb"),
                                        sym("i64"),
                                        [
                                            sym("-"),
                                            [sym("hp-get")],
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                        ]
                                    ],
                                    [
                                        sym("mlft"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("used_sb"), sym("mlft")],
                                        [
                                            sym("u>"),
                                            [sym("+"), sym("cap"), [sym("and"), [sym("+"), sym("n"), 24], -8]],
                                            [sym("-"), sym("mlft"), sym("used_sb")]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        [sym("call-void"), "rt_sandbox_mem_err"],
                                        [sym("ret"), [None]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            [sym("ret"), sym("s")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_read_line",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [sym("tailcall"), "rt_w1s_fd_read_line", 0, 0]
        ],
        [
            sym("routine"),
            "rt_w1s_unpack_chunks",
            [[sym("dst_start"), sym("i64")], [sym("chunks"), sym("val")], [sym("dst_end"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("p"), sym("i64"), sym("dst_start")],
                    [sym("cur"), sym("i64"), [sym("val->i64"), sym("chunks")]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), sym("cur"), 7], 1],
                    [
                        sym("let"),
                        [[sym("el"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]]],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("el"), 7], 0],
                            [
                                sym("let"),
                                [[sym("v"), sym("i64"), [sym("sar"), sym("el"), 3]]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("v"), 0],
                                    [
                                        sym("let"),
                                        [[sym("zc"), sym("i64"), [sym("-"), 0, sym("v")]]],
                                        [sym("if"), [sym("u>"), sym("zc"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1]],
                                        [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("zc")]]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("cnt"), sym("i64"), [sym("shr"), sym("v"), 56]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("u>"), sym("cnt"), 7],
                                                [sym("u>"), sym("cnt"), [sym("-"), sym("dst_end"), sym("p")]]
                                            ],
                                            [sym("ret"), -1]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("k"), sym("i64"), 0], [sym("val_u"), sym("i64"), [sym("shr"), [sym("shl"), sym("v"), 8], 8]]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("k"), sym("cnt")],
                                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("p")], 0, [sym("trunc"), sym("i8"), sym("val_u")]],
                                                [sym("set!"), sym("val_u"), [sym("shr"), sym("val_u"), 8]],
                                                [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("el"), 7], 2],
                                [
                                    sym("let*"),
                                    [
                                        [sym("sobj"), sym("i64"), [sym("-"), sym("el"), 2]],
                                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sobj")], 8]]
                                    ],
                                    [sym("if"), [sym("u>"), sym("slen"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1]],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("slen"), 0],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), sym("p")],
                                            [sym("i64->ptr"), [sym("+"), sym("sobj"), 16]],
                                            sym("slen")
                                        ]
                                    ],
                                    [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("slen")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), sym("el"), 7], 5],
                                    [
                                        sym("let"),
                                        [[sym("vobj"), sym("i64"), [sym("-"), sym("el"), 5]]],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 0], 248], 104],
                                            [sym("ret"), -1]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 8], 2],
                                            [sym("ret"), -1]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("pv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 16]],
                                                [sym("rv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 24]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("!="), [sym("and"), sym("pv"), 7], 5], [sym("!="), [sym("and"), sym("rv"), 7], 5]],
                                                [sym("ret"), -1]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("pobj"), sym("i64"), [sym("-"), sym("pv"), 5]],
                                                    [sym("robj"), sym("i64"), [sym("-"), sym("rv"), 5]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pobj")], 0], 248], 136],
                                                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("robj")], 0], 248], 136]
                                                    ],
                                                    [sym("ret"), -1]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pobj")], 8]],
                                                        [sym("rlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("robj")], 8]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("<"), sym("plen"), 0],
                                                            [sym("<"), sym("rlen"), 0],
                                                            [sym("!="), [sym("and"), sym("rlen"), 1], 0],
                                                            [sym("u>"), sym("plen"), 67108864],
                                                            [sym("u>"), sym("rlen"), 67108864]
                                                        ],
                                                        [sym("ret"), -1]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [[sym("pi"), sym("i64"), 0], [sym("ri"), sym("i64"), 0]],
                                                        [
                                                            sym("while"),
                                                            [sym("<"), sym("pi"), sym("plen")],
                                                            [
                                                                sym("let"),
                                                                [[sym("v"), sym("i64"), 0]],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("<"), sym("ri"), sym("rlen")],
                                                                        [sym("=="), sym("pi"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("robj")], sym("ri"), 8, 16]]
                                                                    ],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("set!"),
                                                                            sym("v"),
                                                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("robj")], [sym("+"), sym("ri"), 1], 8, 16]
                                                                        ],
                                                                        [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 2]]
                                                                    ],
                                                                    [
                                                                        sym("set!"),
                                                                        sym("v"),
                                                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pobj")], sym("pi"), 8, 16]
                                                                    ]
                                                                ],
                                                                [sym("set!"), sym("pi"), [sym("+"), sym("pi"), 1]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), sym("v"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("zc"), sym("i64"), [sym("-"), 0, sym("v")]]],
                                                                        [sym("if"), [sym("u>"), sym("zc"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1]],
                                                                        [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("zc")]]
                                                                    ],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("cnt"), sym("i64"), [sym("shr"), sym("v"), 56]]],
                                                                        [
                                                                            sym("if"),
                                                                            [
                                                                                sym("or"),
                                                                                [sym("u>"), sym("cnt"), 7],
                                                                                [sym("u>"), sym("cnt"), [sym("-"), sym("dst_end"), sym("p")]]
                                                                            ],
                                                                            [sym("ret"), -1]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("val_u"),
                                                                                    sym("i64"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("=="), sym("cnt"), 0],
                                                                                        0,
                                                                                        [sym("and"), sym("v"), [sym("-"), [sym("shl"), 1, [sym("shl"), sym("cnt"), 3]], 1]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym(">="), [sym("-"), sym("dst_end"), sym("p")], 8],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, sym("val_u")],
                                                                                    [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("cnt")]]
                                                                                ],
                                                                                [
                                                                                    sym("let"),
                                                                                    [[sym("k"), sym("i64"), 0]],
                                                                                    [
                                                                                        sym("while"),
                                                                                        [sym("<"), sym("k"), sym("cnt")],
                                                                                        [sym("store"), sym("i8"), [sym("i64->ptr"), sym("p")], 0, [sym("trunc"), sym("i8"), sym("val_u")]],
                                                                                        [sym("set!"), sym("val_u"), [sym("shr"), sym("val_u"), 8]],
                                                                                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]],
                                                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                                    ]
                                                                                ]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [sym("if"), [sym("!="), sym("ri"), sym("rlen")], [sym("ret"), -1]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("ret"), -1]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("if"), [sym("!="), sym("cur"), 7], [sym("ret"), -1]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_b_write_elf_raw",
            [[sym("path"), sym("val")], [sym("chunks"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("chunks")], 7], 1],
                [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("chunks")], 1]],
                    [sym("hdr_w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                    [sym("tail"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("co")], 16]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hdr_w"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("tsz"), sym("i64"), [sym("sar"), sym("hdr_w"), 3]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("tsz"), 0], [sym("u>"), sym("tsz"), 268435456]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("msz"), sym("i64"), [sym("+"), sym("tsz"), 4096]],
                            [sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("msz"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("<="), sym("buf"), 0],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("call"), "rt_w1s_unpack_chunks", sym("buf"), sym("tail"), [sym("+"), sym("buf"), sym("tsz")]],
                                0
                            ],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                                [sym("oflags"), sym("i64"), [sym("+"), 524865, [sym("if"), [sym("=="), sym("sb"), 2], 2048, 0]]],
                                [
                                    sym("fd"),
                                    sym("i64"),
                                    [
                                        sym("sys"),
                                        sym("openat"),
                                        -100,
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                                        sym("oflags"),
                                        493
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("sb"), 2],
                                [
                                    sym("let*"),
                                    [
                                        [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                                        [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                                        [
                                            sym("mode"),
                                            sym("i64"),
                                            [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("mode"), 61440], 32768]],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                            [sym("call-void"), "rt_w1s_io_err"],
                                            [sym("ret"), [None]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("wrc"), sym("i64"), [sym("call"), "rt_w1s_write_all_chk", sym("fd"), sym("buf"), sym("tsz")]]],
                                [sym("if"), [sym("=="), sym("wrc"), 0], [sym("sys-void"), sym("fchmod"), sym("fd"), 493]],
                                [sym("sys-void"), sym("close"), sym("fd")],
                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                                [
                                    sym("if"),
                                    [sym("<"), sym("wrc"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [sym("ret"), [sym("true")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_stat",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                    [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]],
                    [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_path", sym("cpath"), 0, sym("st")]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("rc"), -2], [sym("=="), sym("rc"), -20], [sym("=="), sym("rc"), -36]],
                        [sym("ret"), [None]],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                        [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]],
                        [sym("mtime"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16]],
                        [
                            sym("dir_v"),
                            sym("val"),
                            [sym("if"), [sym("=="), [sym("and"), sym("mode"), 61440], 16384], [sym("true")], [None]]
                        ],
                        [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("dir_v"), [None]]],
                        [
                            sym("l2"),
                            sym("val"),
                            [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("mode"), 3]], sym("l1")]
                        ],
                        [sym("mt_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("mtime")]],
                        [sym("l3"), sym("val"), [sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                        [sym("sz_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("fsize")]]
                    ],
                    [sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_lstat",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                    [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]],
                    [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_path", sym("cpath"), 1, sym("st")]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("rc"), -2], [sym("=="), sym("rc"), -20], [sym("=="), sym("rc"), -36]],
                        [sym("ret"), [None]],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                        [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]],
                        [sym("mtime"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16]],
                        [
                            sym("dir_v"),
                            sym("val"),
                            [sym("if"), [sym("=="), [sym("and"), sym("mode"), 61440], 16384], [sym("true")], [None]]
                        ],
                        [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("dir_v"), [None]]],
                        [
                            sym("l2"),
                            sym("val"),
                            [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("mode"), 3]], sym("l1")]
                        ],
                        [sym("mt_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("mtime")]],
                        [sym("l3"), sym("val"), [sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                        [sym("sz_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("fsize")]]
                    ],
                    [sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_readlink",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 4096]],
                    [sym("buf_i"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
                    [
                        sym("rc"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("readlinkat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            sym("buf_i"),
                            4096
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("rc"), 0], [sym(">="), sym("rc"), 4096]],
                    [sym("ret"), [None]]
                ],
                [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("buf_i"), sym("rc")]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_getcwd",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("let*"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 4096]],
                    [sym("buf_i"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
                    [sym("rc"), sym("i64"), [sym("sys"), sym("getcwd"), sym("buf_i"), 4096]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<"), sym("rc"), 2],
                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), 0]], 47]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("buf_i"), [sym("-"), sym("rc"), 1]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_write_stdout",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("so"), sym("i64"), [sym("-"), sym("ws"), 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                        [
                            sym("wrc"),
                            sym("i64"),
                            [sym("call"), "rt_w1s_write_all_chk", 1, [sym("+"), sym("so"), 16], sym("slen")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("wrc"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [sym("ret"), [sym("true")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_mkdir",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let"),
                [
                    [
                        sym("rc"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("mkdirat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            493
                        ]
                    ]
                ],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("rc"), 0], [sym("=="), sym("rc"), -17]],
                        [sym("true")],
                        [None]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_rename",
            [[sym("src"), sym("val")], [sym("dst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("src")],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("dst")],
            [
                sym("let"),
                [
                    [
                        sym("rc"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("renameat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2], 16],
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("dst")], 2], 16]
                        ]
                    ]
                ],
                [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_unlink",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let"),
                [
                    [
                        sym("rc"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("unlinkat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            0
                        ]
                    ]
                ],
                [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0], [sym("true")], [None]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_readdir",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 540672, 589824]],
                    [
                        sym("fd"),
                        sym("i64"),
                        [
                            sym("sys"),
                            sym("openat"),
                            -100,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16],
                            sym("oflags"),
                            0
                        ]
                    ]
                ],
                [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                [
                    sym("let"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("buf_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                        [sym("acc"), sym("val"), [None]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                        0,
                        [sym("+"), sym("fd"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [[sym("nread"), sym("i64"), [sym("sys"), sym("getdents64"), sym("fd"), sym("buf_i"), 4096]]],
                            [sym("if"), [sym("=="), sym("nread"), -4], [sym("continue")]],
                            [sym("if"), [sym("<="), sym("nread"), 0], [sym("break")]],
                            [
                                sym("let"),
                                [[sym("pos"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("pos"), sym("nread")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("ent"), sym("i64"), [sym("+"), sym("buf_i"), sym("pos")]],
                                            [
                                                sym("b0"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 16]]
                                            ],
                                            [
                                                sym("b1"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 17]]
                                            ],
                                            [sym("reclen"), sym("i64"), [sym("or"), sym("b0"), [sym("shl"), sym("b1"), 8]]]
                                        ],
                                        [sym("if"), [sym("<="), sym("reclen"), 0], [sym("break")]],
                                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("reclen")]],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("name_p"), sym("i64"), [sym("+"), sym("ent"), 19]],
                                                [
                                                    sym("c0"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0]]
                                                ],
                                                [sym("skip"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("c0"), 46],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("c1"),
                                                            sym("i64"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 1]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("c1"), 0],
                                                        [sym("set!"), sym("skip"), 1],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [sym("=="), sym("c1"), 46],
                                                                [
                                                                    sym("=="),
                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 2]],
                                                                    0
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("skip"), 1]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("skip"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("name_p")]]],
                                                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("ret"), sym("acc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_close_gt2",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym(">"), sym("fd"), 2], [sym("sys-void"), sym("close"), sym("fd")]]
        ],
        [
            sym("routine"),
            "rt_w1s_exec_try_pfx",
            [
                [sym("pfx"), sym("val")],
                [sym("cmd_cstr"), sym("i64")],
                [sym("pbuf"), sym("i64")],
                [sym("av_ptr"), sym("i64")],
                [sym("envp"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("pfx")], 2]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                    [sym("clen"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [
                        sym("!="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd_cstr")], sym("clen")]],
                        0
                    ],
                    [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1]]
                ],
                [sym("if"), [sym("u>="), [sym("+"), sym("plen"), sym("clen"), 1], 512], [sym("ret")]],
                [
                    sym("memcpy"),
                    [sym("i64->ptr"), sym("pbuf")],
                    [sym("i64->ptr"), [sym("+"), sym("po"), 16]],
                    sym("plen")
                ],
                [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("pbuf"), sym("plen")]],
                    [sym("i64->ptr"), sym("cmd_cstr")],
                    [sym("+"), sym("clen"), 1]
                ],
                [sym("sys-void"), sym("execve"), sym("pbuf"), sym("av_ptr"), sym("envp")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_sys_exec",
            [[sym("argv"), sym("val")], [sym("stdin_str"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("stdin_str")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("argv")], 7], 1],
                [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [
                    [sym("av_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2064]]],
                    [sym("cur"), sym("val"), sym("argv")],
                    [sym("argc"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("if"),
                        [sym(">="), sym("argc"), 256],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("elem"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
                        [
                            sym("storex"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("av_buf")],
                            sym("argc"),
                            8,
                            0,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("elem")], 2], 16]
                        ],
                        [sym("set!"), sym("argc"), [sym("+"), sym("argc"), 1]],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("val->i64"), sym("cur")], 7],
                    [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                ],
                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], sym("argc"), 8, 0, 0],
                [
                    sym("let*"),
                    [
                        [sym("p1"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("p2"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("p3"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("r1"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p1"), 524288]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("r1"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [[sym("r2"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p2"), 524288]]],
                        [
                            sym("if"),
                            [sym("<"), sym("r2"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0]]
                                ],
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4]]
                                ],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("r3"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p3"), 524288]]],
                        [
                            sym("if"),
                            [sym("<"), sym("r3"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0]]
                                ],
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4]]
                                ],
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 0]]
                                ],
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 4]]
                                ],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("in_rd"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0]]
                            ],
                            [
                                sym("in_wr"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4]]
                            ],
                            [
                                sym("out_rd"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 0]]
                            ],
                            [
                                sym("out_wr"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 4]]
                            ],
                            [
                                sym("err_rd"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p3")], 0]]
                            ],
                            [
                                sym("err_wr"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p3")], 4]]
                            ],
                            [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("pid"), 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("close"), sym("in_rd")],
                                [sym("sys-void"), sym("close"), sym("in_wr")],
                                [sym("sys-void"), sym("close"), sym("out_rd")],
                                [sym("sys-void"), sym("close"), sym("out_wr")],
                                [sym("sys-void"), sym("close"), sym("err_rd")],
                                [sym("sys-void"), sym("close"), sym("err_wr")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("pid"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0]],
                                    [
                                        sym("envp"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ],
                                    [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]]
                                ],
                                [sym("call-void"), "rt_w1s_sig_dfl_child"],
                                [sym("if"), [sym("!="), sym("in_rd"), 0], [sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0]],
                                [sym("if"), [sym("!="), sym("out_wr"), 1], [sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0]],
                                [sym("if"), [sym("!="), sym("err_wr"), 2], [sym("sys-void"), sym("dup3"), sym("err_wr"), 2, 0]],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("err_rd")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("err_wr")],
                                [
                                    sym("let"),
                                    [[sym("has_slash"), sym("i64"), 0], [sym("clen"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [
                                            sym("and"),
                                            [sym("<"), sym("clen"), 480],
                                            [
                                                sym("!="),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("=="),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                                47
                                            ],
                                            [sym("set!"), sym("has_slash"), 1]
                                        ],
                                        [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("has_slash"), 0],
                                        [sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("clen"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    [sym("data"), "rt_d_w1s_usrbin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ],
                                                [
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    [sym("data"), "rt_d_w1s_bin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ],
                                                [
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    [sym("data"), "rt_d_w1s_usrlocbin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_sexec_pre"]],
                                    [sym("call-void"), "rt_write_all", 2, sym("cmd0"), sym("clen")],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("has_slash"), 0],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_sexec_post2"]],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_sexec_post"]]
                                    ],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                                    [sym("sys-void"), sym("exit_group"), 127]
                                ]
                            ]
                        ],
                        [sym("sys-void"), sym("close"), sym("in_rd")],
                        [sym("sys-void"), sym("close"), sym("out_wr")],
                        [sym("sys-void"), sym("close"), sym("err_wr")],
                        [
                            sym("let*"),
                            [
                                [sym("sobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("stdin_str")], 2]],
                                [sym("sin_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sobj0")], 8]],
                                [sym("sin_off"), sym("i64"), 0],
                                [sym("in_open"), sym("i64"), 0],
                                [sym("out_open"), sym("i64"), 1],
                                [sym("err_open"), sym("i64"), 1],
                                [sym("out_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                [sym("out_used"), sym("i64"), 0],
                                [sym("out_cap"), sym("i64"), 65536],
                                [sym("err_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                [sym("err_used"), sym("i64"), 0],
                                [sym("err_cap"), sym("i64"), 65536],
                                [sym("grow_rc"), sym("i64"), 0],
                                [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]],
                                [sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("sin_len"), 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("fcntl"), sym("in_wr"), 4, 2048],
                                    [sym("set!"), sym("in_open"), 1]
                                ],
                                [sym("sys-void"), sym("close"), sym("in_wr")]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("out_buf"), 0], [sym("<="), sym("err_buf"), 0]],
                                [sym("set!"), sym("grow_rc"), -1],
                                [
                                    sym("while"),
                                    [sym("!="), [sym("or"), sym("out_open"), sym("err_open"), sym("in_open")], 0],
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("pfd")],
                                        0,
                                        [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("out_open"), 0], sym("out_rd"), -1]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        [sym("i64->ptr"), sym("pfd")],
                                        4,
                                        [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("out_open"), 0], 1, 0]]
                                    ],
                                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6, [sym("trunc"), sym("i16"), 0]],
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("pfd")],
                                        8,
                                        [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("err_open"), 0], sym("err_rd"), -1]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        [sym("i64->ptr"), sym("pfd")],
                                        12,
                                        [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("err_open"), 0], 1, 0]]
                                    ],
                                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 14, [sym("trunc"), sym("i16"), 0]],
                                    [
                                        sym("store"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("pfd")],
                                        16,
                                        [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("in_open"), 0], sym("in_wr"), -1]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i16"),
                                        [sym("i64->ptr"), sym("pfd")],
                                        20,
                                        [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("in_open"), 0], 4, 0]]
                                    ],
                                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 22, [sym("trunc"), sym("i16"), 0]],
                                    [
                                        sym("let"),
                                        [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 3, 0, 0, 8]]],
                                        [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                                        [sym("if"), [sym("<"), sym("prc"), 0], [sym("break")]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("in_open"), 0],
                                                [
                                                    sym("!="),
                                                    [
                                                        sym("and"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 22]],
                                                        65535
                                                    ],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("rem_in"), sym("i64"), [sym("-"), sym("sin_len"), sym("sin_off")]]],
                                                [
                                                    sym("if"),
                                                    [sym("<="), sym("rem_in"), 0],
                                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0]],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("wrc"),
                                                                sym("i64"),
                                                                [
                                                                    sym("sys"),
                                                                    sym("write"),
                                                                    sym("in_wr"),
                                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("stdin_str")], 2], 16, sym("sin_off")],
                                                                    sym("rem_in")
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("and"), [sym("!="), sym("wrc"), -4], [sym("!="), sym("wrc"), -11]],
                                                            [
                                                                sym("if"),
                                                                [sym("<="), sym("wrc"), 0],
                                                                [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0]],
                                                                [
                                                                    sym("progn"),
                                                                    [sym("set!"), sym("sin_off"), [sym("+"), sym("sin_off"), sym("wrc")]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("u>="), sym("sin_off"), sym("sin_len")],
                                                                        [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("out_open"), 0],
                                                [
                                                    sym("!="),
                                                    [
                                                        sym("and"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6]],
                                                        65535
                                                    ],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("u>"), [sym("+"), sym("out_used"), 4096], sym("out_cap")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("nb"),
                                                                sym("i64"),
                                                                [sym("call"), "rt_w1s_grow_buf", sym("out_buf"), sym("out_used"), sym("out_cap"), sym("err_cap")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("nb"), 0],
                                                            [sym("progn"), [sym("set!"), sym("grow_rc"), sym("nb")], [sym("break")]]
                                                        ],
                                                        [sym("set!"), sym("out_buf"), sym("nb")],
                                                        [sym("set!"), sym("out_cap"), [sym("shl"), sym("out_cap"), 1]]
                                                    ]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("rrc"),
                                                            sym("i64"),
                                                            [sym("sys"), sym("read"), sym("out_rd"), [sym("+"), sym("out_buf"), sym("out_used")], 4096]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("rrc"), -4],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("rrc"), 0],
                                                            [sym("progn"), [sym("sys-void"), sym("close"), sym("out_rd")], [sym("set!"), sym("out_open"), 0]],
                                                            [sym("set!"), sym("out_used"), [sym("+"), sym("out_used"), sym("rrc")]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("err_open"), 0],
                                                [
                                                    sym("!="),
                                                    [
                                                        sym("and"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 14]],
                                                        65535
                                                    ],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("u>"), [sym("+"), sym("err_used"), 4096], sym("err_cap")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("nb"),
                                                                sym("i64"),
                                                                [sym("call"), "rt_w1s_grow_buf", sym("err_buf"), sym("err_used"), sym("err_cap"), sym("out_cap")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("nb"), 0],
                                                            [sym("progn"), [sym("set!"), sym("grow_rc"), sym("nb")], [sym("break")]]
                                                        ],
                                                        [sym("set!"), sym("err_buf"), sym("nb")],
                                                        [sym("set!"), sym("err_cap"), [sym("shl"), sym("err_cap"), 1]]
                                                    ]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("rrc"),
                                                            sym("i64"),
                                                            [sym("sys"), sym("read"), sym("err_rd"), [sym("+"), sym("err_buf"), sym("err_used")], 4096]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("rrc"), -4],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("rrc"), 0],
                                                            [sym("progn"), [sym("sys-void"), sym("close"), sym("err_rd")], [sym("set!"), sym("err_open"), 0]],
                                                            [sym("set!"), sym("err_used"), [sym("+"), sym("err_used"), sym("rrc")]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("in_open"), 0], [sym("sys-void"), sym("close"), sym("in_wr")]],
                            [sym("if"), [sym("!="), sym("out_open"), 0], [sym("sys-void"), sym("close"), sym("out_rd")]],
                            [sym("if"), [sym("!="), sym("err_open"), 0], [sym("sys-void"), sym("close"), sym("err_rd")]],
                            [
                                sym("if"),
                                [sym("<"), sym("grow_rc"), 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("kill"), sym("pid"), 9],
                                    [
                                        sym("while"),
                                        [sym("=="), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0], -4],
                                        [sym("set!"), sym("grow_rc"), sym("grow_rc")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("out_buf"), 0],
                                        [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("err_buf"), 0],
                                        [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("grow_rc"), -2],
                                        [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                        [sym("call-void"), "rt_w1s_io_err"]
                                    ],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0, 0],
                            [
                                sym("while"),
                                [sym("=="), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0], -4],
                                [sym("set!"), sym("pid"), sym("pid")]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("status"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0]],
                                            65535
                                        ]
                                    ],
                                    [sym("sig"), sym("i64"), [sym("and"), sym("status"), 127]],
                                    [
                                        sym("code"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sig"), 0],
                                            [sym("and"), [sym("shr"), sym("status"), 8], 255],
                                            [sym("-"), 0, sym("sig")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("u>"), sym("out_used"), 536870880], [sym("u>"), sym("err_used"), 536870880]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym(">"), sym("out_buf"), 0],
                                            [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("err_buf"), 0],
                                            [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                        ],
                                        [sym("call-void"), "rt_prim_oob"],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                            [sym("need"), sym("i64"), [sym("+"), sym("out_used"), sym("err_used"), 256]],
                                            [
                                                sym("used_sb"),
                                                sym("i64"),
                                                [
                                                    sym("-"),
                                                    [sym("hp-get")],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                                ]
                                            ],
                                            [
                                                sym("mlft"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("u>"), sym("used_sb"), sym("mlft")],
                                                [sym("u>"), sym("need"), [sym("-"), sym("mlft"), sym("used_sb")]]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("out_buf"), 0],
                                                    [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("err_buf"), 0],
                                                    [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                                ],
                                                [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                [sym("ret"), [None]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("=="), sym("err_used"), 0], [sym(">"), sym("err_buf"), 0]],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")],
                                            [sym("set!"), sym("err_buf"), 0]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("out_buf"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("out_buf")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, sym("out_cap")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("err_buf"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0, sym("err_buf")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]], 0, sym("err_cap")]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("out_s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("out_buf"), sym("out_used")]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("out_buf"), 0],
                                            [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("err_s"),
                                                    sym("val"),
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("err_used"), 0],
                                                        [sym("data"), "rt_d_empty"],
                                                        [sym("call"), "rt_w1s_str_from_buf", sym("err_buf"), sym("err_used")]
                                                    ]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]], 0, 0],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("err_buf"), 0],
                                                [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                            ],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("err_s"), [None]]],
                                                    [sym("l2"), sym("val"), [sym("call"), "rt_b_cons", sym("out_s"), sym("l1")]]
                                                ],
                                                [sym("tailcall"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("code"), 3]], sym("l2")]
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

# Returns Wave 1 System Unix domain socket builtins (listen/connect/accept/read-line/write/close)
# with a lock-protected FD table, capability checks, and ppoll-based bounded timeouts.
def xa_air_rt_w1s_unix_routines():
    return [
        [
            sym("routine"),
            "rt_w1s_ux_sb_chk",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1s_chk_cap", 8]
        ],
        [
            sym("routine"),
            "rt_w1s_ux_lock",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_lock"]]],
                    [sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432]]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                        [sym("if"), sym("ok"), [sym("break")]]
                    ],
                    [sym("spin-hint")]
                ],
                [sym("store"), sym("i64"), sym("lkp"), 0, [sym("or"), [sym("load"), sym("i64"), sym("lkp"), 0], 16]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_ux_unlock",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432]]]],
                [
                    sym("store"),
                    sym("i64"),
                    sym("lkp"),
                    0,
                    [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0], -17]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_lock"]], 0, 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_ux_fd_publish",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("fd"), 0], [sym("u>="), sym("fd"), 4096]],
                [
                    sym("progn"),
                    [sym("if"), [sym(">="), sym("fd"), 0], [sym("sys-void"), sym("close"), sym("fd")]],
                    [sym("ret"), [None]]
                ]
            ],
            [sym("call-void"), "rt_w1s_ux_lock"],
            [
                sym("let*"),
                [
                    [sym("gp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_generation"]]],
                    [sym("gen"), sym("i64"), [sym("load"), sym("i64"), sym("gp"), 0]]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("gen"), 281474976710655],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_ux_unlock"],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1]],
                [sym("store"), sym("i64"), sym("gp"), 0, sym("gen")],
                [
                    sym("let"),
                    [[sym("handle"), sym("i64"), [sym("or"), [sym("shl"), sym("gen"), 12], sym("fd")]]],
                    [
                        sym("storex"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "rt_unix_fd_tab"]],
                        sym("fd"),
                        8,
                        0,
                        sym("handle")
                    ],
                    [sym("call-void"), "rt_w1s_ux_unlock"],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("handle"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_ux_fd_get",
            [[sym("handle_i"), sym("i64")], [sym("remove_p"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<"), sym("handle_i"), 4096], [sym("ret"), -1]],
            [
                sym("let"),
                [[sym("fd"), sym("i64"), [sym("and"), sym("handle_i"), 4095]]],
                [sym("call-void"), "rt_w1s_ux_lock"],
                [
                    sym("let*"),
                    [
                        [sym("tab"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_unix_fd_tab"]]],
                        [sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("tab"), sym("fd"), 8, 0]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("cur"), sym("handle_i")],
                        [sym("progn"), [sym("call-void"), "rt_w1s_ux_unlock"], [sym("ret"), -1]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("remove_p"), 0],
                        [
                            sym("progn"),
                            [sym("storex"), sym("i64"), sym("tab"), sym("fd"), 8, 0, 0],
                            [sym("call-void"), "rt_w1s_ux_unlock"],
                            [sym("ret"), sym("fd")]
                        ],
                        [
                            sym("let"),
                            [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                            [sym("call-void"), "rt_w1s_ux_unlock"],
                            [sym("ret"), sym("dupfd")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fill_sockaddr",
            [[sym("addr"), sym("i64")], [sym("path"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("memset"), [sym("i64->ptr"), sym("addr")], 0, 112],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("addr")], 0, [sym("trunc"), sym("i16"), 1]],
            [
                sym("let*"),
                [
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("slen"), 0],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("addr"), 2]],
                        [sym("i64->ptr"), [sym("+"), sym("po"), 16]],
                        sym("slen")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_now_ns",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1, [sym("ptr->i64"), sym("ts")]]]
                ],
                [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), sym("rc")]],
                [
                    sym("ret"),
                    [
                        sym("+"),
                        [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0], 1000000000],
                        [sym("load"), sym("i64"), sym("ts"), 8]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_ppoll_fd",
            [[sym("fd"), sym("i64")], [sym("events"), sym("i64")], [sym("tmo_ns"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("pfd"), sym("ptr"), [sym("alloca"), 8]], [sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i32"), sym("pfd"), 0, [sym("trunc"), sym("i32"), sym("fd")]],
                [sym("store"), sym("i16"), sym("pfd"), 4, [sym("trunc"), sym("i16"), sym("events")]],
                [sym("store"), sym("i16"), sym("pfd"), 6, [sym("trunc"), sym("i16"), 0]],
                [sym("store"), sym("i64"), sym("ts"), 0, [sym("sdiv"), sym("tmo_ns"), 1000000000]],
                [sym("store"), sym("i64"), sym("ts"), 8, [sym("srem"), sym("tmo_ns"), 1000000000]],
                [
                    sym("ret"),
                    [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1, [sym("ptr->i64"), sym("ts")], 0, 8]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_unix_listen",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("path")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2]], 8]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("slen"), 1], [sym(">"), sym("slen"), 107]],
                        [sym("ret"), [None]]
                    ],
                    [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    [
                        sym("let"),
                        [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1, 524289, 0]]],
                        [sym("if"), [sym("<"), sym("sfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("if"),
                            [sym("u>="), sym("sfd"), 4096],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112]]],
                                [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                                [sym("path_cstr"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]]
                            ],
                            [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("bind"), sym("sfd"), sym("sa"), 110], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("call"), "rt_w1s_stat_path", sym("path_cstr"), 1, sym("st")], 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                                    [sym("ino"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24]],
                                    [sym("dev"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("mode"), 61440], 49152],
                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("<"), [sym("sys"), sym("fchmodat"), -100, sym("path_cstr"), 384, 0], 0],
                                        [sym("<"), [sym("sys"), sym("listen"), sym("sfd"), 16], 0]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("call"), "rt_w1s_stat_path", sym("path_cstr"), 1, sym("st")], 0],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                                                    [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24]],
                                                    [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), [sym("and"), sym("cur_mode"), 61440], 49152],
                                                        [sym("=="), sym("cur_ino"), sym("ino")],
                                                        [sym("=="), sym("cur_dev"), sym("dev")]
                                                    ],
                                                    [sym("sys-void"), sym("unlinkat"), -100, sym("path_cstr"), 0]
                                                ]
                                            ]
                                        ],
                                        [sym("sys-void"), sym("close"), sym("sfd")],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("pub"), sym("val"), [sym("call"), "rt_w1s_ux_fd_publish", sym("sfd")]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("val->i64"), sym("pub")], 7],
                                        [
                                            sym("let"),
                                            [[sym("pc2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]]],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_w1s_stat_path", sym("pc2"), 1, sym("st")], 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                                                        [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24]],
                                                        [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), [sym("and"), sym("cur_mode"), 61440], 49152],
                                                            [sym("=="), sym("cur_ino"), sym("ino")],
                                                            [sym("=="), sym("cur_dev"), sym("dev")]
                                                        ],
                                                        [sym("sys-void"), sym("unlinkat"), -100, sym("pc2"), 0]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("ret"), sym("pub")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_unix_connect",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("path")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2]], 8]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("slen"), 1], [sym(">"), sym("slen"), 107]],
                        [sym("ret"), [None]]
                    ],
                    [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    [
                        sym("let"),
                        [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1, 524289, 0]]],
                        [sym("if"), [sym("<"), sym("sfd"), 0], [sym("ret"), [None]]],
                        [
                            sym("if"),
                            [sym("u>="), sym("sfd"), 4096],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let"),
                            [[sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112]]], [sym("rc"), sym("i64"), -4]],
                            [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            [
                                sym("while"),
                                [sym("=="), sym("rc"), -4],
                                [sym("set!"), sym("rc"), [sym("sys"), sym("connect"), sym("sfd"), sym("sa"), 110]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("rc"), 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [None]]]
                            ],
                            [sym("tailcall"), "rt_w1s_ux_fd_publish", sym("sfd")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_unix_accept",
            [[sym("h"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("lfd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 0]]],
                    [sym("if"), [sym("<"), sym("lfd"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("cfd"), sym("i64"), -4]],
                        [
                            sym("while"),
                            [sym("=="), sym("cfd"), -4],
                            [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 524288]]
                        ],
                        [sym("sys-void"), sym("close"), sym("lfd")],
                        [sym("if"), [sym("<"), sym("cfd"), 0], [sym("ret"), [None]]],
                        [sym("tailcall"), "rt_w1s_ux_fd_publish", sym("cfd")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_ux_read_line_impl",
            [[sym("h"), sym("val")], [sym("max_b"), sym("i64")], [sym("tmo_ms"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 0]]],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]], [sym("deadline"), sym("i64"), -1]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                            0,
                            [sym("+"), sym("fd"), 1]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("tmo_ms"), 0],
                            [
                                sym("let"),
                                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("now"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                                    [sym("add-ovf"), sym("now"), [sym("*"), sym("tmo_ms"), 1000000]],
                                    [
                                        sym("if"),
                                        sym("ovf"),
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [sym("set!"), sym("deadline"), sym("dl")]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("cap"),
                                    sym("i64"),
                                    [sym("if"), [sym(">="), sym("tmo_ms"), 0], [sym("+"), sym("max_b"), 1], sym("max_b")]
                                ],
                                [sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("cap"), 0]]
                            ],
                            [
                                sym("if"),
                                [sym("<="), sym("buf"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("buf")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, sym("cap")],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), 0],
                                    [sym("got"), sym("i64"), 0],
                                    [sym("failed"), sym("i64"), 0],
                                    [sym("peek_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                                    [sym("pflags"), sym("i64"), [sym("if"), [sym(">="), sym("deadline"), 0], 66, 2]]
                                ],
                                [
                                    sym("while"),
                                    [sym("=="), 1, 1],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("deadline"), 0],
                                        [
                                            sym("let"),
                                            [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                            [
                                                sym("if"),
                                                [sym("<="), sym("left"), 0],
                                                [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("n"), sym("cap")],
                                        [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("rem_cap"), sym("i64"), [sym("-"), sym("cap"), sym("n")]],
                                            [sym("want"), sym("i64"), [sym("if"), [sym(">"), sym("rem_cap"), 4096], 4096, sym("rem_cap")]],
                                            [
                                                sym("rc"),
                                                sym("i64"),
                                                [sym("sys"), sym("recvfrom"), sym("fd"), sym("peek_buf"), sym("want"), sym("pflags"), 0, 0]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym(">="), sym("deadline"), 0], [sym("=="), sym("rc"), -11]],
                                            [
                                                sym("let"),
                                                [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                                [
                                                    sym("if"),
                                                    [sym("<="), sym("left"), 0],
                                                    [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("prc"), sym("i64"), [sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 1, sym("left")]]],
                                                    [sym("if"), [sym("or"), [sym("=="), sym("prc"), -4], [sym(">"), sym("prc"), 0]], [sym("continue")]],
                                                    [sym("set!"), sym("failed"), 1],
                                                    [sym("break")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("rc"), 0],
                                            [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rc"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">="), sym("deadline"), 0], [sym("=="), sym("got"), 0]],
                                                    [sym("set!"), sym("failed"), 1]
                                                ],
                                                [sym("break")]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("j"), sym("i64"), 0], [sym("found_nl"), sym("i64"), 0]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("rc")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("=="),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("peek_buf")], sym("j")]],
                                                        10
                                                    ],
                                                    [sym("progn"), [sym("set!"), sym("found_nl"), 1], [sym("break")]]
                                                ],
                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("consume"),
                                                        sym("i64"),
                                                        [sym("if"), [sym("!="), sym("found_nl"), 0], [sym("+"), sym("j"), 1], sym("rc")]
                                                    ],
                                                    [sym("cflags"), sym("i64"), [sym("if"), [sym(">="), sym("deadline"), 0], 64, 0]],
                                                    [sym("off"), sym("i64"), 0],
                                                    [sym("c_err"), sym("i64"), 0]
                                                ],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("off"), sym("consume")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("crc"),
                                                                sym("i64"),
                                                                [
                                                                    sym("sys"),
                                                                    sym("recvfrom"),
                                                                    sym("fd"),
                                                                    [sym("+"), [sym("+"), sym("buf"), sym("n")], sym("off")],
                                                                    [sym("-"), sym("consume"), sym("off")],
                                                                    sym("cflags"),
                                                                    0,
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("crc"), -4],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym(">="), sym("deadline"), 0],
                                                                        [sym("<="), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]], 0]
                                                                    ],
                                                                    [sym("progn"), [sym("set!"), sym("c_err"), 1], [sym("break")]]
                                                                ],
                                                                [sym("continue")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("and"), [sym(">="), sym("deadline"), 0], [sym("=="), sym("crc"), -11]],
                                                            [
                                                                sym("let"),
                                                                [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<="), sym("left"), 0],
                                                                    [sym("progn"), [sym("set!"), sym("c_err"), 1], [sym("break")]]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("prc"), sym("i64"), [sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 1, sym("left")]]],
                                                                    [sym("if"), [sym("or"), [sym("=="), sym("prc"), -4], [sym(">"), sym("prc"), 0]], [sym("continue")]],
                                                                    [sym("set!"), sym("c_err"), 1],
                                                                    [sym("break")]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("crc"), 0],
                                                            [sym("progn"), [sym("set!"), sym("c_err"), 1], [sym("break")]]
                                                        ],
                                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("crc")]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("c_err"), 0],
                                                    [sym("progn"), [sym("set!"), sym("failed"), 1], [sym("break")]]
                                                ],
                                                [sym("set!"), sym("got"), 1],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("found_nl"), 0],
                                                    [sym("progn"), [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("j")]], [sym("break")]]
                                                ],
                                                [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("consume")]]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                [sym("sys-void"), sym("close"), sym("fd")],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("!="), sym("failed"), 0], [sym("=="), sym("got"), 0]],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">"), sym("n"), 0],
                                        [
                                            sym("=="),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("n"), 1]]
                                            ],
                                            13
                                        ]
                                    ],
                                    [sym("set!"), sym("n"), [sym("-"), sym("n"), 1]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                    [sym("ret"), sym("s")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_unix_read_line",
            [[sym("h"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1s_ux_read_line_impl", sym("h"), 16777216, -1]
        ],
        [
            sym("routine"),
            "rt_b_unix_read_line_bounded",
            [[sym("h"), sym("val")], [sym("max_bytes"), sym("val")], [sym("timeout_ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [
                    [sym("mw"), sym("i64"), [sym("val->i64"), sym("max_bytes")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("mw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                        [sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("mb"), 1],
                            [sym(">"), sym("mb"), 16777216],
                            [sym("<"), sym("tm"), 1],
                            [sym(">"), sym("tm"), 60000]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [sym("tailcall"), "rt_w1s_ux_read_line_impl", sym("h"), sym("mb"), sym("tm")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_unix_write",
            [[sym("h"), sym("val")], [sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [
                    [sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]],
                    [sym("sw"), sym("i64"), [sym("val->i64"), sym("s")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("sw"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 0]]],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [
                        sym("let*"),
                        [
                            [sym("so"), sym("i64"), [sym("-"), sym("sw"), 2]],
                            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                            [sym("p"), sym("i64"), [sym("+"), sym("so"), 16]],
                            [sym("rem"), sym("i64"), sym("slen")],
                            [sym("ok"), sym("i64"), 1]
                        ],
                        [
                            sym("while"),
                            [sym(">"), sym("rem"), 0],
                            [
                                sym("let"),
                                [[sym("rc"), sym("i64"), [sym("sys"), sym("sendto"), sym("fd"), sym("p"), sym("rem"), 16384, 0, 0]]],
                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                [sym("if"), [sym("<="), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
                                [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("rc")]],
                                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
                            ]
                        ],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0], [sym("true")], [None]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_unix_write_bounded",
            [[sym("h"), sym("val")], [sym("s"), sym("val")], [sym("timeout_ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [
                    [sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]],
                    [sym("sw"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("hw"), 7], 0], [sym("!="), [sym("and"), sym("tw"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("sw"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("tm"), 1], [sym(">"), sym("tm"), 60000]],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 0]]],
                        [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                            [
                                sym("if"),
                                [sym("<"), sym("now"), 0],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let"),
                                [[sym("deadline"), sym("i64"), 0]],
                                [
                                    sym("let-mv"),
                                    [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                                    [sym("add-ovf"), sym("now"), [sym("*"), sym("tm"), 1000000]],
                                    [
                                        sym("if"),
                                        sym("ovf"),
                                        [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [None]]]
                                    ],
                                    [sym("set!"), sym("deadline"), sym("dl")]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("so"), sym("i64"), [sym("-"), sym("sw"), 2]],
                                        [sym("rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                                        [sym("p"), sym("i64"), [sym("+"), sym("so"), 16]],
                                        [sym("ok"), sym("i64"), 1]
                                    ],
                                    [
                                        sym("while"),
                                        [sym(">"), sym("rem"), 0],
                                        [
                                            sym("let"),
                                            [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                            [
                                                sym("if"),
                                                [sym("<="), sym("left"), 0],
                                                [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("rc"), sym("i64"), [sym("sys"), sym("sendto"), sym("fd"), sym("p"), sym("rem"), 16448, 0, 0]]],
                                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("rc"), -11],
                                                [
                                                    sym("let"),
                                                    [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                                    [
                                                        sym("if"),
                                                        [sym("<="), sym("left"), 0],
                                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [[sym("prc"), sym("i64"), [sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 4, sym("left")]]],
                                                        [sym("if"), [sym("or"), [sym("=="), sym("prc"), -4], [sym(">"), sym("prc"), 0]], [sym("continue")]],
                                                        [sym("set!"), sym("ok"), 0],
                                                        [sym("break")]
                                                    ]
                                                ]
                                            ],
                                            [sym("if"), [sym("<="), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]],
                                            [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("rc")]],
                                            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0], [sym("true")], [None]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_unix_close",
            [[sym("h"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_ux_sb_chk"],
            [
                sym("let"),
                [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3], 1]]],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("ret"), [sym("true")]]
                ]
            ]
        ]
    ]

# Returns Wave 1 System native parse-lisp reader (|...| symbols, dotted pairs, #(...) vectors)
# and 88-column format-program S-expression pretty-printer routines.
def xa_air_rt_w1s_lisp_io_routines():
    return [
        [
            sym("routine"),
            "rt_w1s_str_join_rev",
            [[sym("rchunks"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("rchunks")], 7],
                [sym("ret"), [sym("data"), "rt_d_empty"]]
            ],
            [
                sym("let"),
                [[sym("tot"), sym("i64"), 0], [sym("cnt"), sym("i64"), 0], [sym("cur"), sym("val"), sym("rchunks")]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("s"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("tot"),
                            [
                                sym("+"),
                                sym("tot"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2]], 8]
                            ]
                        ],
                        [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("cnt"), 1],
                    [
                        sym("ret"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rchunks")], 1]], 8]
                    ]
                ],
                [sym("if"), [sym("<="), sym("tot"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("let"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                        [sym("wp"), sym("i64"), sym("tot")],
                        [sym("c2"), sym("val"), sym("rchunks")]
                    ],
                    [
                        sym("while"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("c2")], 7], 1],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("s"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 8]
                                ],
                                [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]]
                            ],
                            [sym("set!"), sym("wp"), [sym("-"), sym("wp"), sym("slen")]],
                            [
                                sym("if"),
                                [sym(">"), sym("slen"), 0],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16, sym("wp")]],
                                    [sym("i64->ptr"), [sym("+"), sym("so"), 16]],
                                    sym("slen")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("c2"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 16]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_pl_unesc",
            [[sym("src"), sym("val")], [sym("beg"), sym("i64")], [sym("end_i"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("raw_len"), sym("i64"), [sym("-"), sym("end_i"), sym("beg")]],
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("raw_len")]],
                    [sym("si"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2], 16]],
                    [sym("di"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                    [sym("i"), sym("i64"), sym("beg")],
                    [sym("wp"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("end_i")],
                    [
                        sym("let"),
                        [
                            [
                                sym("c"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("si")], sym("i")]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("c"), 92], [sym("<"), sym("i"), sym("end_i")]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ec"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("si")], sym("i")]]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("ec"), 110],
                                    [sym("set!"), sym("c"), 10],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("ec"), 116],
                                        [sym("set!"), sym("c"), 9],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("ec"), 114],
                                            [sym("set!"), sym("c"), 13],
                                            [sym("set!"), sym("c"), sym("ec")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("di")],
                            sym("wp"),
                            [sym("trunc"), sym("i8"), sym("c")]
                        ],
                        [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8, sym("wp")],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        sym("wp"),
                        [sym("trunc"), sym("i8"), 0]
                    ]
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_pl_is_fl",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [sym("i"), sym("i64"), 0],
                    [
                        sym("c0"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], 0]]
                    ],
                    [sym("has_dot_exp"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("c0"), 45], [sym("=="), sym("c0"), 43]],
                    [sym("set!"), sym("i"), 1]
                ],
                [
                    sym("let"),
                    [[sym("d0"), sym("i64"), sym("i")]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("n")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("d"),
                                    sym("i64"),
                                    [
                                        sym("-"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                                        48
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("i"), sym("d0")], [sym("ret"), 0]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("<"), sym("i"), sym("n")],
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                                46
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                            [
                                sym("let"),
                                [[sym("d1"), sym("i64"), sym("i")]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("n")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("d"),
                                                sym("i64"),
                                                [
                                                    sym("-"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                                                    48
                                                ]
                                            ]
                                        ],
                                        [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("i"), sym("d1")], [sym("ret"), 0]],
                                [sym("set!"), sym("has_dot_exp"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("<"), sym("i"), sym("n")],
                            [
                                sym("=="),
                                [
                                    sym("or"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                                    32
                                ],
                                101
                            ]
                        ],
                        [
                            sym("progn"),
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                            [sym("if"), [sym(">="), sym("i"), sym("n")], [sym("ret"), 0]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ec"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("ec"), 45], [sym("=="), sym("ec"), 43]],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("d2"), sym("i64"), sym("i")]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("n")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("d"),
                                                sym("i64"),
                                                [
                                                    sym("-"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                                                    48
                                                ]
                                            ]
                                        ],
                                        [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("i"), sym("d2")], [sym("ret"), 0]],
                                [sym("set!"), sym("has_dot_exp"), 1]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("i"), sym("n")], [sym("!="), sym("has_dot_exp"), 0]],
                        [sym("ret"), 1],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_pl_cache_syms",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("let*"),
                [
                    [sym("s0"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_quote"]]],
                    [sym("s1"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_qq"]]],
                    [sym("s2"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_unq"]]],
                    [sym("s3"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_unqs"]]],
                    [sym("s4"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_dot"]]],
                    [sym("s5"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_veclit"]]]
                ],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]], 0, sym("s0")],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760]], 0, sym("s1")],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768]], 0, sym("s2")],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776]], 0, sym("s3")],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784]], 0, sym("s4")],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792]], 0, sym("s5")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_pl_err",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("store"), sym("val"), sym("av"), 0, sym("msg")],
                [sym("call-void"), "rt_b_error", 1, sym("av")],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_parse_lisp_core",
            [[sym("src"), sym("val")], [sym("as_val"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("src")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [
                    [
                        sym("slen"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("src")], 2]], 8]
                    ],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("slim"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("slim"), 0], [sym("u<="), [sym("fp-get")], sym("slim")]],
                            [sym("call-void"), "rt_sb_stack_err"]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("f"),
                                    sym("i64"),
                                    [
                                        sym("-"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0],
                                        [sym("+"), sym("slen"), 1]
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0, sym("f")],
                            [sym("if"), [sym("<"), sym("f"), 0], [sym("call-void"), "rt_sandbox_fuel_err"]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]], 0], 0],
                        [sym("=="), [sym("tc-load"), sym("arena-depth")], 0]
                    ],
                    [sym("call-void"), "rt_w1s_pl_cache_syms", sym("tc")]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("has_cache"),
                            sym("b1"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]], 0], 0]
                        ],
                        [
                            sym("sym_q"),
                            sym("val"),
                            [
                                sym("if"),
                                sym("has_cache"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]], 0],
                                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_quote"]]
                            ]
                        ],
                        [
                            sym("sym_qq"),
                            sym("val"),
                            [
                                sym("if"),
                                sym("has_cache"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760]], 0],
                                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_qq"]]
                            ]
                        ],
                        [
                            sym("sym_unq"),
                            sym("val"),
                            [
                                sym("if"),
                                sym("has_cache"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768]], 0],
                                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_unq"]]
                            ]
                        ],
                        [
                            sym("sym_unqs"),
                            sym("val"),
                            [
                                sym("if"),
                                sym("has_cache"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776]], 0],
                                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_unqs"]]
                            ]
                        ],
                        [
                            sym("sym_dot"),
                            sym("val"),
                            [
                                sym("if"),
                                sym("has_cache"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784]], 0],
                                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_dot"]]
                            ]
                        ],
                        [
                            sym("sym_veclit"),
                            sym("val"),
                            [
                                sym("if"),
                                sym("has_cache"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792]], 0],
                                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_veclit"]]
                            ]
                        ],
                        [sym("delim_p"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1s_pl_delim"]]],
                        [sym("kbuf_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                        [sym("kstk_ovf"), sym("val"), [None]],
                        [sym("depth"), sym("i64"), 0],
                        [sym("cur_k"), sym("i64"), 0],
                        [sym("stk"), sym("val"), [None]],
                        [sym("cur_items"), sym("val"), [None]],
                        [sym("qstk"), sym("val"), [None]],
                        [sym("cur_q"), sym("val"), [None]],
                        [sym("idx"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("slen"), 2],
                        [
                            sym("let"),
                            [[sym("sb_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2], 16]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [
                                        sym("=="),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb_p")], 0]],
                                        35
                                    ],
                                    [
                                        sym("=="),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb_p")], 1]],
                                        33
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("idx"), 2],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("idx"), sym("slen")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("ch"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb_p")], sym("idx")]]
                                                ]
                                            ],
                                            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]],
                                            [sym("if"), [sym("=="), sym("ch"), 10], [sym("break")]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("idx"), sym("slen")],
                        [sym("call-void"), "rt_w1s_sb_tick"],
                        [
                            sym("let"),
                            [[sym("base_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2], 16]]],
                            [
                                sym("while"),
                                [sym("<"), sym("idx"), sym("slen")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("wc"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("idx")]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("delim_p")], sym("wc")]],
                                            2
                                        ],
                                        [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]],
                                        [sym("break")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym(">="), sym("idx"), sym("slen")], [sym("break")]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("idx")]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("c"), 59],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("idx"), sym("slen")],
                                            [
                                                sym("if"),
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("idx")]],
                                                    10
                                                ],
                                                [sym("break")]
                                            ],
                                            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("idx"), sym("slen")],
                                            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]]
                                        ],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("c"), 39], [sym("=="), sym("c"), 96], [sym("=="), sym("c"), 44]],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("qsym"),
                                                sym("val"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("c"), 39],
                                                    sym("sym_q"),
                                                    [sym("if"), [sym("=="), sym("c"), 96], sym("sym_qq"), sym("sym_unq")]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("c"), 44],
                                                [sym("<"), sym("idx"), sym("slen")],
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("idx")]],
                                                    64
                                                ]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("qsym"), sym("sym_unqs")],
                                                [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]]
                                            ]
                                        ],
                                        [sym("set!"), sym("cur_q"), [sym("call"), "rt_b_cons", sym("qsym"), sym("cur_q")]],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("is_vec_open"),
                                            sym("b1"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("c"), 35],
                                                [sym("<"), [sym("+"), sym("idx"), 1], sym("slen")],
                                                [
                                                    sym("=="),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], [sym("+"), sym("idx"), 1]]
                                                    ],
                                                    40
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("c"), 40], sym("is_vec_open")],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), [sym("if"), sym("is_vec_open"), 2, 1]]],
                                            [sym("set!"), sym("stk"), [sym("call"), "rt_b_cons", sym("cur_items"), sym("stk")]],
                                            [sym("set!"), sym("cur_items"), [None]],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("depth"), 512],
                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("kbuf_i")], sym("depth"), 8, 0, sym("cur_k")],
                                                [
                                                    sym("set!"),
                                                    sym("kstk_ovf"),
                                                    [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("cur_k"), 3]], sym("kstk_ovf")]
                                                ]
                                            ],
                                            [sym("set!"), sym("depth"), [sym("+"), sym("depth"), 1]],
                                            [sym("set!"), sym("cur_k"), [sym("if"), sym("is_vec_open"), 2, 1]],
                                            [sym("set!"), sym("qstk"), [sym("call"), "rt_b_cons", sym("cur_q"), sym("qstk")]],
                                            [sym("set!"), sym("cur_q"), [None]],
                                            [sym("continue")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [sym("item"), sym("val"), [None]],
                                        [sym("is_dot"), sym("i64"), 0],
                                        [sym("have_item"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("c"), 41],
                                        [
                                            sym("progn"),
                                            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("depth"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_unexp"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("val->i64"), sym("cur_q")], 7],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_dang"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("fl"), sym("i64"), sym("cur_k")],
                                                    [sym("fkind"), sym("i64"), [sym("and"), sym("fl"), 3]],
                                                    [sym("dot_penult"), sym("b1"), [sym("!="), [sym("and"), sym("fl"), 8], 0]],
                                                    [sym("ritems"), sym("val"), sym("cur_items")]
                                                ],
                                                [sym("set!"), sym("cur_items"), [sym("call"), "rt_b_car", sym("stk")]],
                                                [sym("set!"), sym("stk"), [sym("call"), "rt_b_cdr", sym("stk")]],
                                                [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1]],
                                                [
                                                    sym("if"),
                                                    [sym("<"), sym("depth"), 512],
                                                    [
                                                        sym("set!"),
                                                        sym("cur_k"),
                                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("kbuf_i")], sym("depth"), 8, 0]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("set!"),
                                                            sym("cur_k"),
                                                            [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_car", sym("kstk_ovf")]], 3]
                                                        ],
                                                        [sym("set!"), sym("kstk_ovf"), [sym("call"), "rt_b_cdr", sym("kstk_ovf")]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("cur_q"), [sym("call"), "rt_b_car", sym("qstk")]],
                                                [sym("set!"), sym("qstk"), [sym("call"), "rt_b_cdr", sym("qstk")]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("fkind"), 2],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            sym("dot_penult"),
                                                            [
                                                                sym("progn"),
                                                                [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_vdot"]],
                                                                [sym("ret"), [None]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("as_val"), 0],
                                                            [
                                                                sym("let"),
                                                                [[sym("rev"), sym("val"), [sym("call"), "rt_b_reverse", sym("ritems")]]],
                                                                [sym("set!"), sym("item"), [sym("call"), "rt_b_cons", sym("sym_veclit"), sym("rev")]]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("vcnt"), sym("i64"), 0], [sym("vc"), sym("val"), sym("ritems")]],
                                                                [
                                                                    sym("while"),
                                                                    [sym("=="), [sym("and"), [sym("val->i64"), sym("vc")], 7], 1],
                                                                    [sym("set!"), sym("vcnt"), [sym("+"), sym("vcnt"), 1]],
                                                                    [
                                                                        sym("set!"),
                                                                        sym("vc"),
                                                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vc")], 1]], 16]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("totb"), sym("i64"), [sym("+"), 16, [sym("*"), sym("vcnt"), 8]]],
                                                                        [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                                                        [sym("vi"), sym("i64"), [sym("-"), sym("vcnt"), 1]],
                                                                        [sym("vr"), sym("val"), sym("ritems")]
                                                                    ],
                                                                    [
                                                                        sym("store"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), sym("vp")],
                                                                        0,
                                                                        [sym("or"), [sym("shl"), sym("totb"), 8], 104]
                                                                    ],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("vp")], 8, sym("vcnt")],
                                                                    [
                                                                        sym("while"),
                                                                        [sym(">="), sym("vi"), 0],
                                                                        [
                                                                            sym("storex"),
                                                                            sym("val"),
                                                                            [sym("i64->ptr"), [sym("+"), sym("vp"), 16]],
                                                                            sym("vi"),
                                                                            8,
                                                                            0,
                                                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vr")], 1]], 8]
                                                                        ],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("vr"),
                                                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vr")], 1]], 16]
                                                                        ],
                                                                        [sym("set!"), sym("vi"), [sym("-"), sym("vi"), 1]]
                                                                    ],
                                                                    [sym("set!"), sym("item"), [sym("i64->val"), [sym("or"), sym("vp"), 5]]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            sym("dot_penult"),
                                                            [sym("=="), [sym("and"), [sym("val->i64"), sym("ritems")], 7], 1],
                                                            [sym("=="), [sym("and"), [sym("val->i64"), [sym("call"), "rt_b_cdr", sym("ritems")]], 7], 1],
                                                            [sym("=="), [sym("and"), [sym("val->i64"), [sym("call"), "rt_b_cddr", sym("ritems")]], 7], 1],
                                                            [
                                                                sym("=="),
                                                                [sym("val->i64"), [sym("call"), "rt_b_cadr", sym("ritems")]],
                                                                [sym("val->i64"), sym("sym_dot")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [sym("acc"), sym("val"), [sym("call"), "rt_b_car", sym("ritems")]],
                                                                [sym("rc"), sym("val"), [sym("call"), "rt_b_cddr", sym("ritems")]]
                                                            ],
                                                            [
                                                                sym("while"),
                                                                [sym("=="), [sym("and"), [sym("val->i64"), sym("rc")], 7], 1],
                                                                [
                                                                    sym("set!"),
                                                                    sym("acc"),
                                                                    [sym("call"), "rt_b_cons", [sym("call"), "rt_b_car", sym("rc")], sym("acc")]
                                                                ],
                                                                [sym("set!"), sym("rc"), [sym("call"), "rt_b_cdr", sym("rc")]]
                                                            ],
                                                            [sym("set!"), sym("item"), sym("acc")]
                                                        ],
                                                        [sym("set!"), sym("item"), [sym("call"), "rt_b_reverse", sym("ritems")]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("have_item"), 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("=="), sym("have_item"), 0],
                                            [sym("or"), [sym("=="), sym("c"), 34], [sym("=="), sym("c"), 124]]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("term"), sym("i64"), sym("c")],
                                                [sym("has_esc"), sym("i64"), 0],
                                                [sym("beg"), sym("i64"), [sym("+"), sym("idx"), 1]],
                                                [sym("j"), sym("i64"), [sym("+"), sym("idx"), 1]]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("slen")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("ch"),
                                                            sym("i64"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("j")]]
                                                        ]
                                                    ],
                                                    [sym("if"), [sym("=="), sym("ch"), sym("term")], [sym("break")]],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("ch"), 92],
                                                        [sym("progn"), [sym("set!"), sym("has_esc"), 1], [sym("set!"), sym("j"), [sym("+"), sym("j"), 2]]],
                                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">="), sym("j"), sym("slen")],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("term"), 34],
                                                        [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_ustr"]],
                                                        [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_ubar"]]
                                                    ],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("set!"), sym("idx"), [sym("+"), sym("j"), 1]],
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("=="), sym("term"), 124],
                                                    [sym("=="), sym("has_esc"), 0],
                                                    [sym("<="), [sym("-"), sym("j"), sym("beg")], 512]
                                                ],
                                                [
                                                    sym("set!"),
                                                    sym("item"),
                                                    [
                                                        sym("call"),
                                                        "rt_intern_buf_ptr",
                                                        [sym("+"), sym("base_p"), sym("beg")],
                                                        [sym("-"), sym("j"), sym("beg")]
                                                    ]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("sv"),
                                                            sym("val"),
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("has_esc"), 0],
                                                                [
                                                                    sym("call"),
                                                                    "rt_b_substring",
                                                                    sym("src"),
                                                                    [sym("fix-word"), [sym("shl"), sym("beg"), 3]],
                                                                    [sym("fix-word"), [sym("shl"), sym("j"), 3]]
                                                                ],
                                                                [sym("call"), "rt_w1s_pl_unesc", sym("src"), sym("beg"), sym("j")]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("term"), 34],
                                                        [sym("set!"), sym("item"), sym("sv")],
                                                        [sym("set!"), sym("item"), [sym("call"), "rt_b_string_to_symbol", sym("sv")]]
                                                    ]
                                                ]
                                            ],
                                            [sym("set!"), sym("have_item"), 1]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("have_item"), 0],
                                        [
                                            sym("let"),
                                            [[sym("beg"), sym("i64"), sym("idx")], [sym("j"), sym("i64"), sym("idx")]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("slen")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("ch"),
                                                            sym("i64"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("j")]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("!="),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("delim_p")], sym("ch")]],
                                                            0
                                                        ],
                                                        [sym("break")]
                                                    ],
                                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                                ]
                                            ],
                                            [sym("set!"), sym("idx"), sym("j")],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("alen"), sym("i64"), [sym("-"), sym("j"), sym("beg")]],
                                                    [sym("ap"), sym("i64"), [sym("+"), sym("base_p"), sym("beg")]],
                                                    [
                                                        sym("c0"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ap")], 0]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("=="), sym("alen"), 1], [sym("=="), [sym("or"), sym("c0"), 32], 116]],
                                                    [sym("progn"), [sym("set!"), sym("item"), [sym("true")]], [sym("set!"), sym("have_item"), 1]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), sym("have_item"), 0],
                                                        [sym("=="), sym("alen"), 3],
                                                        [sym("=="), [sym("or"), sym("c0"), 32], 110],
                                                        [
                                                            sym("=="),
                                                            [
                                                                sym("or"),
                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ap")], 1]],
                                                                32
                                                            ],
                                                            105
                                                        ],
                                                        [
                                                            sym("=="),
                                                            [
                                                                sym("or"),
                                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ap")], 2]],
                                                                32
                                                            ],
                                                            108
                                                        ]
                                                    ],
                                                    [sym("progn"), [sym("set!"), sym("item"), [None]], [sym("set!"), sym("have_item"), 1]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), sym("have_item"), 0],
                                                        [sym("=="), sym("alen"), 1],
                                                        [sym("=="), sym("c0"), 46]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [sym("set!"), sym("item"), sym("sym_dot")],
                                                        [sym("set!"), sym("is_dot"), 1],
                                                        [sym("set!"), sym("have_item"), 1]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("have_item"), 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("ni"), sym("i64"), 0], [sym("neg"), sym("i64"), 0], [sym("is_int"), sym("i64"), 1]],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("c0"), 45],
                                                            [
                                                                sym("if"),
                                                                [sym("<="), sym("alen"), 1],
                                                                [sym("set!"), sym("is_int"), 0],
                                                                [sym("progn"), [sym("set!"), sym("neg"), 1], [sym("set!"), sym("ni"), 1]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("is_int"), 0],
                                                            [
                                                                sym("let"),
                                                                [[sym("acc"), sym("i64"), 0]],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("ni"), sym("alen")],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("d"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("-"),
                                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ap")], sym("ni")]],
                                                                                    48
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]],
                                                                            [sym("progn"), [sym("set!"), sym("is_int"), 0], [sym("break")]]
                                                                        ],
                                                                        [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], sym("d")]],
                                                                        [sym("set!"), sym("ni"), [sym("+"), sym("ni"), 1]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("is_int"), 0],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<="), sym("alen"), 18],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("if"), [sym("!="), sym("neg"), 0], [sym("set!"), sym("acc"), [sym("-"), 0, sym("acc")]]],
                                                                            [sym("set!"), sym("item"), [sym("fix-word"), [sym("shl"), sym("acc"), 3]]],
                                                                            [sym("set!"), sym("have_item"), 1]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [
                                                                                [
                                                                                    sym("sub"),
                                                                                    sym("val"),
                                                                                    [
                                                                                        sym("call"),
                                                                                        "rt_b_substring",
                                                                                        sym("src"),
                                                                                        [sym("fix-word"), [sym("shl"), sym("beg"), 3]],
                                                                                        [sym("fix-word"), [sym("shl"), sym("j"), 3]]
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [sym("set!"), sym("item"), [sym("call"), "rt_b_string_to_number", sym("sub")]],
                                                                            [sym("set!"), sym("have_item"), 1]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [sym("=="), sym("have_item"), 0],
                                                                [
                                                                    sym("or"),
                                                                    [sym("u<="), [sym("-"), sym("c0"), 48], 9],
                                                                    [sym("=="), sym("c0"), 45],
                                                                    [sym("=="), sym("c0"), 43],
                                                                    [sym("=="), sym("c0"), 46]
                                                                ],
                                                                [sym("!="), [sym("call"), "rt_w1s_pl_is_fl", sym("ap"), sym("alen")], 0]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("sub"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_b_substring",
                                                                            sym("src"),
                                                                            [sym("fix-word"), [sym("shl"), sym("beg"), 3]],
                                                                            [sym("fix-word"), [sym("shl"), sym("j"), 3]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("set!"), sym("item"), [sym("call-rt"), "rt_b_f64", sym("sub")]],
                                                                [sym("set!"), sym("have_item"), 1]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("have_item"), 0],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("<="), sym("alen"), 512],
                                                                    [sym("set!"), sym("item"), [sym("call"), "rt_intern_buf_ptr", sym("ap"), sym("alen")]],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("sub"),
                                                                                sym("val"),
                                                                                [
                                                                                    sym("call"),
                                                                                    "rt_b_substring",
                                                                                    sym("src"),
                                                                                    [sym("fix-word"), [sym("shl"), sym("beg"), 3]],
                                                                                    [sym("fix-word"), [sym("shl"), sym("j"), 3]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [sym("set!"), sym("item"), [sym("call"), "rt_b_string_to_symbol", sym("sub")]]
                                                                    ]
                                                                ],
                                                                [sym("set!"), sym("have_item"), 1]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("val->i64"), sym("cur_q")], 7],
                                        [
                                            sym("let"),
                                            [[sym("qc"), sym("val"), sym("cur_q")]],
                                            [sym("set!"), sym("is_dot"), 0],
                                            [
                                                sym("while"),
                                                [sym("=="), [sym("and"), [sym("val->i64"), sym("qc")], 7], 1],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("qhead"), sym("val"), [sym("call"), "rt_b_car", sym("qc")]],
                                                        [sym("wrap"), sym("val"), [sym("call"), "rt_b_cons", sym("item"), [None]]]
                                                    ],
                                                    [sym("set!"), sym("item"), [sym("call"), "rt_b_cons", sym("qhead"), sym("wrap")]],
                                                    [sym("set!"), sym("qc"), [sym("call"), "rt_b_cdr", sym("qc")]]
                                                ]
                                            ],
                                            [sym("set!"), sym("cur_q"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("b8"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("cur_k"), 4], 0], 8, 0]],
                                            [
                                                sym("b4"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("!="), sym("is_dot"), 0], [sym("!="), [sym("and"), sym("cur_k"), 64], 0]],
                                                    4,
                                                    0
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("cur_k"), [sym("or"), [sym("and"), sym("cur_k"), 67], sym("b8"), sym("b4"), 64]]
                                    ],
                                    [sym("set!"), sym("cur_items"), [sym("call"), "rt_b_cons", sym("item"), sym("cur_items")]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("depth"), 0], [sym("!="), [sym("val->i64"), sym("cur_q")], 7]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_uncl"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [sym("tailcall"), "rt_b_reverse", sym("cur_items")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_parse_lisp",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), [sym("entry"), "rt_parse_lisp_val"]],
            [sym("tailcall"), "rt_w1s_parse_lisp_core", sym("s"), 1]
        ],
        [
            sym("routine"),
            "rt_parse_lisp",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w1s_parse_lisp_core", sym("s"), 0]
        ],
        [
            sym("routine"),
            "rt_w1s_spaces",
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
            [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]]],
                [
                    sym("memset"),
                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]],
                    32,
                    sym("n")
                ],
                [sym("ret"), sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_list_len",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("val->i64"), sym("v")]], [sym("n"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), sym("cur"), 7], 1],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]]
                    ]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_proper_list_p",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), sym("cur"), 7], 1],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]]
                    ]
                ],
                [sym("ret"), [sym("if"), [sym("=="), sym("cur"), 7], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_args_list",
            [[sym("forms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("forms")], 7], [sym("ret"), [None]]],
            [
                sym("let"),
                [
                    [sym("args"), sym("val"), [sym("call"), "rt_b_car", sym("forms")]],
                    [sym("rest"), sym("val"), [sym("call"), "rt_b_cdr", sym("forms")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("val->i64"), sym("rest")], 7],
                        [sym("=="), [sym("call"), "rt_w1s_proper_list_p", sym("args")], 0]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_cli_args"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("ret"), sym("args")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fmt_prog_push_rev",
            [
                [sym("items"), sym("val")],
                [sym("ind"), sym("i64")],
                [sym("sep"), sym("val")],
                [sym("stk"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("r"), sym("val"), [sym("call"), "rt_b_reverse", sym("items")]],
                    [sym("acc"), sym("val"), sym("stk")]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("r")], 7], 1],
                    [
                        sym("let*"),
                        [
                            [sym("itm"), sym("val"), [sym("call"), "rt_b_car", sym("r")]],
                            [
                                sym("job_val"),
                                sym("val"),
                                [sym("call"), "rt_b_cons", sym("itm"), [sym("fix-word"), [sym("shl"), sym("ind"), 3]]]
                            ],
                            [sym("job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 8], sym("job_val")]],
                            [sym("sep_val"), sym("val"), [sym("call"), "rt_b_cons", sym("sep"), [sym("i64->val"), 0]]],
                            [sym("sep_job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 0], sym("sep_val")]]
                        ],
                        [
                            sym("set!"),
                            sym("acc"),
                            [sym("call"), "rt_b_cons", sym("sep_job"), [sym("call"), "rt_b_cons", sym("job"), sym("acc")]]
                        ],
                        [sym("set!"), sym("r"), [sym("call"), "rt_b_cdr", sym("r")]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fmt_flat_list",
            [[sym("xs"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("acc"), sym("val"), [None]], [sym("cur"), sym("val"), sym("xs")]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("let*"),
                        [
                            [sym("el"), sym("val"), [sym("call"), "rt_b_car", sym("cur")]],
                            [sym("s"), sym("val"), [sym("call-rt"), "rt_b_format_sexp", sym("el")]],
                            [sym("nxt"), sym("val"), [sym("call"), "rt_b_cdr", sym("cur")]]
                        ],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("nxt")], 7], 1],
                            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("acc")]]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("tailcall"), "rt_w1s_str_join_rev", sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fmt_one_form",
            [[sym("form"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [
                        sym("k_defun"),
                        sym("val"),
                        [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_defun_k"]]
                    ],
                    [sym("k_let"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_let_k"]]],
                    [sym("k_if"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_if_k"]]],
                    [
                        sym("k_list"),
                        sym("val"),
                        [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_list_k"]]
                    ],
                    [
                        sym("k_catch"),
                        sym("val"),
                        [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_catch_k"]]
                    ],
                    [
                        sym("k_while"),
                        sym("val"),
                        [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_while_k"]]
                    ],
                    [
                        sym("k_progn"),
                        sym("val"),
                        [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_progn_k"]]
                    ],
                    [sym("k_and"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_and_k"]]],
                    [sym("k_or"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_or_k"]]],
                    [sym("init_pair"), sym("val"), [sym("call"), "rt_b_cons", sym("form"), [sym("i64->val"), 0]]],
                    [sym("init_job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 8], sym("init_pair")]],
                    [sym("stk"), sym("val"), [sym("call"), "rt_b_cons", sym("init_job"), [None]]],
                    [sym("out"), sym("val"), [None]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("stk")], 7], 1],
                    [sym("call-void"), "rt_w1s_sb_tick"],
                    [
                        sym("let*"),
                        [
                            [sym("top"), sym("val"), [sym("call"), "rt_b_car", sym("stk")]],
                            [sym("rem"), sym("val"), [sym("call"), "rt_b_cdr", sym("stk")]],
                            [sym("tag"), sym("i64"), [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_car", sym("top")]], 3]],
                            [sym("payload"), sym("val"), [sym("call"), "rt_b_cdr", sym("top")]],
                            [sym("v"), sym("val"), [sym("call"), "rt_b_car", sym("payload")]],
                            [
                                sym("ind"),
                                sym("i64"),
                                [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_cdr", sym("payload")]], 3]
                            ]
                        ],
                        [sym("set!"), sym("stk"), sym("rem")],
                        [
                            sym("if"),
                            [sym("=="), sym("tag"), 0],
                            [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("v"), sym("out")]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7], 1],
                                    [sym("=="), [sym("call"), "rt_w1s_proper_list_p", sym("v")], 0]
                                ],
                                [
                                    sym("set!"),
                                    sym("out"),
                                    [sym("call"), "rt_b_cons", [sym("call-rt"), "rt_b_format_sexp", sym("v")], sym("out")]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("hd"), sym("val"), [sym("call"), "rt_b_car", sym("v")]],
                                        [sym("n"), sym("i64"), [sym("call"), "rt_w1s_list_len", sym("v")]],
                                        [sym("handled"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_defun")]],
                                            [sym(">="), sym("n"), 4]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("nm"), sym("val"), [sym("call-rt"), "rt_b_format_sexp", [sym("call"), "rt_b_cadr", sym("v")]]],
                                                [sym("ps"), sym("val"), [sym("call"), "rt_b_cadr", [sym("call"), "rt_b_cdr", sym("v")]]],
                                                [sym("body"), sym("val"), [sym("call"), "rt_b_cddr", [sym("call"), "rt_b_cdr", sym("v")]]],
                                                [
                                                    sym("pstr"),
                                                    sym("val"),
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("val->i64"), sym("ps")], 7],
                                                        [sym("data"), "rt_d_w1s_fp_empty_p"],
                                                        [sym("call-rt"), "rt_b_format_sexp", sym("ps")]
                                                    ]
                                                ],
                                                [
                                                    sym("hdr"),
                                                    sym("val"),
                                                    [
                                                        sym("call"),
                                                        "rt_str_append2",
                                                        [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], [sym("data"), "rt_d_w1s_fp_defun_p"]],
                                                        [
                                                            sym("call"),
                                                            "rt_str_append2",
                                                            sym("nm"),
                                                            [sym("call"), "rt_str_append2", [sym("data"), "rt_d_sp"], sym("pstr")]
                                                        ]
                                                    ]
                                                ],
                                                [sym("bflat"), sym("val"), [sym("call"), "rt_w1s_fmt_flat_list", sym("body")]],
                                                [
                                                    sym("flat"),
                                                    sym("val"),
                                                    [
                                                        sym("call"),
                                                        "rt_str_append2",
                                                        sym("hdr"),
                                                        [
                                                            sym("call"),
                                                            "rt_str_append2",
                                                            [sym("data"), "rt_d_sp"],
                                                            [sym("call"), "rt_str_append2", sym("bflat"), [sym("data"), "rt_d_rparen"]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("flen"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("flat")], 2]], 8]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<="), [sym("+"), sym("flen"), sym("ind")], 88],
                                                [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("flat"), sym("out")]],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("nind"), sym("i64"), [sym("+"), sym("ind"), 2]],
                                                        [
                                                            sym("pad"),
                                                            sym("val"),
                                                            [
                                                                sym("call"),
                                                                "rt_str_append2",
                                                                [sym("data"), "rt_d_nl"],
                                                                [sym("call"), "rt_w1s_spaces", sym("nind")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("rp_job"),
                                                            sym("val"),
                                                            [
                                                                sym("call"),
                                                                "rt_b_cons",
                                                                [sym("i64->val"), 0],
                                                                [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], [sym("i64->val"), 0]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("set!"),
                                                        sym("stk"),
                                                        [
                                                            sym("call"),
                                                            "rt_w1s_fmt_prog_push_rev",
                                                            sym("body"),
                                                            sym("nind"),
                                                            sym("pad"),
                                                            [sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]
                                                        ]
                                                    ],
                                                    [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("hdr"), sym("out")]]
                                                ]
                                            ],
                                            [sym("set!"), sym("handled"), 1]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("handled"), 0],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("flat"), sym("val"), [sym("call-rt"), "rt_b_format_sexp", sym("v")]],
                                                [
                                                    sym("flen"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("flat")], 2]], 8]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<="), [sym("+"), sym("flen"), sym("ind")], 88],
                                                [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("flat"), sym("out")]],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("rp_job"),
                                                            sym("val"),
                                                            [
                                                                sym("call"),
                                                                "rt_b_cons",
                                                                [sym("i64->val"), 0],
                                                                [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], [sym("i64->val"), 0]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_let")]],
                                                            [sym(">="), sym("n"), 3],
                                                            [sym("=="), [sym("and"), [sym("val->i64"), [sym("call"), "rt_b_cadr", sym("v")]], 7], 1]
                                                        ],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [sym("bnds"), sym("val"), [sym("call"), "rt_b_cadr", sym("v")]],
                                                                [sym("body"), sym("val"), [sym("call"), "rt_b_cddr", sym("v")]],
                                                                [sym("bindind"), sym("i64"), [sym("+"), sym("ind"), 6]],
                                                                [sym("bodyind"), sym("i64"), [sym("+"), sym("ind"), 2]],
                                                                [
                                                                    sym("bpad"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        [sym("data"), "rt_d_nl"],
                                                                        [sym("call"), "rt_w1s_spaces", sym("bindind")]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("pad"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        [sym("data"), "rt_d_nl"],
                                                                        [sym("call"), "rt_w1s_spaces", sym("bodyind")]
                                                                    ]
                                                                ],
                                                                [sym("s1"), sym("val"), [sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                [
                                                                    sym("s2"),
                                                                    sym("val"),
                                                                    [sym("call"), "rt_w1s_fmt_prog_push_rev", sym("body"), sym("bodyind"), sym("pad"), sym("s1")]
                                                                ],
                                                                [sym("s3"), sym("val"), [sym("call"), "rt_b_cons", sym("rp_job"), sym("s2")]],
                                                                [
                                                                    sym("s4"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_w1s_fmt_prog_push_rev",
                                                                        [sym("call"), "rt_b_cdr", sym("bnds")],
                                                                        sym("bindind"),
                                                                        sym("bpad"),
                                                                        sym("s3")
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("b0"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        [sym("call"), "rt_b_car", sym("bnds")],
                                                                        [sym("fix-word"), [sym("shl"), sym("bindind"), 3]]
                                                                    ]
                                                                ],
                                                                [sym("b0_job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 8], sym("b0")]]
                                                            ],
                                                            [sym("set!"), sym("stk"), [sym("call"), "rt_b_cons", sym("b0_job"), sym("s4")]],
                                                            [
                                                                sym("set!"),
                                                                sym("out"),
                                                                [
                                                                    sym("call"),
                                                                    "rt_b_cons",
                                                                    [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], [sym("data"), "rt_d_w1s_fp_let_p"]],
                                                                    sym("out")
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("handled"), 1]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), sym("handled"), 0],
                                                            [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_if")]],
                                                            [sym("or"), [sym("=="), sym("n"), 3], [sym("=="), sym("n"), 4]]
                                                        ],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [sym("tst"), sym("val"), [sym("call"), "rt_b_cadr", sym("v")]],
                                                                [sym("thn"), sym("val"), [sym("call"), "rt_b_cadr", [sym("call"), "rt_b_cdr", sym("v")]]],
                                                                [sym("r3"), sym("val"), [sym("call"), "rt_b_cddr", [sym("call"), "rt_b_cdr", sym("v")]]],
                                                                [
                                                                    sym("pad"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        [sym("data"), "rt_d_nl"],
                                                                        [sym("call"), "rt_w1s_spaces", [sym("+"), sym("ind"), 2]]
                                                                    ]
                                                                ],
                                                                [sym("s1"), sym("val"), [sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                [sym("s2"), sym("val"), sym("s1")]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("and"), [sym("val->i64"), sym("r3")], 7], 1],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [
                                                                            sym("alt_job"),
                                                                            sym("val"),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                [sym("i64->val"), 8],
                                                                                [
                                                                                    sym("call"),
                                                                                    "rt_b_cons",
                                                                                    [sym("call"), "rt_b_car", sym("r3")],
                                                                                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 2], 3]]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("pad_job"),
                                                                            sym("val"),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                [sym("i64->val"), 0],
                                                                                [sym("call"), "rt_b_cons", sym("pad"), [sym("i64->val"), 0]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("set!"),
                                                                        sym("s2"),
                                                                        [sym("call"), "rt_b_cons", sym("pad_job"), [sym("call"), "rt_b_cons", sym("alt_job"), sym("s1")]]
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [
                                                                        sym("thn_job"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            [sym("i64->val"), 8],
                                                                            [
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                sym("thn"),
                                                                                [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 2], 3]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("pad_job"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            [sym("i64->val"), 0],
                                                                            [sym("call"), "rt_b_cons", sym("pad"), [sym("i64->val"), 0]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("tst_job"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            [sym("i64->val"), 8],
                                                                            [
                                                                                sym("call"),
                                                                                "rt_b_cons",
                                                                                sym("tst"),
                                                                                [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 4], 3]]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("set!"),
                                                                    sym("stk"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        sym("tst_job"),
                                                                        [sym("call"), "rt_b_cons", sym("pad_job"), [sym("call"), "rt_b_cons", sym("thn_job"), sym("s2")]]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("set!"),
                                                                    sym("out"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], [sym("data"), "rt_d_w1s_fp_if_p"]],
                                                                        sym("out")
                                                                    ]
                                                                ],
                                                                [sym("set!"), sym("handled"), 1]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("and"),
                                                            [sym("=="), sym("handled"), 0],
                                                            [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_while")]],
                                                            [sym(">="), sym("n"), 3]
                                                        ],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [sym("wcond"), sym("val"), [sym("call"), "rt_b_cadr", sym("v")]],
                                                                [sym("body"), sym("val"), [sym("call"), "rt_b_cddr", sym("v")]],
                                                                [sym("nind"), sym("i64"), [sym("+"), sym("ind"), 2]],
                                                                [
                                                                    sym("pad"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_str_append2",
                                                                        [sym("data"), "rt_d_nl"],
                                                                        [sym("call"), "rt_w1s_spaces", sym("nind")]
                                                                    ]
                                                                ],
                                                                [sym("s1"), sym("val"), [sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                [
                                                                    sym("s2"),
                                                                    sym("val"),
                                                                    [sym("call"), "rt_w1s_fmt_prog_push_rev", sym("body"), sym("nind"), sym("pad"), sym("s1")]
                                                                ],
                                                                [
                                                                    sym("cjob"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_b_cons",
                                                                        [sym("i64->val"), 8],
                                                                        [
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            sym("wcond"),
                                                                            [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 7], 3]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("stk"), [sym("call"), "rt_b_cons", sym("cjob"), sym("s2")]],
                                                            [
                                                                sym("set!"),
                                                                sym("out"),
                                                                [
                                                                    sym("call"),
                                                                    "rt_b_cons",
                                                                    [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], [sym("data"), "rt_d_w1s_fp_while_p"]],
                                                                    sym("out")
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("handled"), 1]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("handled"), 0],
                                                        [
                                                            sym("let"),
                                                            [[sym("is_blk"), sym("i64"), 0]],
                                                            [
                                                                sym("if"),
                                                                [
                                                                    sym("or"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_list")]],
                                                                        [sym(">="), sym("n"), 4]
                                                                    ],
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_catch")]],
                                                                        [sym(">="), sym("n"), 2]
                                                                    ],
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_progn")]],
                                                                        [sym(">="), sym("n"), 2]
                                                                    ],
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_and")]],
                                                                        [sym(">="), sym("n"), 3]
                                                                    ],
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_or")]],
                                                                        [sym(">="), sym("n"), 3]
                                                                    ]
                                                                ],
                                                                [sym("set!"), sym("is_blk"), 1]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), sym("is_blk"), 0],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [sym("nind"), sym("i64"), [sym("+"), sym("ind"), 2]],
                                                                        [
                                                                            sym("pad"),
                                                                            sym("val"),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_str_append2",
                                                                                [sym("data"), "rt_d_nl"],
                                                                                [sym("call"), "rt_w1s_spaces", sym("nind")]
                                                                            ]
                                                                        ],
                                                                        [sym("s1"), sym("val"), [sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                                                        [sym("bname"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("hd")]]
                                                                    ],
                                                                    [
                                                                        sym("set!"),
                                                                        sym("stk"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w1s_fmt_prog_push_rev",
                                                                            [sym("call"), "rt_b_cdr", sym("v")],
                                                                            sym("nind"),
                                                                            sym("pad"),
                                                                            sym("s1")
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("set!"),
                                                                        sym("out"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_b_cons",
                                                                            [sym("call"), "rt_str_append2", [sym("data"), "rt_d_lparen"], sym("bname")],
                                                                            sym("out")
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("flat"), sym("out")]]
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
                [sym("tailcall"), "rt_w1s_str_join_rev", sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_format_program",
            [[sym("forms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("let"),
                    [[sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("slim"), 0], [sym("u<="), [sym("fp-get")], sym("slim")]],
                        [sym("call-void"), "rt_sb_stack_err"]
                    ]
                ]
            ],
            [sym("call-void"), "rt_w1s_sb_tick"],
            [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("forms")], 7],
                [sym("ret"), [sym("data"), "rt_d_empty"]]
            ],
            [
                sym("let"),
                [[sym("cur"), sym("val"), sym("forms")], [sym("acc"), sym("val"), [None]]],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [sym("call-void"), "rt_w1s_sb_tick"],
                    [
                        sym("let*"),
                        [
                            [sym("f"), sym("val"), [sym("call"), "rt_b_car", sym("cur")]],
                            [sym("nxt"), sym("val"), [sym("call"), "rt_b_cdr", sym("cur")]],
                            [sym("fstr"), sym("val"), [sym("call"), "rt_w1s_fmt_one_form", sym("f")]]
                        ],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("fstr"), sym("acc")]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("nxt")], 7], 1],
                            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_w1s_fp_nl2"], sym("acc")]]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("val->i64"), sym("cur")], 7],
                    [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                ],
                [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_w1s_fp_nl"], sym("acc")]],
                [sym("tailcall"), "rt_w1s_str_join_rev", sym("acc")]
            ]
        ]
    ]

# Returns Wave 1 System CLI entry helpers for loading file/source arguments and emitting
# formatted S-exp, raw string, binary ELF, or hex-decoded ELF outputs.
def xa_air_rt_w1s_cli_routines():
    return [
        [
            sym("routine"),
            "rt_cli_file_arg",
            [[sym("path_cstr"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("p"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("path_cstr")]]],
                [sym("tailcall"), "rt_b_read_file", sym("p")]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_aln_file_arg",
            [[sym("path_cstr"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("path_cstr")]],
                    [sym("src"), sym("val"), [sym("call"), "rt_b_read_file", sym("p")]]
                ],
                [sym("tailcall"), "rt_parse_lisp", sym("src")]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_aln_manifest_val",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("content"), sym("val"), [sym("call"), "rt_b_read_file", sym("path")]],
                    [
                        sym("slen"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("content")], 2]], 8]
                    ],
                    [sym("pos"), sym("i64"), 0],
                    [sym("acc"), sym("val"), [None]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("slen")],
                    [
                        sym("let*"),
                        [
                            [sym("base"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("content")], 2], 16]],
                            [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("base")]],
                            [sym("eol"), sym("i64"), sym("pos")]
                        ],
                        [
                            sym("while"),
                            [
                                sym("and"),
                                [sym("<"), sym("eol"), sym("slen")],
                                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), sym("eol")]], 10]
                            ],
                            [sym("set!"), sym("eol"), [sym("+"), sym("eol"), 1]]
                        ],
                        [
                            sym("let"),
                            [[sym("ls"), sym("i64"), sym("pos")], [sym("le"), sym("i64"), sym("eol")]],
                            [
                                sym("set!"),
                                sym("pos"),
                                [sym("if"), [sym("<"), sym("eol"), sym("slen")], [sym("+"), sym("eol"), 1], sym("eol")]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("ls"), sym("le")],
                                [
                                    sym("let"),
                                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), sym("ls")]]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("c"), 32], [sym("=="), sym("c"), 9], [sym("=="), sym("c"), 13]],
                                        [sym("set!"), sym("ls"), [sym("+"), sym("ls"), 1]],
                                        [sym("break")]
                                    ]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym(">"), sym("le"), sym("ls")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("c"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), [sym("-"), sym("le"), 1]]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("c"), 32], [sym("=="), sym("c"), 9], [sym("=="), sym("c"), 13]],
                                        [sym("set!"), sym("le"), [sym("-"), sym("le"), 1]],
                                        [sym("break")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("<"), sym("ls"), sym("le")],
                                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), sym("ls")]], 35]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("fname"),
                                            sym("val"),
                                            [
                                                sym("call"),
                                                "rt_b_substring",
                                                sym("content"),
                                                [sym("fix-word"), [sym("shl"), sym("ls"), 3]],
                                                [sym("fix-word"), [sym("shl"), sym("le"), 3]]
                                            ]
                                        ],
                                        [sym("fsrc"), sym("val"), [sym("call"), "rt_b_read_file", sym("fname")]],
                                        [sym("forms"), sym("val"), [sym("call"), "rt_parse_lisp", sym("fsrc")]]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("=="), [sym("and"), [sym("val->i64"), sym("forms")], 7], 1],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("pobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("forms")], 1]],
                                                [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pobj")], 8]],
                                                [sym("tl"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pobj")], 16]]
                                            ],
                                            [sym("set!"), sym("forms"), sym("tl")],
                                            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("hd"), sym("acc")]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_b_reverse", sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_aln_manifest",
            [[sym("path_cstr"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("p"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("path_cstr")]]],
                [sym("tailcall"), "rt_cli_aln_manifest_val", sym("p")]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_cstr_eq_str",
            [[sym("cstr"), sym("i64")], [sym("s"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("cstr"), 0], [sym("ret"), 0]],
            [
                sym("let*"),
                [
                    [sym("sobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sobj")], 8]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sobj"), 16]]],
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [
                        sym("let"),
                        [[sym("cc"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("cp"), sym("i")]]]],
                        [
                            sym("if"),
                            [sym("!="), sym("cc"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]]],
                            [sym("ret"), 0]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("cp"), sym("slen")]], 0],
                    [sym("ret"), 1],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_validate_u64",
            [[sym("val_cstr"), sym("i64")], [sym("max_v"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("val_cstr"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("val_cstr")]],
                    [sym("acc"), sym("i64"), 0],
                    [sym("n"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("n")]]]],
                        [sym("if"), [sym("=="), sym("c"), 0], [sym("break")]],
                        [sym("if"), [sym("or"), [sym("<"), sym("c"), 48], [sym(">"), sym("c"), 57]], [sym("ret"), 0]],
                        [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]],
                        [sym("if"), [sym(">"), sym("n"), 18], [sym("ret"), 0]],
                        [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10], [sym("-"), sym("c"), 48]]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("n"), 0], [sym("u>"), sym("acc"), sym("max_v")]],
                    [sym("ret"), 0],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_validate_int",
            [[sym("val_cstr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("val_cstr"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("val_cstr")]], [sym("i"), sym("i64"), 0]],
                [
                    sym("let"),
                    [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("c0"), 45], [sym("=="), sym("c0"), 43]],
                        [sym("set!"), sym("i"), 1]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("start"), sym("i64"), sym("i")]],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]]],
                            [sym("if"), [sym("=="), sym("c"), 0], [sym("break")]],
                            [sym("if"), [sym("or"), [sym("<"), sym("c"), 48], [sym(">"), sym("c"), 57]], [sym("ret"), 0]],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("if"), [sym(">"), sym("i"), sym("start")], [sym("ret"), 1], [sym("ret"), 0]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_vcf_die_missing",
            [[sym("flag_cstr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_err"]],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_miss"]],
            [sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("flag_cstr")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_miss2"]],
            [sym("sys-void"), sym("exit_group"), 2],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_cli_vcf_die_invalid",
            [[sym("flag_cstr"), sym("i64")], [sym("val_cstr"), sym("i64")], [sym("detail"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_err"]],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_inv"]],
            [sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("val_cstr")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_inv2"]],
            [sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("flag_cstr")],
            [sym("call-void"), "rt_write_cstr", 2, sym("detail")],
            [sym("sys-void"), sym("exit_group"), 2],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_cli_vcf_die_unknown",
            [[sym("flag_cstr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_err"]],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_unk"]],
            [sym("call-void"), "rt_prof_write_cstr_raw", 2, sym("flag_cstr")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_vcf_unk2"]],
            [sym("sys-void"), sym("exit_group"), 2],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_cli_is_val_flag",
            [[sym("arg"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_call"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_arg"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_args"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_filearg"]],
                    0
                ],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_filearg2"]],
                    0
                ],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_alnfile"]],
                    0
                ],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_alnman"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_out"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_outelf"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_outhex"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_jitaln"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_rinit"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_rstep"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_rreply"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_tsep"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_sfile"]], 0],
                [sym("ret"), 1]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_cli_is_bool_flag",
            [[sym("arg"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_raw"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_fmtp"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_gcst"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_prof"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_profj"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_sbw"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_compd"]], 0],
                [sym("ret"), 1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_notc"]], 0],
                [sym("ret"), 1]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_cli_validate_flags",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("argc"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0]
                    ],
                    [
                        sym("argv"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0]
                    ],
                    [sym("i"), sym("i64"), 1]
                ],
                [sym("if"), [sym("=="), sym("argv"), 0], [sym("ret")]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("let"),
                        [[sym("arg"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]],
                        [sym("if"), [sym("=="), sym("arg"), 0], [sym("break")]],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_dd"]], 0],
                            [sym("ret")]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_gcsz"]], 0],
                                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_gcth"]], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("i"), sym("argc")],
                                    [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                [
                                    sym("let"),
                                    [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("call"), "rt_cli_validate_u64", sym("v"), 4294967296], 0],
                                        [
                                            sym("call-void"),
                                            "rt_cli_vcf_die_invalid",
                                            sym("arg"),
                                            sym("v"),
                                            [sym("data"), "rt_d_w1s_vcf_invgc"]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_s"]], 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("i"), sym("argc")],
                                    [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                [
                                    sym("let"),
                                    [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("call"), "rt_cli_validate_u64", sym("v"), 1099511627776], 0],
                                        [
                                            sym("call-void"),
                                            "rt_cli_vcf_die_invalid",
                                            sym("arg"),
                                            sym("v"),
                                            [sym("data"), "rt_d_w1s_vcf_invs"]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_bench"]], 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("i"), sym("argc")],
                                    [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                [
                                    sym("let"),
                                    [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("call"), "rt_cli_validate_u64", sym("v"), 4294967295], 0],
                                        [
                                            sym("call-void"),
                                            "rt_cli_vcf_die_invalid",
                                            sym("arg"),
                                            sym("v"),
                                            [sym("data"), "rt_d_w1s_vcf_invb"]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_intarg"]], 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("i"), sym("argc")],
                                    [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                [
                                    sym("let"),
                                    [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8, 0]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("call"), "rt_cli_validate_int", sym("v")], 0],
                                        [
                                            sym("call-void"),
                                            "rt_cli_vcf_die_invalid",
                                            sym("arg"),
                                            sym("v"),
                                            [sym("data"), "rt_d_w1s_vcf_invint"]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_cli_is_val_flag", sym("arg")], 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("i"), sym("argc")],
                                    [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_cli_is_bool_flag", sym("arg")], 0],
                            [sym("progn"), [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]], [sym("continue")]]
                        ],
                        [sym("call-void"), "rt_cli_vcf_die_unknown", sym("arg")],
                        [sym("break")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_repl_cstr_eq",
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("pa"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
                    [sym("pb"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [sym("ca"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pa"), sym("i")]]],
                            [sym("cb"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pb"), sym("i")]]]
                        ],
                        [sym("if"), [sym("!="), sym("ca"), sym("cb")], [sym("ret"), 0]],
                        [sym("if"), [sym("=="), sym("ca"), 0], [sym("ret"), 1]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_repl_readline",
            [
                [sym("fd"), sym("i64")],
                [sym("line_buf"), sym("i64")],
                [sym("in_buf"), sym("i64")],
                [sym("st_ptr"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("line_buf")]],
                    [sym("ip"), sym("ptr"), [sym("i64->ptr"), sym("in_buf")]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("st_ptr")]],
                    [sym("n"), sym("i64"), 0],
                    [sym("got"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [sym("pos"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0]],
                            [sym("end_i"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8]],
                            [sym("ch"), sym("i64"), -1]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("pos"), sym("end_i")],
                            [
                                sym("progn"),
                                [sym("set!"), sym("ch"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ip"), sym("pos")]]],
                                [sym("store"), sym("i64"), sym("sp"), 0, [sym("+"), sym("pos"), 1]]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("in_buf"), 65536]]],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [sym("if"), [sym("<="), sym("rc"), 0], [sym("break")]],
                                    [sym("store"), sym("i64"), sym("sp"), 8, sym("rc")],
                                    [sym("set!"), sym("ch"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ip"), 0]]],
                                    [sym("store"), sym("i64"), sym("sp"), 0, 1],
                                    [sym("break")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("ch"), 0],
                            [sym("if"), [sym("=="), sym("got"), 0], [sym("ret"), -1], [sym("break")]]
                        ],
                        [sym("set!"), sym("got"), 1],
                        [sym("if"), [sym("=="), sym("ch"), 10], [sym("break")]],
                        [
                            sym("if"),
                            [sym("<"), sym("n"), 65534],
                            [
                                sym("progn"),
                                [sym("store"), sym("i8"), sym("lp"), sym("n"), [sym("trunc"), sym("i8"), sym("ch")]],
                                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym(">"), sym("n"), 0],
                        [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), [sym("-"), sym("n"), 1]]],
                            13
                        ]
                    ],
                    [sym("set!"), sym("n"), [sym("-"), sym("n"), 1]]
                ],
                [sym("store"), sym("i8"), sym("lp"), sym("n"), [sym("trunc"), sym("i8"), 0]],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_run_repl",
            [
                [sym("init_cstr"), sym("i64")],
                [sym("step_cstr"), sym("i64")],
                [sym("reply_cstr"), sym("i64")],
                [sym("tsep_cstr"), sym("i64")],
                [sym("sfile_cstr"), sym("i64")],
                [sym("raw_flag"), sym("i64")]
            ],
            sym("->"),
            None,
            [
                sym("let"),
                [[sym("etab"), sym("i64"), [sym("sym-addr"), "xa_exports_table"]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("init_cstr"), 0], [sym("=="), sym("step_cstr"), 0]],
                    [sym("progn"), [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_bad_call"]], [sym("ret")]]
                ],
                [
                    sym("let"),
                    [
                        [sym("init_clo"), sym("val"), [sym("call"), "rt_find_export", sym("etab"), sym("init_cstr")]],
                        [sym("step_clo"), sym("val"), [sym("call"), "rt_find_export", sym("etab"), sym("step_cstr")]],
                        [
                            sym("reply_clo"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("!="), sym("reply_cstr"), 0],
                                [sym("call"), "rt_find_export", sym("etab"), sym("reply_cstr")],
                                [None]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), [sym("val->i64"), sym("init_clo")], 0],
                            [sym("=="), [sym("val->i64"), sym("step_clo")], 0],
                            [sym("and"), [sym("!="), sym("reply_cstr"), 0], [sym("=="), [sym("val->i64"), sym("reply_clo")], 0]]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_bad_call"]], [sym("ret")]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("state"), sym("val"), [sym("call"), "rt_apply_list", sym("init_clo"), [None]]],
                            [sym("fd"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("sfile_cstr"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("fd"), [sym("sys"), sym("openat"), -100, sym("sfile_cstr"), 0, 0]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("fd"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret")]]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("line_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                [sym("turn_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 1048576, 0]],
                                [sym("in_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                                [sym("rb_st_addr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("turn_num"), sym("i64"), 0],
                                [sym("eof_flag"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("<="), sym("line_buf"), 0],
                                    [sym("<="), sym("turn_buf"), 0],
                                    [sym("<="), sym("in_buf"), 0]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym(">"), sym("line_buf"), 0],
                                        [sym("sys-void"), sym("munmap"), sym("line_buf"), 65536]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("turn_buf"), 0],
                                        [sym("sys-void"), sym("munmap"), sym("turn_buf"), 1048576]
                                    ],
                                    [sym("if"), [sym(">"), sym("in_buf"), 0], [sym("sys-void"), sym("munmap"), sym("in_buf"), 65536]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sfile_cstr"), 0], [sym(">="), sym("fd"), 0]],
                                        [sym("sys-void"), sym("close"), sym("fd")]
                                    ],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret")]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rb_st_addr")], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rb_st_addr")], 8, 0],
                            [
                                sym("while"),
                                [sym("=="), sym("eof_flag"), 0],
                                [
                                    sym("let"),
                                    [[sym("tlen"), sym("i64"), 0]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("tsep_cstr"), 0],
                                        [
                                            sym("while"),
                                            [sym("=="), 1, 1],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("rlen"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_cli_repl_readline", sym("fd"), sym("line_buf"), sym("in_buf"), sym("rb_st_addr")]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("<"), sym("rlen"), 0],
                                                    [sym("progn"), [sym("set!"), sym("eof_flag"), 1], [sym("break")]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("call"), "rt_cli_repl_cstr_eq", sym("line_buf"), sym("tsep_cstr")], 0],
                                                    [sym("break")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("tlen"), 0],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("tlen"), 1048570],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("store"),
                                                                sym("i8"),
                                                                [sym("i64->ptr"), sym("turn_buf")],
                                                                sym("tlen"),
                                                                [sym("trunc"), sym("i8"), 10]
                                                            ],
                                                            [sym("set!"), sym("tlen"), [sym("+"), sym("tlen"), 1]]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">"), sym("rlen"), 0], [sym("<"), [sym("+"), sym("tlen"), sym("rlen")], 1048570]],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("memcpy"),
                                                            [sym("i64->ptr"), [sym("+"), sym("turn_buf"), sym("tlen")]],
                                                            [sym("i64->ptr"), sym("line_buf")],
                                                            sym("rlen")
                                                        ],
                                                        [sym("set!"), sym("tlen"), [sym("+"), sym("tlen"), sym("rlen")]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("rlen"),
                                                    sym("i64"),
                                                    [sym("call"), "rt_cli_repl_readline", sym("fd"), sym("line_buf"), sym("in_buf"), sym("rb_st_addr")]
                                                ]
                                            ],
                                            [sym("if"), [sym("<"), sym("rlen"), 0], [sym("break")]],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("rlen"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("memcpy"), [sym("i64->ptr"), sym("turn_buf")], [sym("i64->ptr"), sym("line_buf")], sym("rlen")],
                                                    [sym("set!"), sym("tlen"), sym("rlen")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("eof_flag"), 0], [sym("=="), sym("tlen"), 0]],
                                        [sym("break")]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("turn_buf")]],
                                            [sym("s"), sym("i64"), 0],
                                            [sym("e"), sym("i64"), sym("tlen")]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("s"), sym("e")],
                                            [
                                                sym("let"),
                                                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), sym("s")]]]],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("=="), sym("c"), 32],
                                                        [sym("=="), sym("c"), 9],
                                                        [sym("=="), sym("c"), 10],
                                                        [sym("=="), sym("c"), 13]
                                                    ],
                                                    [sym("set!"), sym("s"), [sym("+"), sym("s"), 1]],
                                                    [sym("break")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("while"),
                                            [sym(">"), sym("e"), sym("s")],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("c"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("-"), sym("e"), 1]]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("=="), sym("c"), 32],
                                                        [sym("=="), sym("c"), 9],
                                                        [sym("=="), sym("c"), 10],
                                                        [sym("=="), sym("c"), 13]
                                                    ],
                                                    [sym("set!"), sym("e"), [sym("-"), sym("e"), 1]],
                                                    [sym("break")]
                                                ]
                                            ]
                                        ],
                                        [sym("if"), [sym(">="), sym("s"), sym("e")], [sym("continue")]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("tsep_cstr"), 0],
                                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), sym("s")]], 35]
                                            ],
                                            [sym("continue")]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("-"), sym("e"), sym("s")], 4],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("c0"),
                                                        sym("i64"),
                                                        [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), sym("s")]], 32]
                                                    ],
                                                    [
                                                        sym("c1"),
                                                        sym("i64"),
                                                        [
                                                            sym("or"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("+"), sym("s"), 1]]],
                                                            32
                                                        ]
                                                    ],
                                                    [
                                                        sym("c2"),
                                                        sym("i64"),
                                                        [
                                                            sym("or"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("+"), sym("s"), 2]]],
                                                            32
                                                        ]
                                                    ],
                                                    [
                                                        sym("c3"),
                                                        sym("i64"),
                                                        [
                                                            sym("or"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("+"), sym("s"), 3]]],
                                                            32
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), sym("c2"), 105],
                                                        [sym("=="), sym("c3"), 116],
                                                        [
                                                            sym("or"),
                                                            [sym("and"), [sym("=="), sym("c0"), 113], [sym("=="), sym("c1"), 117]],
                                                            [sym("and"), [sym("=="), sym("c0"), 101], [sym("=="), sym("c1"), 120]]
                                                        ]
                                                    ],
                                                    [sym("break")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("tstr"),
                                                    sym("val"),
                                                    [
                                                        sym("call"),
                                                        "rt_w1s_str_from_buf",
                                                        [sym("+"), sym("turn_buf"), sym("s")],
                                                        [sym("-"), sym("e"), sym("s")]
                                                    ]
                                                ],
                                                [sym("a1"), sym("val"), [sym("call"), "rt_b_cons", sym("state"), [None]]],
                                                [sym("a2"), sym("val"), [sym("call"), "rt_b_cons", sym("tstr"), sym("a1")]]
                                            ],
                                            [sym("set!"), sym("state"), [sym("call"), "rt_apply_list", sym("step_clo"), sym("a2")]],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("outv"),
                                                        sym("val"),
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("reply_cstr"), 0],
                                                            [sym("call"), "rt_apply_list", sym("reply_clo"), [sym("call"), "rt_b_cons", sym("state"), [None]]],
                                                            sym("state")
                                                        ]
                                                    ],
                                                    [
                                                        sym("outs"),
                                                        sym("val"),
                                                        [
                                                            sym("if"),
                                                            [sym("=="), [sym("and"), [sym("val->i64"), sym("outv")], 7], 2],
                                                            sym("outv"),
                                                            [sym("call"), "rt_b_format_sexp", sym("outv")]
                                                        ]
                                                    ]
                                                ],
                                                [sym("set!"), sym("turn_num"), [sym("+"), sym("turn_num"), 1]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("raw_flag"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_write_cstr", 1, sym("outs")],
                                                        [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_nl"]]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_w1s_turn_h1"]],
                                                        [sym("call-void"), "rt_prof_write_u64", 1, sym("turn_num")],
                                                        [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_w1s_turn_h2"]],
                                                        [sym("call-void"), "rt_write_cstr", 1, sym("outs")],
                                                        [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_w1s_turn_e1"]],
                                                        [sym("call-void"), "rt_prof_write_u64", 1, sym("turn_num")],
                                                        [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_w1s_turn_h2"]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("line_buf"), 65536],
                            [sym("sys-void"), sym("munmap"), sym("turn_buf"), 1048576],
                            [sym("sys-void"), sym("munmap"), sym("in_buf"), 65536],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("sfile_cstr"), 0], [sym(">="), sym("fd"), 0]],
                                [sym("sys-void"), sym("close"), sym("fd")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_run_comp_daemon",
            None,
            sym("->"),
            None,
            [
                sym("let*"),
                [
                    [sym("etab"), sym("i64"), [sym("sym-addr"), "xa_exports_table"]],
                    [
                        sym("npfx_clo"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_find_export",
                            sym("etab"),
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w1s_dmn_pfx"]], 2], 16]
                        ]
                    ],
                    [
                        sym("ncomp_clo"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_find_export",
                            sym("etab"),
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w1s_dmn_comp"]], 2], 16]
                        ]
                    ],
                    [
                        sym("neutral"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("val->i64"), sym("npfx_clo")], 0],
                                [sym("!="), [sym("val->i64"), sym("ncomp_clo")], 0]
                            ],
                            1,
                            0
                        ]
                    ],
                    [
                        sym("pfx_clo"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), sym("neutral"), 0],
                            sym("npfx_clo"),
                            [
                                sym("call"),
                                "rt_find_export",
                                sym("etab"),
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w1s_pfx_build"]], 2], 16]
                            ]
                        ]
                    ],
                    [
                        sym("comp_clo"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), sym("neutral"), 0],
                            sym("ncomp_clo"),
                            [
                                sym("call"),
                                "rt_find_export",
                                sym("etab"),
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w1s_comp_pfx"]], 2], 16]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), [sym("val->i64"), sym("pfx_clo")], 0],
                        [sym("=="), [sym("val->i64"), sym("comp_clo")], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_bad_call"]], [sym("ret")]]
                ],
                [
                    sym("let"),
                    [[sym("pfx"), sym("val"), [sym("call"), "rt_apply_list", sym("pfx_clo"), [None]]]],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [[sym("line"), sym("val"), [sym("call"), "rt_b_read_line"]]],
                            [sym("if"), [sym("=="), [sym("val->i64"), sym("line")], 7], [sym("break")]],
                            [
                                sym("let*"),
                                [
                                    [sym("lobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("line")], 2]],
                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lobj")], 8]]
                                ],
                                [sym("if"), [sym("<="), sym("slen"), 0], [sym("continue")]],
                                [
                                    sym("let*"),
                                    [
                                        [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("lobj"), 16]]],
                                        [sym("b0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), 0]]]
                                    ],
                                    [sym("if"), [sym("=="), sym("b0"), 113], [sym("break")]],
                                    [
                                        sym("let"),
                                        [
                                            [sym("is_man"), sym("i64"), [sym("if"), [sym("=="), sym("b0"), 109], 1, 0]],
                                            [sym("p1"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("p1"), sym("slen")],
                                            [
                                                sym("let"),
                                                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), sym("p1")]]]],
                                                [sym("if"), [sym("or"), [sym("=="), sym("c"), 9], [sym("=="), sym("c"), 32]], [sym("break")]],
                                                [sym("set!"), sym("p1"), [sym("+"), sym("p1"), 1]]
                                            ]
                                        ],
                                        [sym("if"), [sym(">="), sym("p1"), sym("slen")], [sym("continue")]],
                                        [
                                            sym("let"),
                                            [[sym("p2"), sym("i64"), [sym("+"), sym("p1"), 1]]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("p2"), sym("slen")],
                                                [
                                                    sym("let"),
                                                    [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), sym("p2")]]]],
                                                    [sym("if"), [sym("or"), [sym("=="), sym("c"), 9], [sym("=="), sym("c"), 32]], [sym("break")]],
                                                    [sym("set!"), sym("p2"), [sym("+"), sym("p2"), 1]]
                                                ]
                                            ],
                                            [sym("if"), [sym(">="), sym("p2"), sym("slen")], [sym("continue")]],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("src_path"),
                                                        sym("val"),
                                                        [
                                                            sym("call"),
                                                            "rt_b_substring",
                                                            sym("line"),
                                                            [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), 1], 3]],
                                                            [sym("fix-word"), [sym("shl"), sym("p2"), 3]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("out_path"),
                                                        sym("val"),
                                                        [
                                                            sym("call"),
                                                            "rt_b_substring",
                                                            sym("line"),
                                                            [sym("fix-word"), [sym("shl"), [sym("+"), sym("p2"), 1], 3]],
                                                            [sym("fix-word"), [sym("shl"), sym("slen"), 3]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("forms"),
                                                        sym("val"),
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("is_man"), 0],
                                                            [sym("call"), "rt_cli_aln_manifest_val", sym("src_path")],
                                                            [sym("call"), "rt_parse_lisp", [sym("call"), "rt_b_read_file", sym("src_path")]]
                                                        ]
                                                    ],
                                                    [sym("a1"), sym("val"), [sym("call"), "rt_b_cons", sym("pfx"), [None]]],
                                                    [sym("a2"), sym("val"), [sym("call"), "rt_b_cons", sym("forms"), sym("a1")]],
                                                    [sym("packed"), sym("val"), [sym("call"), "rt_apply_list", sym("comp_clo"), sym("a2")]],
                                                    [sym("_w"), sym("val"), [sym("call"), "rt_b_write_elf_raw", sym("out_path"), sym("packed")]]
                                                ],
                                                [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_w1s_ok_pfx"]],
                                                [sym("call-void"), "rt_write_cstr", 1, sym("out_path")],
                                                [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_nl"]]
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
            sym("routine"),
            "rt_cli_write_elf_hex",
            [[sym("path"), sym("val")], [sym("hex_str"), sym("val")]],
            sym("->"),
            None,
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("hex_str")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret")]]
            ],
            [
                sym("let*"),
                [
                    [sym("ho0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hex_str")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho0")], 8]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("slen"), 1], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("nbytes"), sym("i64"), [sym("shr"), sym("slen"), 1]],
                        [sym("raw"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("nbytes")]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("nbytes"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("hp"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("hex_str")], 2], 16]]
                                ],
                                [
                                    sym("dp"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("raw")], 2], 16]]
                                ],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nbytes")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("j"), sym("i64"), [sym("shl"), sym("i"), 1]],
                                        [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), sym("j")]]],
                                        [
                                            sym("c1"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), [sym("+"), sym("j"), 1]]]
                                        ],
                                        [sym("l0"), sym("i64"), [sym("or"), sym("c0"), 32]],
                                        [sym("l1"), sym("i64"), [sym("or"), sym("c1"), 32]],
                                        [
                                            sym("h0"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("and"), [sym(">="), sym("c0"), 48], [sym("<="), sym("c0"), 57]],
                                                [sym("-"), sym("c0"), 48],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">="), sym("l0"), 97], [sym("<="), sym("l0"), 102]],
                                                    [sym("-"), sym("l0"), 87],
                                                    -1
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("h1"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("and"), [sym(">="), sym("c1"), 48], [sym("<="), sym("c1"), 57]],
                                                [sym("-"), sym("c1"), 48],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">="), sym("l1"), 97], [sym("<="), sym("l1"), 102]],
                                                    [sym("-"), sym("l1"), 87],
                                                    -1
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<"), sym("h0"), 0], [sym("<"), sym("h1"), 0]],
                                        [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret")]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i8"),
                                        sym("dp"),
                                        sym("i"),
                                        [sym("trunc"), sym("i8"), [sym("or"), [sym("shl"), sym("h0"), 4], sym("h1")]]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("_wr"),
                                sym("val"),
                                [
                                    sym("call"),
                                    "rt_b_bytes_write_file",
                                    sym("raw"),
                                    sym("path"),
                                    [sym("fix-word"), [sym("shl"), 493, 3]]
                                ]
                            ]
                        ],
                        [sym("ret")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_cli_emit_result",
            [
                [sym("res"), sym("val")],
                [sym("raw_flag"), sym("i64")],
                [sym("out_cstr"), sym("i64")],
                [sym("outelf_cstr"), sym("i64")],
                [sym("outelfhex_cstr"), sym("i64")]
            ],
            sym("->"),
            None,
            [
                sym("if"),
                [sym("!="), sym("outelf_cstr"), 0],
                [
                    sym("let*"),
                    [
                        [sym("path"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("outelf_cstr")]],
                        [sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("res")], 7]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 1],
                        [
                            sym("let"),
                            [[sym("_w"), sym("val"), [sym("call"), "rt_b_write_elf_raw", sym("path"), sym("res")]]],
                            [sym("ret")]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("tg"), 2],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("_w"),
                                        sym("val"),
                                        [
                                            sym("call"),
                                            "rt_b_bytes_write_file",
                                            sym("res"),
                                            sym("path"),
                                            [sym("fix-word"), [sym("shl"), 493, 3]]
                                        ]
                                    ]
                                ],
                                [sym("ret")]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret")]]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("!="), sym("outelfhex_cstr"), 0],
                [
                    sym("let"),
                    [[sym("path"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("outelfhex_cstr")]]],
                    [sym("call-void"), "rt_cli_write_elf_hex", sym("path"), sym("res")],
                    [sym("ret")]
                ]
            ],
            [
                sym("if"),
                [sym("!="), sym("out_cstr"), 0],
                [
                    sym("let*"),
                    [
                        [sym("path"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("out_cstr")]],
                        [
                            sym("s"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), sym("raw_flag"), 2],
                                [sym("call"), "rt_b_format_program", sym("res")],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("raw_flag"), 0],
                                        [sym("=="), [sym("and"), [sym("val->i64"), sym("res")], 7], 2]
                                    ],
                                    sym("res"),
                                    [sym("call"), "rt_b_format_sexp", sym("res")]
                                ]
                            ]
                        ],
                        [
                            sym("_w"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_b_bytes_write_file",
                                sym("s"),
                                sym("path"),
                                [sym("fix-word"), [sym("shl"), 420, 3]]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("raw_flag"), 2],
                [
                    sym("let"),
                    [[sym("s"), sym("val"), [sym("call"), "rt_b_format_program", sym("res")]]],
                    [sym("call-void"), "rt_write_cstr", 1, sym("s")]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("raw_flag"), 0],
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("res")], 7], 2]
                    ],
                    [sym("call-void"), "rt_write_cstr", 1, sym("res")],
                    [
                        sym("let"),
                        [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("res")]]],
                        [sym("call-void"), "rt_write_cstr", 1, sym("s")],
                        [sym("call-void"), "rt_write_cstr", 1, [sym("data"), "rt_d_nl"]]
                    ]
                ]
            ]
        ]
    ]

# Returns Wave 1 System streaming subprocess pipe builtins (proc-spawn/write/read-line/wait)
# backed by a 64-slot generation-pinned process table and the shared dynamic line reader.
def xa_air_rt_w1s_proc_routines():
    return [
        [
            sym("routine"),
            "rt_w1s_proc_lock",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_proc_lock"]]]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                        [sym("if"), sym("ok"), [sym("break")]]
                    ],
                    [sym("spin-hint")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_proc_unlock",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_proc_lock"]], 0, 0]
        ],
        [
            sym("routine"),
            "rt_b_proc_spawn",
            [[sym("argv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("argv")], 7], 1],
                [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [
                    [sym("av_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2064]]],
                    [sym("cur"), sym("val"), sym("argv")],
                    [sym("argc"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("if"),
                        [sym(">="), sym("argc"), 256],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("elem"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
                        [
                            sym("storex"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("av_buf")],
                            sym("argc"),
                            8,
                            0,
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("elem")], 2], 16]
                        ],
                        [sym("set!"), sym("argc"), [sym("+"), sym("argc"), 1]],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("val->i64"), sym("cur")], 7],
                    [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                ],
                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], sym("argc"), 8, 0, 0],
                [
                    sym("let"),
                    [
                        [sym("slot_idx"), sym("i64"), -1],
                        [sym("handle_i"), sym("i64"), 0],
                        [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_proc_tab"]]
                    ],
                    [sym("call-void"), "rt_w1s_proc_lock"],
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 64],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 5]]], 0],
                                    0
                                ],
                                [sym("progn"), [sym("set!"), sym("slot_idx"), sym("i")], [sym("break")]]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("slot_idx"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_full"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("gp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_proc_generation"]]],
                            [sym("gen"), sym("i64"), [sym("load"), sym("i64"), sym("gp"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("u>="), sym("gen"), 281474976710655],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_full"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1]],
                        [sym("store"), sym("i64"), sym("gp"), 0, sym("gen")],
                        [sym("set!"), sym("handle_i"), [sym("or"), [sym("shl"), sym("gen"), 6], sym("slot_idx")]],
                        [
                            sym("let"),
                            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]]]],
                            [sym("store"), sym("i64"), sym("sp"), 0, -1],
                            [sym("store"), sym("i64"), sym("sp"), 8, 0],
                            [sym("store"), sym("i64"), sym("sp"), 16, -1],
                            [sym("store"), sym("i64"), sym("sp"), 24, -1]
                        ]
                    ],
                    [sym("call-void"), "rt_w1s_proc_unlock"],
                    [
                        sym("let*"),
                        [
                            [sym("p_in"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("p_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("r1"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p_in"), 524288]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("r1"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_lock"],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]],
                                    0,
                                    0
                                ],
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("r2"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p_out"), 524288]]],
                            [
                                sym("if"),
                                [sym("<"), sym("r2"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("sys-void"),
                                        sym("close"),
                                        [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 0]]
                                    ],
                                    [
                                        sym("sys-void"),
                                        sym("close"),
                                        [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 4]]
                                    ],
                                    [sym("call-void"), "rt_w1s_proc_lock"],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]],
                                        0,
                                        0
                                    ],
                                    [sym("call-void"), "rt_w1s_proc_unlock"],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("in_rd"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 0]]
                                ],
                                [
                                    sym("in_wr"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 4]]
                                ],
                                [
                                    sym("out_rd"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_out")], 0]]
                                ],
                                [
                                    sym("out_wr"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_out")], 4]]
                                ],
                                [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("pid"), 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("in_rd")],
                                    [sym("sys-void"), sym("close"), sym("in_wr")],
                                    [sym("sys-void"), sym("close"), sym("out_rd")],
                                    [sym("sys-void"), sym("close"), sym("out_wr")],
                                    [sym("call-void"), "rt_w1s_proc_lock"],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]],
                                        0,
                                        0
                                    ],
                                    [sym("call-void"), "rt_w1s_proc_unlock"],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("pid"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0]],
                                        [
                                            sym("envp"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                        ],
                                        [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]]
                                    ],
                                    [sym("call-void"), "rt_w1s_sig_dfl_child"],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("in_rd"), 0],
                                        [sym("sys-void"), sym("fcntl"), 0, 2, 0],
                                        [sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("out_wr"), 1],
                                        [sym("sys-void"), sym("fcntl"), 1, 2, 0],
                                        [sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0]
                                    ],
                                    [sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                                    [sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                                    [sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                                    [sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                                    [
                                        sym("let"),
                                        [[sym("has_slash"), sym("i64"), 0], [sym("clen"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [
                                                sym("and"),
                                                [sym("<"), sym("clen"), 480],
                                                [
                                                    sym("!="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                                    47
                                                ],
                                                [sym("set!"), sym("has_slash"), 1]
                                            ],
                                            [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("has_slash"), 0],
                                            [sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("clen"), 0],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("call-void"),
                                                        "rt_w1s_exec_try_pfx",
                                                        [sym("data"), "rt_d_w1s_usrbin"],
                                                        sym("cmd0"),
                                                        sym("pbuf"),
                                                        sym("av_buf"),
                                                        sym("envp")
                                                    ],
                                                    [
                                                        sym("call-void"),
                                                        "rt_w1s_exec_try_pfx",
                                                        [sym("data"), "rt_d_w1s_bin"],
                                                        sym("cmd0"),
                                                        sym("pbuf"),
                                                        sym("av_buf"),
                                                        sym("envp")
                                                    ],
                                                    [
                                                        sym("call-void"),
                                                        "rt_w1s_exec_try_pfx",
                                                        [sym("data"), "rt_d_w1s_usrlocbin"],
                                                        sym("cmd0"),
                                                        sym("pbuf"),
                                                        sym("av_buf"),
                                                        sym("envp")
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_pspawn_pre"]],
                                        [sym("call-void"), "rt_write_all", 2, sym("cmd0"), sym("clen")],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("has_slash"), 0],
                                            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_sexec_post2"]],
                                            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_w1s_sexec_post"]]
                                        ],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                                        [sym("sys-void"), sym("exit_group"), 127]
                                    ]
                                ]
                            ],
                            [sym("sys-void"), sym("close"), sym("in_rd")],
                            [sym("sys-void"), sym("close"), sym("out_wr")],
                            [sym("call-void"), "rt_w1s_proc_lock"],
                            [
                                sym("let"),
                                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]]]],
                                [sym("store"), sym("i64"), sym("sp"), 8, sym("pid")],
                                [sym("store"), sym("i64"), sym("sp"), 16, sym("in_wr")],
                                [sym("store"), sym("i64"), sym("sp"), 24, sym("out_rd")],
                                [sym("store"), sym("i64"), sym("sp"), 0, sym("handle_i")]
                            ],
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("handle_i"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_proc_write",
            [[sym("h"), sym("val")], [sym("data"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("let"),
                [
                    [sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]],
                    [sym("dw"), sym("i64"), [sym("val->i64"), sym("data")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3]]],
                    [
                        sym("if"),
                        [sym("<"), sym("hi"), 64],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sp"),
                                sym("ptr"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("hi"), 63], 5]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("dw"), 7],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_lock"],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w1s_proc_unlock"],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("old_fd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16]]],
                                    [sym("store"), sym("i64"), sym("sp"), 16, -1],
                                    [sym("call-void"), "rt_w1s_proc_unlock"],
                                    [sym("if"), [sym(">="), sym("old_fd"), 0], [sym("sys-void"), sym("close"), sym("old_fd")]],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("dw"), 7], 2],
                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                        ],
                        [sym("call-void"), "rt_w1s_proc_lock"],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16]]],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1s_proc_unlock"],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [
                                    sym("if"),
                                    [sym("<"), sym("dupfd"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("so"), sym("i64"), [sym("-"), sym("dw"), 2]],
                                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                                        [
                                            sym("rc"),
                                            sym("i64"),
                                            [sym("call"), "rt_w1s_write_all_chk", sym("dupfd"), [sym("+"), sym("so"), 16], sym("slen")]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("close"), sym("dupfd")],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("rc"), 0],
                                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                    ],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_proc_read_line",
            [[sym("h"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("let"),
                [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3]]],
                    [
                        sym("if"),
                        [sym("<"), sym("hi"), 64],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sp"),
                                sym("ptr"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("hi"), 63], 5]]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_proc_lock"],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24]]],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1s_proc_unlock"],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("shr"), sym("fd"), 32], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1s_proc_unlock"],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rl_toolarge"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [
                                    sym("if"),
                                    [sym("<"), sym("dupfd"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                                        0,
                                        [sym("+"), sym("dupfd"), 1]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("line"), sym("val"), [sym("call"), "rt_w1s_fd_read_line", sym("dupfd"), sym("hi")]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                        [sym("sys-void"), sym("close"), sym("dupfd")],
                                        [sym("ret"), sym("line")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_proc_wait",
            [[sym("h"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("let"),
                [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3]]],
                    [
                        sym("if"),
                        [sym("<"), sym("hi"), 64],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sp"),
                                sym("ptr"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("hi"), 63], 5]]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_proc_lock"],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0], sym("hi")],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("pid"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8]],
                                [sym("in_w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16]],
                                [sym("out_raw"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24]],
                                [
                                    sym("out_r"),
                                    sym("i64"),
                                    [sym("if"), [sym("<"), sym("out_raw"), 0], -1, [sym("and"), sym("out_raw"), 2147483647]]
                                ]
                            ],
                            [sym("store"), sym("i64"), sym("sp"), 0, -1],
                            [sym("store"), sym("i64"), sym("sp"), 8, 0],
                            [sym("store"), sym("i64"), sym("sp"), 16, -1],
                            [sym("store"), sym("i64"), sym("sp"), 24, -1],
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("if"), [sym(">="), sym("in_w"), 0], [sym("sys-void"), sym("close"), sym("in_w")]],
                            [
                                sym("if"),
                                [sym(">="), sym("out_r"), 0],
                                [
                                    sym("let"),
                                    [[sym("dbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2048]]]],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [
                                            sym("let"),
                                            [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("out_r"), sym("dbuf"), 2048]]],
                                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                            [sym("if"), [sym("<="), sym("rc"), 0], [sym("break")]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]], [sym("wrc"), sym("i64"), 0]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0, 0],
                                [
                                    sym("while"),
                                    [sym("=="), 1, 1],
                                    [sym("set!"), sym("wrc"), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0]],
                                    [sym("if"), [sym("!="), sym("wrc"), -4], [sym("break")]]
                                ],
                                [sym("if"), [sym(">="), sym("out_r"), 0], [sym("sys-void"), sym("close"), sym("out_r")]],
                                [sym("call-void"), "rt_w1s_proc_lock"],
                                [sym("store"), sym("i64"), sym("sp"), 0, 0],
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [
                                    sym("if"),
                                    [sym("<"), sym("wrc"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("status"),
                                            sym("i64"),
                                            [
                                                sym("and"),
                                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0]],
                                                65535
                                            ]
                                        ],
                                        [sym("sig"), sym("i64"), [sym("and"), sym("status"), 127]],
                                        [
                                            sym("code"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("sig"), 0],
                                                [sym("and"), [sym("shr"), sym("status"), 8], 255],
                                                [sym("+"), 128, sym("sig")]
                                            ]
                                        ]
                                    ],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("code"), 3]]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Public export concatenating all Wave 1 System Alien-S v2 routine groups for AIR runtime assembly.
def xa_air_rt_w1s_routines():
    return append(
        xa_air_rt_w1s_hof_routines(),
        xa_air_rt_w1s_gc_arena_routines(),
        xa_air_rt_w1s_os_io_routines(),
        xa_air_rt_w1s_unix_routines(),
        xa_air_rt_w1s_proc_routines(),
        xa_air_rt_w1s_lisp_io_routines(),
        xa_air_rt_w1s_cli_routines()
    )

