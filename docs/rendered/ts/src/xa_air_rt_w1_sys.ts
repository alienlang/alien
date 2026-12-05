// [Alien pure view (ts) | 11 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Classifies an ASCII byte as S-expression whitespace (2), delimiter (1), or atom byte (0). */
export function xaAirRtW1sDelimCode(b: unknown): unknown {
  if (((b === 32n) || (b === 9n) || (b === 10n) || (b === 13n))) {
    return 2n;
  } else if (((b === 40n) ||
    (b === 41n) ||
    (b === 59n) ||
    (b === 34n) ||
    (b === 39n) ||
    (b === 44n) ||
    (b === 96n))) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Builds the 256-byte parse-lisp delimiter classification LUT (rt_d_w1s_pl_delim) from 255 down to 0. */
export function xaAirRtW1sDelimBytesRev(b: unknown, acc: unknown): unknown {
  if ((b < 0n)) {
    return acc;
  } else {
    return xaAirRtW1sDelimBytesRev((b - 1n), cons(xaAirRtW1sDelimCode(b), acc));
  }
}

/**
 * Public export returning Wave 1 System static (data ...) forms: reader delimiter table,
 * parser/formatter keyword strings, and arena/apply/OS/exec error messages.
 */
export function xaAirRtW1sData(): unknown {
  return cons(
    [sym("data"), "rt_d_w1s_pl_delim", "raw", xaAirRtW1sDelimBytesRev(255n, null)],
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
      [sym("data"), "rt_d_w1s_fl_notc", "string", "--no-typecheck"],
      [sym("data"), "rt_d_w1s_fl_strict", "string", "--strict-types"],
      [sym("data"), "rt_d_w1s_env_syncexit", "string", "ALIEN_SYNC_EXIT="],
      [sym("data"), "rt_d_w1s_env_noprefault", "string", "ALIEN_NO_PREFAULT="]
    ]
  );
}

/**
 * Returns Wave 1 System closure allocation, funcall/apply (with >1030-arg streaming fast paths),
 * list helpers (c*r, member, assoc), and FBIP in-place reverse/vec-set routines.
 */
export function xaAirRtW1sHofRoutines(): unknown {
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
        [sym("or"), [sym("<"), sym("nenv"), 0n], [sym(">"), sym("nenv"), 67108864n]],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("totb"), sym("i64"), [sym("+"), 40n, [sym("*"), sym("nenv"), 8n]]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 32n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("fn_ptr")],
        [sym("store"), sym("i64"), sym("pp"), 16n, sym("arity")],
        [sym("store"), sym("i64"), sym("pp"), 24n, sym("nenv")],
        [sym("store"), sym("val"), sym("pp"), 32n, sym("self_val")],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nenv")],
            [sym("storex"), sym("val"), sym("pp"), sym("i"), 8n, 40n, [null]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 4n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_err_arity_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_err_arity"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_b_funcall",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("argc"), 1n], [sym("tailcall"), "rt_w1s_err_arity_val"]],
      [
        sym("let"),
        [[sym("clo"), sym("val"), [sym("load"), sym("val"), sym("argv"), 0n]]],
        [
          sym("tailcall"),
          "rt_call_clo",
          sym("clo"),
          [sym("-"), sym("argc"), 1n],
          [sym("+"), [sym("ptr->i64"), sym("argv")], 8n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_apply",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("argc"), 2n], [sym("tailcall"), "rt_w1s_err_arity_val"]],
      [
        sym("let*"),
        [
          [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
          [sym("clo"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("av")], 0n]],
          [
            sym("tail"),
            sym("val"),
            [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], [sym("-"), sym("argc"), 1n], 8n, 0n]
          ]
        ],
        [
          sym("tailcall"),
          "rt_w1s_apply",
          sym("clo"),
          sym("tail"),
          [sym("-"), sym("argc"), 2n],
          [sym("+"), sym("av"), 8n],
          1n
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
          [sym("!="), [sym("and"), sym("cw"), 7n], 4n],
          [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [
            [
              sym("entry"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cw"), 4n]], 8n]
            ]
          ],
          [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_add"]], [sym("ret"), 1n]],
          [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_mul"]], [sym("ret"), 2n]],
          [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_list"]], [sym("ret"), 3n]],
          [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_vec"]], [sym("ret"), 4n]],
          [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_append"]], [sym("ret"), 5n]],
          [sym("if"), [sym("=="), sym("entry"), [sym("sym-addr"), "rt_b_string_append"]], [sym("ret"), 6n]],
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
          [sym("ret"), 0n]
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
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cw"), sym("i64"), [sym("val->i64"), sym("clo")]]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("=="), [sym("and"), sym("cw"), 7n], 4n],
            [sym("u<="), sym("npfx"), 16n]
          ],
          [
            sym("let"),
            [
              [
                sym("arity"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cw"), 4n]], 16n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">="), sym("arity"), 0n],
                [sym("<="), sym("arity"), 16n],
                [sym("<="), sym("npfx"), sym("arity")]
              ],
              [
                sym("let*"),
                [
                  [sym("buf_i"), sym("i64"), [sym("+"), [sym("tc-load"), sym("base")], 69800n]],
                  [sym("buf"), sym("ptr"), [sym("i64->ptr"), sym("buf_i")]],
                  [sym("i"), sym("i64"), 0n],
                  [sym("cur"), sym("i64"), [sym("val->i64"), sym("tail")]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("npfx")],
                  [
                    sym("storex"),
                    sym("val"),
                    sym("buf"),
                    sym("i"),
                    8n,
                    0n,
                    [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("prefix")], sym("i"), 8n, 0n]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [
                  sym("while"),
                  [sym("and"), [sym("=="), [sym("and"), sym("cur"), 7n], 1n], [sym("<"), sym("i"), sym("arity")]],
                  [
                    sym("storex"),
                    sym("i64"),
                    sym("buf"),
                    sym("i"),
                    8n,
                    0n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 7n]
                  ],
                  [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 15n]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("cur"), 7n], [sym("=="), sym("i"), sym("arity")]],
                  [sym("tailcall"), "rt_call_clo", sym("clo"), sym("arity"), sym("buf_i")]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("tailcall"),
        "rt_w1s_apply_slow",
        sym("clo"),
        sym("tail"),
        sym("npfx"),
        sym("prefix"),
        sym("tick_p")
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_apply_slow",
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
          [sym("kind"), sym("i64"), 0n],
          [
            sym("do_tick"),
            sym("b1"),
            [sym("and"), [sym("!="), sym("tick_p"), 0n], [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("cnt"), 1030n],
          [sym("set!"), sym("kind"), [sym("call"), "rt_w1s_large_apply_kind", sym("clo")]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("not"), sym("do_tick")], [sym("u<="), sym("cnt"), 1030n]],
          [
            sym("let"),
            [[sym("c"), sym("i64"), [sym("val->i64"), sym("cur")]]],
            [
              sym("while"),
              [sym("and"), [sym("=="), [sym("and"), sym("c"), 7n], 1n], [sym("<"), sym("cnt"), 1030n]],
              [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
              [sym("set!"), sym("c"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 15n]]
            ],
            [sym("set!"), sym("cur"), [sym("i64->val"), sym("c")]]
          ]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [sym("if"), sym("do_tick"), [sym("call-void"), "rt_w1s_sb_tick"]],
          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
          [
            sym("if"),
            [sym("=="), sym("cnt"), 1031n],
            [sym("set!"), sym("kind"), [sym("call"), "rt_w1s_large_apply_kind", sym("clo")]]
          ],
          [
            sym("set!"),
            sym("cur"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("val->i64"), sym("cur")], 7n],
          [
            sym("progn"),
            [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_ef_aplist"], [sym("val->i64"), sym("cur")]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("cnt"), 33554432n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("cw"), sym("i64"), [sym("val->i64"), sym("clo")]]],
          [
            sym("if"),
            [sym("and"), [sym("=="), [sym("and"), sym("cw"), 7n], 4n], [sym("<="), sym("cnt"), 16n]],
            [
              sym("let"),
              [
                [
                  sym("arity"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cw"), 4n]], 16n]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("arity"), 0n], [sym("=="), sym("arity"), sym("cnt")]],
                [
                  sym("let*"),
                  [
                    [sym("buf_i"), sym("i64"), [sym("+"), [sym("tc-load"), sym("base")], 69800n]],
                    [sym("buf"), sym("ptr"), [sym("i64->ptr"), sym("buf_i")]],
                    [sym("i"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("npfx")],
                    [
                      sym("storex"),
                      sym("val"),
                      sym("buf"),
                      sym("i"),
                      8n,
                      0n,
                      [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("prefix")], sym("i"), 8n, 0n]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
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
                      8n,
                      0n,
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                    ],
                    [
                      sym("set!"),
                      sym("cur"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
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
            [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("cnt"), 8n]]],
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [sym("vec"), sym("val"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]],
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
            [sym("i"), sym("i64"), 0n]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("cnt")],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
              [sym("u<"), [sym("-"), sym("p"), sym("ns")], [sym("-"), sym("ne"), sym("ns")]]
            ],
            [
              sym("let"),
              [
                [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16n]]],
                [sym("c"), sym("i64"), [sym("val->i64"), sym("tail")]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("npfx")],
                [
                  sym("storex"),
                  sym("val"),
                  sym("dst"),
                  sym("i"),
                  8n,
                  0n,
                  [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("prefix")], sym("i"), 8n, 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("storex"),
                  sym("i64"),
                  sym("dst"),
                  sym("i"),
                  8n,
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 7n]
                ],
                [sym("set!"), sym("c"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 15n]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [
              sym("progn"),
              [
                sym("while"),
                [sym("<"), sym("i"), sym("npfx")],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("+"), sym("p"), 16n], [sym("*"), sym("i"), 8n]],
                  [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("prefix")], sym("i"), 8n, 0n]]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("cur"), sym("tail")],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("+"), sym("p"), 16n], [sym("*"), sym("i"), 8n]],
                  [
                    sym("val->i64"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                  ]
                ],
                [
                  sym("set!"),
                  sym("cur"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("kind"), 1n],
            [sym("tailcall"), "rt_variadic_add", sym("vec"), sym("cnt"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("kind"), 2n],
            [sym("tailcall"), "rt_variadic_mul", sym("vec"), sym("cnt"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("kind"), 3n],
            [sym("tailcall"), "rt_variadic_list", sym("vec"), sym("cnt"), 0n]
          ],
          [sym("if"), [sym("=="), sym("kind"), 4n], [sym("ret"), sym("vec")]],
          [
            sym("if"),
            [sym("=="), sym("kind"), 5n],
            [sym("tailcall"), "rt_variadic_append", sym("vec"), sym("cnt"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("kind"), 6n],
            [sym("tailcall"), "rt_variadic_string_append", sym("vec"), sym("cnt"), 0n]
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
      [sym("attrs"), sym("noguard")],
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
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [null]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 1n], [sym("tailcall"), "rt_b_car", sym("p")]],
        [
          sym("let*"),
          [
            [
              sym("inner"),
              sym("val"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 8n]
            ],
            [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
          ],
          [sym("if"), [sym("=="), sym("w2"), 7n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w2"), 7n], 1n],
            [sym("tailcall"), "rt_b_car", sym("inner")]
          ],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1n]], 8n]]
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
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [null]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 1n], [sym("tailcall"), "rt_b_cdr", sym("p")]],
        [
          sym("let*"),
          [
            [
              sym("inner"),
              sym("val"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 16n]
            ],
            [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
          ],
          [sym("if"), [sym("=="), sym("w2"), 7n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w2"), 7n], 1n],
            [sym("tailcall"), "rt_b_car", sym("inner")]
          ],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1n]], 8n]]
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
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [null]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 1n], [sym("tailcall"), "rt_b_car", sym("p")]],
        [
          sym("let*"),
          [
            [
              sym("inner"),
              sym("val"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 8n]
            ],
            [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
          ],
          [sym("if"), [sym("=="), sym("w2"), 7n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w2"), 7n], 1n],
            [sym("tailcall"), "rt_b_cdr", sym("inner")]
          ],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1n]], 16n]]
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
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [null]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 1n], [sym("tailcall"), "rt_b_cdr", sym("p")]],
        [
          sym("let*"),
          [
            [
              sym("inner"),
              sym("val"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 16n]
            ],
            [sym("w2"), sym("i64"), [sym("val->i64"), sym("inner")]]
          ],
          [sym("if"), [sym("=="), sym("w2"), 7n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w2"), 7n], 1n],
            [sym("tailcall"), "rt_b_cdr", sym("inner")]
          ],
          [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w2"), 1n]], 16n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_member_slow",
      [[sym("x"), sym("val")], [sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("cur"), sym("val"), sym("lst")],
          [sym("is_sb"), sym("b1"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [sym("if"), sym("is_sb"), [sym("call-void"), "rt_w1s_sb_tick"]],
          [
            sym("let"),
            [
              [
                sym("hd"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("x"), sym("hd")], 0n],
              [sym("ret"), sym("cur")]
            ]
          ],
          [
            sym("set!"),
            sym("cur"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
          ]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_member",
      [[sym("x"), sym("val")], [sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("xw"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("xw"), 7n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("and"),
              [sym("!="), sym("tg"), 3n],
              [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("tg"), 7n]]
            ]
          ],
          [sym("tailcall"), "rt_w1s_member_slow", sym("x"), sym("lst")]
        ],
        [
          sym("let"),
          [[sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]]],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("-"), sym("cur"), 1n], 7n], 0n],
            [
              sym("if"),
              [
                sym("=="),
                [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 7n]],
                sym("xw")
              ],
              [sym("ret"), [sym("i64->val"), sym("cur")]]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 15n]]
            ]
          ],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_assoc_slow",
      [[sym("key"), sym("val")], [sym("alist"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("cur"), sym("val"), sym("alist")],
          [sym("is_sb"), sym("b1"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [sym("if"), sym("is_sb"), [sym("call-void"), "rt_w1s_sb_tick"]],
          [
            sym("let"),
            [
              [
                sym("entry"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("entry")], 7n], 1n],
              [
                sym("let"),
                [
                  [
                    sym("ek"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("entry")], 1n]], 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_w1d_key_eq", sym("key"), sym("ek")], 0n],
                  [sym("ret"), sym("entry")]
                ]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("cur"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
          ]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_assoc",
      [[sym("key"), sym("val")], [sym("alist"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("kw"), sym("i64"), [sym("val->i64"), sym("key")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("kw"), 7n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("and"),
              [sym("!="), sym("tg"), 3n],
              [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("tg"), 7n]]
            ]
          ],
          [sym("tailcall"), "rt_w1s_assoc_slow", sym("key"), sym("alist")]
        ],
        [
          sym("let"),
          [[sym("cur"), sym("i64"), [sym("val->i64"), sym("alist")]]],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("-"), sym("cur"), 1n], 7n], 0n],
            [
              sym("let"),
              [
                [
                  sym("ew"),
                  sym("i64"),
                  [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 7n]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), [sym("-"), sym("ew"), 1n], 7n], 0n],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("ew")], 7n]],
                    sym("kw")
                  ],
                  [sym("ret"), [sym("i64->val"), sym("ew")]]
                ]
              ]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 15n]]
            ]
          ],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_rev_copy_slow",
      [[sym("lst"), sym("val")], [sym("acc_in"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("cur"), sym("val"), sym("lst")],
          [sym("acc"), sym("val"), sym("acc_in")],
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
        ],
        [sym("if"), [sym("=="), sym("sb"), 2n], [sym("call-void"), "rt_sandbox_tick"]],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [sym("if"), [sym("=="), sym("sb"), 2n], [sym("call-void"), "rt_sandbox_tick"]],
          [
            sym("let"),
            [
              [
                sym("hd"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
              ],
              [
                sym("tl"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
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
      "rt_w1s_rev_copy",
      [[sym("lst"), sym("val")], [sym("acc_in"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_w1s_rev_copy_slow", sym("lst"), sym("acc_in")]
      ],
      [
        sym("let"),
        [
          [sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]],
          [sym("acc"), sym("i64"), [sym("val->i64"), sym("acc_in")]],
          [sym("wp"), sym("i64"), [sym("hp-get")]],
          [sym("lim"), sym("i64"), [sym("hl-get")]]
        ],
        [
          sym("if"),
          [sym("u<"), sym("lim"), 24n],
          [sym("tailcall"), "rt_w1s_rev_copy_slow", sym("lst"), sym("acc_in")]
        ],
        [
          sym("let"),
          [[sym("slim"), sym("i64"), [sym("-"), sym("lim"), 24n]]],
          [
            sym("while"),
            [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
            [
              sym("if"),
              [sym("u>"), sym("wp"), sym("slim")],
              [
                sym("progn"),
                [sym("hp-set"), sym("wp")],
                [
                  sym("tailcall"),
                  "rt_w1s_rev_copy_slow",
                  [sym("i64->val"), sym("cur")],
                  [sym("i64->val"), sym("acc")]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 7n]],
                [sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 15n]],
                [sym("wpp"), sym("ptr"), [sym("i64->ptr"), sym("wp")]]
              ],
              [sym("store"), sym("i64"), sym("wpp"), 0n, 6152n],
              [sym("store"), sym("i64"), sym("wpp"), 8n, sym("hd")],
              [sym("store"), sym("i64"), sym("wpp"), 16n, sym("acc")],
              [sym("set!"), sym("acc"), [sym("or"), sym("wp"), 1n]],
              [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 24n]],
              [sym("set!"), sym("cur"), sym("tl")]
            ]
          ],
          [sym("hp-set"), sym("wp")],
          [sym("ret"), [sym("i64->val"), sym("acc")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_reverse",
      [[sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("c0"), sym("i64"), [sym("val->i64"), sym("lst")]]],
        [sym("if"), [sym("!="), [sym("and"), [sym("-"), sym("c0"), 1n], 7n], 0n], [sym("ret"), [null]]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("tailcall"), "rt_b_reverse", sym("lst")]
        ],
        [
          sym("let"),
          [
            [
              sym("c1"),
              sym("i64"),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("c0")], 15n]]
            ]
          ],
          [sym("if"), [sym("=="), sym("c1"), 7n], [sym("ret"), sym("lst")]],
          [
            sym("let*"),
            [
              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
              [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
              [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
              [sym("lo"), sym("i64"), [sym("if"), [sym("u<="), sym("ab"), sym("ns")], sym("ns"), sym("ab")]],
              [sym("lo1"), sym("i64"), [sym("+"), sym("lo"), 1n]],
              [
                sym("span"),
                sym("i64"),
                [sym("if"), [sym("u>="), sym("lo"), sym("ne")], 0n, [sym("-"), sym("ne"), sym("lo")]]
              ]
            ],
            [
              sym("if"),
              [sym("u>="), [sym("-"), sym("c0"), sym("lo1")], sym("span")],
              [sym("tailcall"), "rt_w1s_rev_copy", sym("lst"), [null]]
            ],
            [sym("store"), sym("ptr"), [sym("i64->ptr"), sym("c0")], 15n, [sym("i64->ptr"), 7n]],
            [
              sym("let"),
              [[sym("d1"), sym("i64"), [sym("-"), sym("c1"), sym("lo1")]]],
              [sym("if"), [sym("!="), [sym("and"), sym("d1"), 7n], 0n], [sym("ret"), sym("lst")]],
              [
                sym("if"),
                [sym("u>="), sym("d1"), sym("span")],
                [sym("tailcall"), "rt_w1s_rev_copy", [sym("i64->val"), sym("c1")], sym("lst")]
              ],
              [
                sym("let"),
                [[sym("c2"), sym("ptr"), [sym("load"), sym("ptr"), [sym("i64->ptr"), sym("c1")], 15n]]],
                [sym("store"), sym("ptr"), [sym("i64->ptr"), sym("c1")], 15n, [sym("i64->ptr"), sym("c0")]],
                [
                  sym("if"),
                  [sym("=="), [sym("ptr->i64"), sym("c2")], 7n],
                  [sym("ret"), [sym("i64->val"), sym("c1")]]
                ],
                [
                  sym("let"),
                  [[sym("cur"), sym("ptr"), sym("c2")], [sym("acc"), sym("ptr"), [sym("i64->ptr"), sym("c1")]]],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [
                      sym("let"),
                      [[sym("da"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur")], sym("lo1")]]],
                      [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("da"), 7n], 0n],
                        [sym("ret"), [sym("i64->val"), [sym("ptr->i64"), sym("acc")]]]
                      ],
                      [
                        sym("if"),
                        [sym("u>="), sym("da"), sym("span")],
                        [
                          sym("tailcall"),
                          "rt_w1s_rev_copy",
                          [sym("i64->val"), [sym("ptr->i64"), sym("cur")]],
                          [sym("i64->val"), [sym("ptr->i64"), sym("acc")]]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("ca"), sym("ptr"), [sym("load"), sym("ptr"), sym("cur"), 15n]]],
                        [sym("store"), sym("ptr"), sym("cur"), 15n, sym("acc")],
                        [
                          sym("let"),
                          [[sym("db"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("ca")], sym("lo1")]]],
                          [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("db"), 7n], 0n],
                            [sym("ret"), [sym("i64->val"), [sym("ptr->i64"), sym("cur")]]]
                          ],
                          [
                            sym("if"),
                            [sym("u>="), sym("db"), sym("span")],
                            [
                              sym("tailcall"),
                              "rt_w1s_rev_copy",
                              [sym("i64->val"), [sym("ptr->i64"), sym("ca")]],
                              [sym("i64->val"), [sym("ptr->i64"), sym("cur")]]
                            ]
                          ],
                          [
                            sym("let"),
                            [[sym("cb"), sym("ptr"), [sym("load"), sym("ptr"), sym("ca"), 15n]]],
                            [sym("store"), sym("ptr"), sym("ca"), 15n, sym("cur")],
                            [sym("set!"), sym("acc"), sym("ca")],
                            [sym("set!"), sym("cur"), sym("cb")]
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
      sym("routine"),
      "rt_fbip_vec_set",
      [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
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
          [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
          [sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
        ],
        [
          sym("let"),
          [[sym("obj"), sym("i64"), [sym("-"), sym("wv"), 5n]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 104n],
            [sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
          ],
          [
            sym("let*"),
            [
              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
              [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
              [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
              [sym("lo"), sym("i64"), [sym("if"), [sym("u>"), sym("ab"), sym("ns")], sym("ab"), sym("ns")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>="), sym("lo"), sym("ne")],
                [sym("u>="), [sym("-"), sym("obj"), sym("lo")], [sym("-"), sym("ne"), sym("lo")]]
              ],
              [sym("tailcall"), "rt_b_vec_set", sym("v"), sym("idx"), sym("val_v")]
            ],
            [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
                [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]
              ],
              [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
                [sym("tailcall"), "rt_prim_oob_val"]
              ],
              [sym("storex"), sym("val"), [sym("i64->ptr"), sym("obj")], sym("i"), 8n, 16n, sym("val_v")],
              [sym("ret"), sym("v")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 1 System 2-generation copying GC, remembered-set write barrier, scoped arena
 * enter/evacuate/exit, weak-future/shared-bin sweeping, const freezing, and startup/CLI routines.
 */
export function xaAirRtW1sGcArenaRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_err_arena_depth",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_arena_depth"]]
    ],
    [
      sym("routine"),
      "rt_w1s_fatal_sb_mem",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 424n]],
        0n,
        1n
      ],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_sb_mem"]]
    ],
    [
      sym("routine"),
      "rt_w1s_rem_grow_and_push",
      [[sym("slot_addr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
          [sym("cap"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
          [sym("buf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
          [
            sym("ncap"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("cap"), 0n], 512n, [sym("shl"), sym("cap"), 1n]]
          ],
          [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3n]],
          [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("nbytes"), 3n, 34n, -1n, 0n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
          [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("buf"), 0n], [sym(">"), sym("cnt"), 0n]],
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("m")],
            [sym("i64->ptr"), sym("buf")],
            [sym("shl"), sym("cnt"), 3n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("buf"), 0n], [sym(">"), sym("cap"), 0n]],
          [sym("sys-void"), sym("munmap"), sym("buf"), [sym("shl"), sym("cap"), 3n]]
        ],
        [sym("tc-store"), sym("remset-buf"), sym("m")],
        [sym("tc-store"), sym("remset-cap"), sym("ncap")],
        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("m")], sym("cnt"), 8n, 0n, sym("slot_addr")],
        [sym("tc-store"), sym("remset-count"), [sym("+"), sym("cnt"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_rem_slot",
      [[sym("slot_addr"), sym("i64")], [sym("vw"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0n, sym("vw")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7n]]],
        [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1n], 6n], [sym("ret")]],
        [
          sym("let*"),
          [
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
            [sym("nsz"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]],
            [sym("adepth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("adepth"), 0n],
              [sym("u<"), [sym("-"), sym("slot_addr"), sym("ns")], sym("nsz")]
            ],
            [sym("ret")]
          ],
          [
            sym("let"),
            [[sym("obj"), sym("i64"), [sym("-"), sym("vw"), sym("tg")]]],
            [sym("if"), [sym("u>="), [sym("-"), sym("obj"), sym("ns")], sym("nsz")], [sym("ret")]],
            [
              sym("if"),
              [sym(">"), sym("adepth"), 0n],
              [
                sym("let*"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [
                    sym("a0_hp"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63424n]], 0n]
                  ],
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
                            [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), [sym("-"), sym("adepth"), 1n], 5n]]
                          ],
                          [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("top_ent")], 16n]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("top_ent")], 16n, [sym("or"), sym("fl"), 1n]]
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
                [sym("or"), [sym("=="), sym("buf"), 0n], [sym(">="), sym("cnt"), sym("cap")]],
                [sym("tailcall"), "rt_w1s_rem_grow_and_push", sym("slot_addr")]
              ],
              [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("buf")], sym("cnt"), 8n, 0n, sym("slot_addr")],
              [sym("tc-store"), sym("remset-count"), [sym("+"), sym("cnt"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_arena_enter",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
        [
          sym("if"),
          [sym("u>="), sym("depth"), 64n],
          [sym("progn"), [sym("call-void"), "rt_err_arena_depth"], [sym("ret")]]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("ent"), sym("i64"), [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), sym("depth"), 5n]]],
            [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
            [sym("caller_fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("fp-get")]], 0n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n, sym("cur_hp")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("ent")],
            8n,
            [
              sym("or"),
              [
                sym("and"),
                [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                4294967295n
              ],
              [sym("shl"), [sym("tc-load"), sym("remset-count")], 32n]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("ent")],
            16n,
            [sym("shl"), [sym("tc-load"), sym("catch-top")], 1n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 24n, sym("caller_fp")],
          [sym("tc-store"), sym("arena-base"), sym("cur_hp")],
          [sym("tc-store"), sym("arena-depth"), [sym("+"), sym("depth"), 1n]],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_arena_unwind_to",
      [[sym("fp"), sym("i64")], [sym("cb"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
          [sym("arr"), sym("i64"), [sym("+"), [sym("tc-load"), sym("base")], 63424n]],
          [sym("new_abase"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym(">"), sym("depth"), 0n],
          [
            sym("let*"),
            [
              [sym("ent"), sym("i64"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("depth"), 1n], 5n]]],
              [sym("efp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 24n]]
            ],
            [
              sym("if"),
              [sym("u<"), sym("efp"), sym("fp")],
              [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1n]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("efp"), sym("fp")],
                  [sym("!="), sym("cb"), 0n],
                  [
                    sym("u>="),
                    [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n], 1n],
                    sym("cb")
                  ]
                ],
                [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1n]],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("ent")],
                    16n,
                    [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n], 1n]
                  ],
                  [sym("set!"), sym("new_abase"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n]],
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
        [sym("if"), [sym("u<="), sym("depth"), sym("target_depth")], [sym("ret")]],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("arr"), sym("i64"), [sym("+"), sym("tc"), 63424n]],
            [sym("dirty"), sym("i64"), sym("mark_dirty")],
            [sym("k"), sym("i64"), sym("target_depth")]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("depth")],
            [
              sym("let"),
              [
                [
                  sym("fl"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("arr"), [sym("shl"), sym("k"), 5n]]],
                    16n
                  ]
                ]
              ],
              [sym("if"), [sym("!="), [sym("and"), sym("fl"), 3n], 0n], [sym("set!"), sym("dirty"), 1n]]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [sym("tc-store"), sym("arena-depth"), sym("target_depth")],
          [
            sym("if"),
            [sym("=="), sym("target_depth"), 0n],
            [sym("progn"), [sym("tc-store"), sym("arena-base"), 0n], [sym("ret")]]
          ],
          [
            sym("let"),
            [
              [
                sym("ent"),
                sym("i64"),
                [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("target_depth"), 1n], 5n]]
              ]
            ],
            [sym("tc-store"), sym("arena-base"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n]],
            [
              sym("if"),
              [sym("!="), sym("dirty"), 0n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("ent")],
                16n,
                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n], 1n]
              ]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
        [sym("if"), [sym("=="), sym("depth"), 0n], [sym("ret")]],
        [sym("tc-store"), sym("arena-base"), sym("base_hp")],
        [
          sym("let"),
          [[sym("ent"), sym("i64"), [sym("+"), sym("tc"), 63424n]], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("depth")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n, sym("base_hp")],
            [sym("set!"), sym("ent"), [sym("+"), sym("ent"), 32n]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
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
        [[sym("rl"), sym("ptr"), [sym("alloca"), 16n]]],
        [
          sym("if"),
          [sym("!="), [sym("sys"), sym("prlimit64"), 0n, sym("res"), 0n, [sym("ptr->i64"), sym("rl")]], 0n],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("if"), [sym("=="), [sym("load"), sym("i64"), sym("rl"), 0n], -1n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_thp_hint",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")], [sym("skip"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("linux-kernel"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("u>"), sym("sz"), sym("skip")],
              [
                sym("=="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
                0n
              ]
            ],
            [
              sym("sys-void"),
              sym("madvise"),
              [sym("+"), sym("base"), sym("skip")],
              [sym("-"), sym("sz"), sym("skip")],
              14n
            ]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_thp_hint_heap",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_w1s_thp_hint",
        sym("base"),
        sym("sz"),
        [
          sym("if"),
          [sym("and"), [sym("u>="), sym("sz"), 16777216n], [sym("!="), [sym("tc-load"), sym("non-main")], 0n]],
          0n,
          2097152n
        ]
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
          [sym(">"), sym("sz"), 0n],
          [sym("u<="), sym("sz"), 1073741824n],
          [
            sym("=="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
            0n
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), [sym("call"), "rt_w1s_rlim_inf", 9n], 0n],
            [sym("!="), [sym("call"), "rt_w1s_rlim_inf", 2n], 0n]
          ],
          [
            sym("let*"),
            [
              [sym("rsz"), sym("i64"), [sym("shl"), sym("sz"), 2n]],
              [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("rsz"), 3n, 16418n, -1n, 0n]]
            ],
            [
              sym("if"),
              [sym(">"), sym("m"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_thp_hint", sym("m"), sym("rsz"), 2097152n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n, sym("m")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]],
                  0n,
                  [sym("+"), sym("m"), sym("rsz")]
                ],
                [sym("ret"), sym("m")]
              ]
            ]
          ]
        ]
      ],
      [sym("ret"), [sym("sys"), sym("mmap"), 0n, sym("sz"), 3n, 34n, -1n, 0n]]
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
        [[sym("sbuf"), sym("ptr"), [sym("alloca"), 8n]]],
        [sym("store"), sym("i64"), sym("sbuf"), 0n, -7046029254386353131n],
        [
          sym("let"),
          [[sym("got"), sym("i64"), [sym("sys"), sym("getrandom"), [sym("ptr->i64"), sym("sbuf")], 8n, 0n]]],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
            0n,
            [
              sym("if"),
              [sym("=="), sym("got"), 8n],
              [sym("load"), sym("i64"), sym("sbuf"), 0n],
              -7046029254386353131n
            ]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("tab"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 131072n, 3n, 34n, -1n, 0n]]],
        [sym("if"), [sym("<="), sym("tab"), 0n], [sym("ret"), sym("tab")]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, sym("tab")],
        [
          sym("let"),
          [[sym("nb"), sym("i64"), [sym("call"), "rt_w1s_map_nursery", sym("sz")]]],
          [
            sym("if"),
            [sym(">"), sym("nb"), 0n],
            [sym("call-void"), "rt_w1s_prefault_init", sym("nb"), sym("sz")]
          ],
          [sym("ret"), sym("nb")]
        ]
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
          [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
        ],
        [sym("ret"), 0n]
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
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n]
          ],
          [
            sym("re"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("rb"), 0n],
            [sym("!="), sym("ns"), sym("rb")],
            [sym("!="), [sym("hl-get")], sym("ne")],
            [sym("<="), sym("step"), 0n],
            [sym("u<="), sym("need"), sym("ne")],
            [sym("u>"), sym("need"), sym("re")]
          ],
          [sym("ret"), 0n]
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
          [sym("ret"), 1n]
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
        sym("let"),
        [
          [
            sym("rb"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("rb"), 0n],
            [sym("!="), sym("ns"), sym("rb")],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
          ],
          [sym("ret"), sym("ne")]
        ],
        [
          sym("let"),
          [[sym("se"), sym("i64"), [sym("+"), sym("ns"), [sym("tc-load"), sym("nursery-size")]]]],
          [sym("ret"), [sym("if"), [sym("u<"), sym("se"), sym("ne")], sym("se"), sym("ne")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_nursery_shrink",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n], [sym("ret")]],
      [
        sym("let*"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [sym("se"), sym("i64"), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("u<"), sym("se"), sym("ne")],
            [sym("u<="), [sym("hp-get")], sym("se")],
            [sym("=="), [sym("hl-get")], sym("ne")]
          ],
          [sym("progn"), [sym("tc-store"), sym("nursery-end"), sym("se")], [sym("hl-set"), sym("se")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_nursery_unmap",
      [[sym("ns"), sym("i64")], [sym("ne"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("rbp_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]]],
          [sym("rep_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]]],
          [sym("rb"), sym("i64"), [sym("load-acq"), sym("i64"), sym("rbp_a"), 0n]],
          [sym("re"), sym("i64"), [sym("load-acq"), sym("i64"), sym("rep_a"), 0n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("rb"), 0n],
            [sym("=="), sym("ns"), sym("rb")],
            [sym("u>"), sym("re"), sym("rb")]
          ],
          [
            sym("progn"),
            [sym("store-rel"), sym("i64"), sym("rbp_a"), 0n, 0n],
            [sym("store-rel"), sym("i64"), sym("rep_a"), 0n, 0n],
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n], 0n],
        [sym("call-void"), "rt_w1s_fut_weak_sweep", sym("tc"), sym("saved_hp"), [sym("hp-get")], 0n, 0n, 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("mode"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("mode"), 2n],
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
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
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
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("u>"), sym("recl"), sym("mlft")],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, 0n],
                  [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                  [sym("ret")]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]],
                0n,
                [sym("-"), sym("mlft"), sym("recl")]
              ]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("saved_hp")],
          [sym("hp-set"), sym("saved_hp")],
          [
            sym("let*"),
            [
              [
                sym("sb_hl"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n]
              ],
              [
                sym("mlft2"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
              ],
              [
                sym("avail"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("u>="), sym("sb_hl"), sym("saved_hp")],
                  [sym("-"), sym("sb_hl"), sym("saved_hp")],
                  0n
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
      "rt_w1s_old_try_init",
      [[sym("isz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("isz"), 3n, 34n, -1n, 0n]]],
        [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
        [sym("call-void"), "rt_w1s_thp_hint", sym("m"), sym("isz"), 2097152n],
        [sym("tc-store"), sym("old-start"), sym("m")],
        [sym("tc-store"), sym("old-bump"), sym("m")],
        [sym("tc-store"), sym("old-end"), [sym("+"), sym("m"), sym("isz")]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("semi-size")], 0n],
          [sym("tc-store"), sym("semi-size"), sym("isz")]
        ],
        [sym("ret"), 1n]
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
        [sym("u>"), sym("nbytes"), 536870912n],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
      ],
      [
        sym("let*"),
        [
          [
            sym("sz"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("nbytes"), 0n], 8n, [sym("and"), [sym("+"), sym("nbytes"), 7n], -8n]]
          ],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("os"), 0n],
          [
            sym("let*"),
            [
              [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
              [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("alt_s"), 1n], 0n],
              [sym("call-void"), "rt_w1s_ring_leave", 0n, 0n],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("alt_s"), 0n], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                  [sym("tc-store"), sym("old-alt-start"), 0n],
                  [sym("tc-store"), sym("old-alt-end"), 0n]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                [sym("base_sz"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 1048576n], sym("nsz"), 1048576n]],
                [sym("need_sz"), sym("i64"), [sym("and"), [sym("+"), sym("sz"), 4095n], -4096n]],
                [
                  sym("isz"),
                  sym("i64"),
                  [sym("if"), [sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w1s_old_try_init", sym("isz")], 0n],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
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
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
                [
                  sym("let"),
                  [
                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                    [
                      sym("sbhp"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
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
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("u>"), sym("used"), sym("mlft")],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, 0n],
                          [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                          [sym("ret"), 0n]
                        ]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]],
                        0n,
                        [sym("-"), sym("mlft"), sym("used")]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("orig_hl"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n]
                      ]
                    ],
                    [sym("if"), [sym("!="), sym("orig_hl"), 0n], [sym("hl-set"), sym("orig_hl")]]
                  ]
                ]
              ],
              [sym("tc-store"), sym("is-major"), sym("sz")],
              [sym("call-void"), "rt_gc_entry"],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
                [
                  sym("let*"),
                  [
                    [sym("nhp"), sym("i64"), [sym("hp-get")]],
                    [sym("nhl"), sym("i64"), [sym("hl-get")]],
                    [
                      sym("mlft2"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                    ],
                    [
                      sym("avail2"),
                      sym("i64"),
                      [sym("if"), [sym("u>="), sym("nhl"), sym("nhp")], [sym("-"), sym("nhl"), sym("nhp")], 0n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("nhl")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("nhp")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("nhp")],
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
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
              ]
            ]
          ],
          [sym("tc-store"), sym("old-bump"), [sym("+"), sym("ob"), sym("sz")]],
          [
            sym("tc-store"),
            sym("gc-bytes-alloc"),
            [sym("+"), [sym("tc-load"), sym("gc-bytes-alloc")], sym("sz")]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1n], 0n],
            [sym("memset"), [sym("i64->ptr"), sym("ob")], [sym("trunc"), sym("i8"), 0n], sym("sz")]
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
        [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]],
        [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1n], 6n], [sym("ret"), sym("v")]],
        [
          sym("let"),
          [[sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]]],
          [
            sym("if"),
            [sym("u>="), [sym("-"), sym("obj"), sym("a_s")], [sym("-"), sym("a_e"), sym("a_s")]],
            [sym("ret"), sym("v")]
          ],
          [
            sym("let*"),
            [
              [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
              [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                [sym("dst"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
              ],
              [sym("tc-store"), sym("old-bump"), [sym("+"), sym("dst"), sym("totb")]],
              [sym("store"), sym("i64"), sym("dp"), 0n, sym("hdr")],
              [
                sym("if"),
                [sym("=="), sym("totb"), 24n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                  [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("totb"), 16n],
                  [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                  [
                    sym("if"),
                    [sym("=="), sym("totb"), 32n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                      [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                      [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("totb"), 40n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                        [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                        [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]],
                        [sym("store"), sym("i64"), sym("dp"), 32n, [sym("load"), sym("i64"), sym("op"), 32n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("totb"), 48n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                          [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                          [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]],
                          [sym("store"), sym("i64"), sym("dp"), 32n, [sym("load"), sym("i64"), sym("op"), 32n]],
                          [sym("store"), sym("i64"), sym("dp"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                        ],
                        [
                          sym("let"),
                          [
                            [sym("sp"), sym("i64"), [sym("+"), sym("obj"), 8n]],
                            [sym("wp"), sym("i64"), [sym("+"), sym("dst"), 8n]],
                            [sym("end_p"), sym("i64"), [sym("+"), sym("dst"), sym("totb")]]
                          ],
                          [
                            sym("while"),
                            [sym("u<="), [sym("+"), sym("wp"), 16n], sym("end_p")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("wp")],
                              0n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]
                            ],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("wp")],
                              8n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n]
                            ],
                            [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 16n]],
                            [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 16n]]
                          ],
                          [
                            sym("if"),
                            [sym("u<"), sym("wp"), sym("end_p")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("wp")],
                              0n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), sym("dst"), 1n]],
              [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
            ]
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
          [sym("asz"), sym("i64"), [sym("-"), sym("a_e"), sym("a_s")]],
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [
            sym("nsz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
              [sym("-"), sym("ne"), sym("ns")],
              0n
            ]
          ],
          [sym("scan"), sym("i64"), sym("ob0")],
          [sym("to_p"), sym("i64"), [sym("tc-load"), sym("old-bump")]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("scan"), sym("to_p")],
          [
            sym("let*"),
            [
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
              [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
              [sym("sb"), sym("i64"), 0n],
              [sym("se"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 8n],
              [
                sym("progn"),
                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8n]],
                [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 232n],
                [
                  sym("progn"),
                  [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                  [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 104n],
                  [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8n]]],
                    [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                    [sym("set!"), sym("se"), [sym("+"), [sym("+"), sym("scan"), 16n], [sym("shl"), sym("n"), 3n]]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 16n],
                    [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 168n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                        [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 32n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 32n]],
                          [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), sym("sub"), 24n],
                            [sym("=="), sym("sub"), 40n],
                            [sym("=="), sym("sub"), 120n],
                            [sym("=="), sym("sub"), 152n],
                            [sym("=="), sym("sub"), 176n],
                            [sym("=="), sym("sub"), 200n]
                          ],
                          [
                            sym("progn"),
                            [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8n]],
                            [sym("set!"), sym("se"), [sym("+"), sym("scan"), 16n]]
                          ],
                          [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]],
            [
              sym("while"),
              [sym("u<"), sym("sb"), sym("se")],
              [
                sym("let*"),
                [
                  [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0n]],
                  [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]
                ],
                [
                  sym("if"),
                  [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                  [
                    sym("let"),
                    [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("obj"), sym("a_s")], sym("asz")],
                      [
                        sym("let"),
                        [[sym("chdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
                        [
                          sym("if"),
                          [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("sb")],
                            0n,
                            [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                          ],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_p")], 0n, sym("chdr")],
                            [
                              sym("let"),
                              [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 24n],
                                [
                                  sym("progn"),
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("to_p")],
                                    8n,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                  ],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("to_p")],
                                    16n,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 16n],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("to_p")],
                                    8n,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 32n],
                                    [
                                      sym("progn"),
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        8n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                      ],
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        16n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                                      ],
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        24n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24n]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 40n],
                                      [
                                        sym("progn"),
                                        [
                                          sym("store"),
                                          sym("i64"),
                                          [sym("i64->ptr"), sym("to_p")],
                                          8n,
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                        ],
                                        [
                                          sym("store"),
                                          sym("i64"),
                                          [sym("i64->ptr"), sym("to_p")],
                                          16n,
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                                        ],
                                        [
                                          sym("store"),
                                          sym("i64"),
                                          [sym("i64->ptr"), sym("to_p")],
                                          24n,
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24n]
                                        ],
                                        [
                                          sym("store"),
                                          sym("i64"),
                                          [sym("i64->ptr"), sym("to_p")],
                                          32n,
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 32n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 48n],
                                        [
                                          sym("progn"),
                                          [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("to_p")],
                                            8n,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                          ],
                                          [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("to_p")],
                                            16n,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                                          ],
                                          [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("to_p")],
                                            24n,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24n]
                                          ],
                                          [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("to_p")],
                                            32n,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 32n]
                                          ],
                                          [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("to_p")],
                                            40n,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 40n]
                                          ]
                                        ],
                                        [
                                          sym("let"),
                                          [[sym("off"), sym("i64"), 8n]],
                                          [
                                            sym("while"),
                                            [sym("u<"), sym("off"), sym("ctot")],
                                            [
                                              sym("store"),
                                              sym("i64"),
                                              [sym("i64->ptr"), [sym("+"), sym("to_p"), sym("off")]],
                                              0n,
                                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("obj"), sym("off")]], 0n]
                                            ],
                                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n, [sym("or"), sym("to_p"), 1n]],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0n, [sym("or"), sym("to_p"), sym("tg")]],
                              [sym("set!"), sym("to_p"), [sym("+"), sym("to_p"), sym("ctot")]]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                        [sym("call-void"), "rt_rem_slot", sym("sb"), sym("ov")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8n]]
            ]
          ]
        ],
        [sym("tc-store"), sym("old-bump"), sym("to_p")],
        [
          sym("let"),
          [[sym("evac_bytes"), sym("i64"), [sym("-"), sym("to_p"), sym("ob0")]]],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("let*"),
              [
                [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                [
                  sym("sbhp"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                ],
                [
                  sym("used"),
                  sym("i64"),
                  [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0n]
                ],
                [
                  sym("charge"),
                  sym("i64"),
                  [sym("if"), [sym("u>"), sym("evac_bytes"), sym("used")], sym("evac_bytes"), sym("used")]
                ],
                [
                  sym("mlft"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("u>"), sym("charge"), sym("mlft")],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, 0n],
                  [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                  [sym("ret"), sym("root_i")]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]],
                0n,
                [sym("-"), sym("mlft"), sym("charge")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")]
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
          [sym("found"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("rbuf"), 0n], [sym(">="), sym("from"), sym("rcnt")]],
          [sym("ret"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("ri"), sym("rcnt")],
          [
            sym("let"),
            [
              [
                sym("e"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8n, 0n]
              ],
              [sym("keep"), sym("i64"), 1n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("e"), 1n], 0n],
              [
                sym("let*"),
                [
                  [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("e"), 1n]], 0n]],
                  [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("hdr"), 1n], 0n],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("sub"), 8n],
                      [sym("=="), sym("sub"), 24n],
                      [sym("=="), sym("sub"), 32n],
                      [sym("=="), sym("sub"), 40n],
                      [sym("=="), sym("sub"), 104n],
                      [sym("=="), sym("sub"), 120n],
                      [sym("=="), sym("sub"), 152n],
                      [sym("=="), sym("sub"), 168n],
                      [sym("=="), sym("sub"), 176n],
                      [sym("=="), sym("sub"), 200n],
                      [sym("=="), sym("sub"), 232n]
                    ],
                    [sym("set!"), sym("found"), 1n],
                    [sym("set!"), sym("keep"), 0n]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("keep"), 0n],
              [
                sym("progn"),
                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("wi"), 8n, 0n, sym("e")],
                [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 1n]]
              ]
            ]
          ],
          [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
        ],
        [sym("tc-store"), sym("remset-count"), sym("wi")],
        [sym("ret"), sym("found")]
      ]
    ],
    [
      sym("routine"),
      "rt_arena_exit_mv",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
        [sym("if"), [sym("=="), sym("depth"), 0n], [sym("ret")]],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("new_depth"), sym("i64"), [sym("-"), sym("depth"), 1n]],
            [sym("arr"), sym("i64"), [sym("+"), sym("tc"), 63424n]],
            [
              sym("new_abase"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("new_depth"), 0n],
                0n,
                [
                  sym("load"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1n], 5n]]],
                  0n
                ]
              ]
            ]
          ],
          [sym("tc-store"), sym("arena-depth"), sym("new_depth")],
          [sym("tc-store"), sym("arena-base"), sym("new_abase")],
          [
            sym("if"),
            [sym(">"), sym("new_depth"), 0n],
            [
              sym("let"),
              [
                [
                  sym("outer"),
                  sym("i64"),
                  [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1n], 5n]]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("outer")],
                16n,
                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("outer")], 16n], 1n]
              ],
              [sym("ret")]
            ],
            [sym("tailcall"), "rt_w1s_nursery_shrink"]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_arena_reset_ret",
      [[sym("v"), sym("val")], [sym("tc"), sym("i64")], [sym("saved_hp"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("saved_hp")],
      [sym("ret"), sym("v")]
    ],
    [
      sym("routine"),
      "rt_w1s_arena_exit_evac",
      [
        [sym("v"), sym("val")],
        [sym("saved_hp"), sym("i64")],
        [sym("cur_hp"), sym("i64")],
        [sym("new_depth"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("arr"), sym("i64"), [sym("+"), sym("tc"), 63424n]],
          [sym("max_need"), sym("i64"), [sym("-"), sym("cur_hp"), sym("saved_hp")]],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("os"), 0n],
          [
            sym("let*"),
            [
              [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
              [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("alt_s"), 1n], 0n],
              [sym("call-void"), "rt_w1s_ring_leave", 0n, 0n],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("alt_s"), 0n], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                  [sym("tc-store"), sym("old-alt-start"), 0n],
                  [sym("tc-store"), sym("old-alt-end"), 0n]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                [sym("base_sz"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 1048576n], sym("nsz"), 1048576n]],
                [sym("need_sz"), sym("i64"), [sym("and"), [sym("+"), sym("max_need"), 4095n], -4096n]],
                [
                  sym("isz"),
                  sym("i64"),
                  [sym("if"), [sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                ],
                [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("isz"), 3n, 34n, -1n, 0n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), sym("v")]]
              ],
              [sym("call-void"), "rt_w1s_thp_hint", sym("m"), sym("isz"), 2097152n],
              [sym("tc-store"), sym("old-start"), sym("m")],
              [sym("tc-store"), sym("old-bump"), sym("m")],
              [sym("tc-store"), sym("old-end"), [sym("+"), sym("m"), sym("isz")]],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("semi-size")], 0n],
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
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("let"),
                [
                  [
                    sym("sbhp"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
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
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("u>"), sym("recl"), sym("mlft")],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, 0n],
                        [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                        [sym("ret"), sym("kept")]
                      ]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]],
                      0n,
                      [sym("-"), sym("mlft"), sym("recl")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("orig_hl"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("orig_hl"), 0n], [sym("hl-set"), sym("orig_hl")]]
                ]
              ]
            ],
            [sym("tc-store"), sym("is-major"), 1n],
            [sym("call-void"), "rt_gc_entry"],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("let*"),
                [
                  [sym("nhp"), sym("i64"), [sym("hp-get")]],
                  [sym("nhl"), sym("i64"), [sym("hl-get")]],
                  [
                    sym("mlft2"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                  ],
                  [
                    sym("avail2"),
                    sym("i64"),
                    [sym("if"), [sym("u>="), sym("nhl"), sym("nhp")], [sym("-"), sym("nhl"), sym("nhp")], 0n]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("nhl")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("nhp")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("nhp")],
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
            [sym(">"), sym("new_depth"), 0n],
            [
              sym("let"),
              [
                [
                  sym("outer"),
                  sym("i64"),
                  [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1n], 5n]]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("outer")],
                16n,
                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("outer")], 16n], 1n]
              ]
            ]
          ],
          [sym("ret"), [sym("i64->val"), sym("evac_v")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_arena_exit_remchk",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("new_depth"), sym("i64"), [sym("-"), sym("depth"), 1n]],
          [sym("arr"), sym("i64"), [sym("+"), sym("tc"), 63424n]],
          [sym("ent"), sym("i64"), [sym("+"), sym("arr"), [sym("shl"), sym("new_depth"), 5n]]],
          [sym("saved_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n]],
          [sym("saved_ep"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8n]],
          [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_w1s_remset_ptr_obj_p", [sym("shr"), sym("saved_ep"), 32n]], 0n],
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
                [sym("=="), sym("new_depth"), 0n],
                0n,
                [
                  sym("load"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("new_depth"), 1n], 5n]]],
                  0n
                ]
              ]
            ]
          ],
          [sym("tc-store"), sym("arena-depth"), sym("new_depth")],
          [sym("tc-store"), sym("arena-base"), sym("new_abase")]
        ],
        [
          sym("let*"),
          [
            [sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]],
            [sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
              [
                sym("u<"),
                [sym("-"), [sym("-"), sym("vw"), sym("tg")], sym("saved_hp")],
                [sym("-"), sym("cur_hp"), sym("saved_hp")]
              ]
            ],
            [
              sym("tailcall"),
              "rt_w1s_arena_exit_evac",
              sym("v"),
              sym("saved_hp"),
              sym("cur_hp"),
              sym("new_depth")
            ]
          ]
        ],
        [sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("saved_hp")],
        [sym("ret"), sym("v")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_arena_exit_dirty",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("new_depth"), sym("i64"), [sym("-"), sym("depth"), 1n]],
          [
            sym("ent"),
            sym("i64"),
            [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), sym("new_depth"), 5n]]
          ]
        ],
        [sym("tc-store"), sym("arena-depth"), sym("new_depth")],
        [
          sym("if"),
          [sym(">"), sym("new_depth"), 0n],
          [
            sym("let"),
            [[sym("outer"), sym("i64"), [sym("-"), sym("ent"), 32n]]],
            [sym("tc-store"), sym("arena-base"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("outer")], 0n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("outer")],
              16n,
              [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("outer")], 16n], 1n]
            ],
            [sym("ret"), sym("v")]
          ]
        ],
        [sym("tc-store"), sym("arena-base"), 0n],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("u<"),
              [sym("+"), [sym("tc-load"), sym("nursery-start")], [sym("tc-load"), sym("nursery-size")]],
              [sym("tc-load"), sym("nursery-end")]
            ]
          ],
          [sym("tailcall"), "rt_w1s_arena_shrink_ret", sym("v")]
        ],
        [sym("ret"), sym("v")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_arena_shrink_ret",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_nursery_shrink"],
      [sym("ret"), sym("v")]
    ],
    [
      sym("routine"),
      "rt_arena_exit",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
        [sym("if"), [sym("=="), sym("depth"), 0n], [sym("ret"), sym("v")]],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("new_depth"), sym("i64"), [sym("-"), sym("depth"), 1n]],
            [
              sym("ent"),
              sym("i64"),
              [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), sym("new_depth"), 5n]]
            ],
            [sym("flags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("flags"), 1n], 0n],
            [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8n], 4294967295n],
              [
                sym("and"),
                [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                4294967295n
              ]
            ],
            [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
          ],
          [
            sym("let"),
            [
              [sym("saved_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n]],
              [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
            ],
            [
              sym("if"),
              [sym("u<="), sym("cur_hp"), sym("saved_hp")],
              [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
            ],
            [sym("tc-store"), sym("mv-roots"), 0n, [null]],
            [sym("tc-store"), sym("mv-roots"), 1n, [null]],
            [sym("tc-store"), sym("mv-roots"), 2n, [null]],
            [sym("tc-store"), sym("mv-roots"), 3n, [null]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("flags"), 2n], 0n],
              [sym("tailcall"), "rt_w1s_arena_exit_remchk", sym("v")]
            ],
            [sym("tc-store"), sym("arena-depth"), sym("new_depth")],
            [
              sym("tc-store"),
              sym("arena-base"),
              [
                sym("if"),
                [sym("=="), sym("new_depth"), 0n],
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ent"), 32n]], 0n]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                  [
                    sym("u<"),
                    [sym("-"), [sym("-"), sym("vw"), sym("tg")], sym("saved_hp")],
                    [sym("-"), sym("cur_hp"), sym("saved_hp")]
                  ]
                ],
                [
                  sym("tailcall"),
                  "rt_w1s_arena_exit_evac",
                  sym("v"),
                  sym("saved_hp"),
                  sym("cur_hp"),
                  sym("new_depth")
                ]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n], 0n],
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]
              ],
              [sym("tailcall"), "rt_w1s_arena_reset_ret", sym("v"), sym("tc"), sym("saved_hp")]
            ],
            [sym("hp-set"), sym("saved_hp")],
            [
              sym("if"),
              [sym("=="), sym("new_depth"), 0n],
              [
                sym("if"),
                [
                  sym("u<"),
                  [sym("+"), [sym("tc-load"), sym("nursery-start")], [sym("tc-load"), sym("nursery-size")]],
                  [sym("tc-load"), sym("nursery-end")]
                ],
                [sym("tailcall"), "rt_w1s_arena_shrink_ret", sym("v")]
              ]
            ],
            [sym("ret"), sym("v")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_sbin_mark",
      [[sym("m"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
            [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("len")],
            [
              sym("let"),
              [[sym("off"), sym("i64"), [sym("shl"), sym("i"), 4n]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("off")], sym("m")],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8n], 1n],
                  [sym("ret")]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_sbin_sweep",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
            [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16n]],
            [sym("i"), sym("i64"), 0n],
            [sym("w"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("len")],
            [
              sym("let*"),
              [
                [sym("off"), sym("i64"), [sym("shl"), sym("i"), 4n]],
                [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("off")]],
                [
                  sym("mk"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8n]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("mk"), 0n],
                [
                  sym("let"),
                  [[sym("woff"), sym("i64"), [sym("shl"), sym("w"), 4n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("w"), sym("i")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("m")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8n], 0n],
                  [sym("set!"), sym("w"), [sym("+"), sym("w"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, -1n], 1n],
                  [
                    sym("sys-void"),
                    sym("munmap"),
                    sym("m"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, sym("w")]
        ]
      ],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n, 0n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n, 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_fut_release_blk",
      [[sym("blk"), sym("i64")], [sym("tab"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("<="), sym("blk"), 2n], [sym("ret")]],
      [
        sym("let"),
        [
          [
            sym("old"),
            sym("i64"),
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 56n]], 0n, -1n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("old"), 1n],
          [
            sym("let"),
            [
              [
                sym("enc"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 40n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("and"), sym("enc"), 7n], 0n],
                [sym("!="), sym("enc"), 7n],
                [sym("!="), [sym("and"), sym("enc"), -8n], 0n]
              ],
              [
                sym("let*"),
                [
                  [sym("em"), sym("i64"), [sym("and"), sym("enc"), -8n]],
                  [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("em")], 16n]],
                  [sym("eab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("em")], 8n]],
                  [
                    sym("need_w2p"),
                    sym("b1"),
                    [
                      sym("or"),
                      [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("shr"), sym("fl"), 62n], 1n], 0n],
                        [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 60n], 1n], 0n]
                      ],
                      [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 61n], 1n], 0n],
                      [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 58n], 1n], 0n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), sym("need_w2p"), [sym("!="), sym("tab"), 0n]],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("blk")],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16n, sym("blk")],
                    [sym("ret")]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("eab"), 0n],
                  [
                    sym("impl"),
                    [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("em"), sym("eab")]],
                    [sym("portable"), [sym("sys-void"), sym("munmap"), sym("em"), sym("eab")]]
                  ]
                ]
              ]
            ],
            [
              sym("impl"),
              [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("blk"), 4096n]],
              [sym("portable"), [sym("sys-void"), sym("munmap"), sym("blk"), 4096n]]
            ]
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
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("tab"), 0n],
          [
            sym("let"),
            [
              [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
              [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n]]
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
                    [sym("and"), [sym("+"), [sym("+"), 32n, [sym("*"), sym("cap"), 24n]], 4095n], -4096n]
                  ],
                  [sym("new_bytes"), sym("i64"), [sym("shl"), sym("old_bytes"), 1n]],
                  [sym("new_cap"), sym("i64"), [sym("udiv"), [sym("-"), sym("new_bytes"), 32n], 24n]],
                  [sym("ntab"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("new_bytes"), 3n, 34n, -1n, 0n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("ntab"), 0n], [sym("u>"), sym("ntab"), -4096n]],
                  [sym("ret"), 0n]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("ntab")],
                  [sym("i64->ptr"), sym("tab")],
                  [sym("+"), 32n, [sym("*"), sym("len"), 24n]]
                ],
                [sym("sys-void"), sym("munmap"), sym("tab"), sym("old_bytes")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntab")], 0n, sym("new_cap")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n, sym("ntab")],
                [sym("set!"), sym("tab"), sym("ntab")]
              ]
            ]
          ],
          [
            sym("progn"),
            [sym("set!"), sym("tab"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("tab"), 0n], [sym("u>"), sym("tab"), -4096n]],
              [sym("ret"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n, 169n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n, sym("tab")]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("len2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
            [
              sym("ep"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tab"), 32n], [sym("*"), sym("len2"), 24n]]]
            ]
          ],
          [sym("store"), sym("i64"), sym("ep"), 0n, sym("fut_obj")],
          [sym("store"), sym("i64"), sym("ep"), 8n, sym("blk")],
          [sym("store"), sym("i64"), sym("ep"), 16n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, [sym("+"), sym("len2"), 1n]],
          [sym("ret"), 1n]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
            [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("len")],
            [
              sym("let"),
              [[sym("off"), sym("i64"), [sym("*"), sym("i"), 24n]]],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8n]],
                  sym("blk")
                ],
                [
                  sym("let"),
                  [[sym("last"), sym("i64"), [sym("-"), sym("len"), 1n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("i"), sym("last")],
                    [
                      sym("let"),
                      [[sym("loff"), sym("i64"), [sym("*"), sym("last"), 24n]]],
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
                        [sym("+"), sym("off"), 8n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("loff"), 8n]]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ep")],
                        [sym("+"), sym("off"), 16n],
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("loff"), 16n]]
                      ]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, sym("last")],
                  [sym("ret")]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
            [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32n]],
            [sym("nsz"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]],
            [sym("osz"), sym("i64"), [sym("-"), sym("oe"), sym("os")]],
            [sym("i"), sym("i64"), 0n],
            [sym("w"), sym("i64"), 0n],
            [sym("has_old"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("len")],
            [
              sym("let*"),
              [
                [sym("off"), sym("i64"), [sym("*"), sym("i"), 24n]],
                [sym("fobj"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("off")]],
                [
                  sym("blk"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8n]]
                ],
                [
                  sym("in_n"),
                  sym("b1"),
                  [
                    sym("and"),
                    [sym("!="), sym("ns"), 0n],
                    [sym("u<"), [sym("-"), sym("fobj"), sym("ns")], sym("nsz")]
                  ]
                ],
                [
                  sym("in_o"),
                  sym("b1"),
                  [
                    sym("and"),
                    [sym("!="), sym("is_maj"), 0n],
                    [sym("!="), sym("os"), 0n],
                    [sym("u<"), [sym("-"), sym("fobj"), sym("os")], sym("osz")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), sym("in_n"), sym("in_o")],
                [
                  sym("let"),
                  [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 0n]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                    [
                      sym("let"),
                      [
                        [sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1n]],
                        [sym("woff"), sym("i64"), [sym("*"), sym("w"), 24n]]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("moved")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8n], sym("blk")],
                      [sym("set!"), sym("w"), [sym("+"), sym("w"), 1n]]
                    ],
                    [sym("call-void"), "rt_w1s_fut_release_blk", sym("blk"), sym("tab")]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("woff"), sym("i64"), [sym("*"), sym("w"), 24n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("w"), sym("i")],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("fobj")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8n], sym("blk")]
                    ]
                  ],
                  [sym("set!"), sym("w"), [sym("+"), sym("w"), 1n]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("os"), 0n],
                      [sym("u<"), [sym("-"), sym("fobj"), sym("os")], sym("osz")]
                    ],
                    [sym("set!"), sym("has_old"), 1n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, sym("w")],
          [
            sym("if"),
            [sym("!="), sym("is_maj"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24n, [sym("shl"), sym("w"), 32n]],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("os"), 0n], [sym("!="), sym("has_old"), 0n]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("tab")],
                24n,
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24n], 1n]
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
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n]],
            [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("len")],
            [
              sym("call-void"),
              "rt_w1s_fut_release_blk",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), [sym("*"), sym("i"), 24n], 8n]],
              sym("tab")
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24n, 0n],
          [
            sym("if"),
            [sym("!="), sym("unmap_tab"), 0n],
            [
              sym("let"),
              [
                [
                  sym("bytes"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 32n, [sym("*"), sym("cap"), 24n]], 4095n], -4096n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n, 0n],
              [
                sym("impl"),
                [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("tab"), sym("bytes")]],
                [sym("portable"), [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]]
              ]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("tab"), 0n], [sym("ret")]],
        [
          sym("let*"),
          [
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n]],
            [
              sym("bytes"),
              sym("i64"),
              [sym("and"), [sym("+"), [sym("+"), 32n, [sym("*"), sym("cap"), 24n]], 4095n], -4096n]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n, 0n],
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
        [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]],
        [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1n], 6n], [sym("ret"), sym("v")]],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]],
            [
              sym("nsz"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
                [sym("-"), sym("ne"), sym("ns")],
                0n
              ]
            ],
            [
              sym("osz"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("is_maj"), 0n],
                  [sym("!="), sym("os"), 0n],
                  [sym("u>"), sym("oe"), sym("os")]
                ],
                [sym("-"), sym("oe"), sym("os")],
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("not"),
              [
                sym("or"),
                [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")],
                [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")]
              ]
            ],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("tg"), 2n],
                  [sym("or"), [sym("!="), sym("is_maj"), 0n], [sym("=="), sym("os"), 0n]]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648n]], 0n],
                    0n
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 144n],
                    [sym("call-void"), "rt_w1s_sbin_mark", [sym("-"), sym("obj"), 16n]]
                  ]
                ]
              ],
              [sym("ret"), sym("v")]
            ]
          ],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
              [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                [sym("dst"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]],
                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("to_slot")],
                0n,
                [sym("+"), sym("dst"), sym("totb")]
              ],
              [sym("store"), sym("i64"), sym("dp"), 0n, sym("hdr")],
              [
                sym("if"),
                [sym("=="), sym("totb"), 24n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                  [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("totb"), 16n],
                  [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                  [
                    sym("if"),
                    [sym("=="), sym("totb"), 32n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                      [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                      [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("totb"), 40n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                        [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                        [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]],
                        [sym("store"), sym("i64"), sym("dp"), 32n, [sym("load"), sym("i64"), sym("op"), 32n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("totb"), 48n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                          [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                          [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]],
                          [sym("store"), sym("i64"), sym("dp"), 32n, [sym("load"), sym("i64"), sym("op"), 32n]],
                          [sym("store"), sym("i64"), sym("dp"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                        ],
                        [
                          sym("let"),
                          [
                            [sym("sp"), sym("i64"), [sym("+"), sym("obj"), 8n]],
                            [sym("wp"), sym("i64"), [sym("+"), sym("dst"), 8n]],
                            [sym("end_p"), sym("i64"), [sym("+"), sym("dst"), sym("totb")]]
                          ],
                          [
                            sym("while"),
                            [sym("u<="), [sym("+"), sym("wp"), 16n], sym("end_p")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("wp")],
                              0n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]
                            ],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("wp")],
                              8n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n]
                            ],
                            [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 16n]],
                            [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 16n]]
                          ],
                          [
                            sym("if"),
                            [sym("u<"), sym("wp"), sym("end_p")],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("wp")],
                              0n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), sym("dst"), 1n]],
              [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
            ]
          ]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cur"), sym("i64"), sym("s_i")],
          [
            sym("nsz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
              [sym("-"), sym("ne"), sym("ns")],
              0n
            ]
          ],
          [
            sym("osz"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("is_maj"), 0n],
                [sym("!="), sym("os"), 0n],
                [sym("u>"), sym("oe"), sym("os")]
              ],
              [sym("-"), sym("oe"), sym("os")],
              0n
            ]
          ],
          [
            sym("sbin_tab"),
            sym("i64"),
            [
              sym("if"),
              [sym("or"), [sym("!="), sym("is_maj"), 0n], [sym("=="), sym("os"), 0n]],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648n]], 0n],
              0n
            ]
          ],
          [sym("to_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("cur"), sym("e_i")],
          [
            sym("let*"),
            [
              [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]
            ],
            [
              sym("if"),
              [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
              [
                sym("let"),
                [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")],
                    [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")]
                  ],
                  [
                    sym("let"),
                    [[sym("chdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("cur")],
                        0n,
                        [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_p")], 0n, sym("chdr")],
                        [
                          sym("let"),
                          [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                          [
                            sym("if"),
                            [sym("=="), sym("ctot"), 24n],
                            [
                              sym("progn"),
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("to_p")],
                                8n,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                              ],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("to_p")],
                                16n,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("ctot"), 16n],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("to_p")],
                                8n,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 32n],
                                [
                                  sym("progn"),
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("to_p")],
                                    8n,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                  ],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("to_p")],
                                    16n,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                                  ],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("to_p")],
                                    24n,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 40n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("store"),
                                      sym("i64"),
                                      [sym("i64->ptr"), sym("to_p")],
                                      8n,
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                    ],
                                    [
                                      sym("store"),
                                      sym("i64"),
                                      [sym("i64->ptr"), sym("to_p")],
                                      16n,
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                                    ],
                                    [
                                      sym("store"),
                                      sym("i64"),
                                      [sym("i64->ptr"), sym("to_p")],
                                      24n,
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24n]
                                    ],
                                    [
                                      sym("store"),
                                      sym("i64"),
                                      [sym("i64->ptr"), sym("to_p")],
                                      32n,
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 32n]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 48n],
                                    [
                                      sym("progn"),
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        8n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                                      ],
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        16n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
                                      ],
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        24n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24n]
                                      ],
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        32n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 32n]
                                      ],
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("to_p")],
                                        40n,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 40n]
                                      ]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("off"), sym("i64"), 8n]],
                                      [
                                        sym("while"),
                                        [sym("u<"), sym("off"), sym("ctot")],
                                        [
                                          sym("store"),
                                          sym("i64"),
                                          [sym("i64->ptr"), [sym("+"), sym("to_p"), sym("off")]],
                                          0n,
                                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("obj"), sym("off")]], 0n]
                                        ],
                                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n, [sym("or"), sym("to_p"), 1n]],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, [sym("or"), sym("to_p"), sym("tg")]],
                          [sym("set!"), sym("to_p"), [sym("+"), sym("to_p"), sym("ctot")]]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("tg"), 2n], [sym("!="), sym("sbin_tab"), 0n]],
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 144n],
                      [
                        sym("let"),
                        [
                          [sym("m"), sym("i64"), [sym("-"), sym("obj"), 16n]],
                          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sbin_tab")], 8n]],
                          [sym("sep"), sym("i64"), [sym("+"), sym("sbin_tab"), 16n]],
                          [sym("si"), sym("i64"), 0n]
                        ],
                        [
                          sym("while"),
                          [sym("<"), sym("si"), sym("slen")],
                          [
                            sym("let"),
                            [[sym("soff"), sym("i64"), [sym("shl"), sym("si"), 4n]]],
                            [
                              sym("if"),
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sep")], sym("soff")], sym("m")],
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sep")], [sym("+"), sym("soff"), 8n], 1n],
                                [sym("break")]
                              ]
                            ]
                          ],
                          [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n, sym("to_p")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_gc_scan_major_loop",
      [
        [sym("scan_s"), sym("i64")],
        [sym("to_p_in"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("nsz"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("osz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("scan"), sym("i64"), sym("scan_s")],
          [sym("to_p"), sym("ptr"), [sym("i64->ptr"), sym("to_p_in")]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("scan"), [sym("ptr->i64"), sym("to_p")]],
          [
            sym("let*"),
            [
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 8n],
              [
                sym("let"),
                [
                  [sym("ps"), sym("i64"), sym("scan")],
                  [sym("ov0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8n]],
                  [sym("ov1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16n]]
                ],
                [sym("set!"), sym("scan"), [sym("+"), sym("scan"), 24n]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u<"), [sym("-"), sym("ov0"), sym("os")], sym("osz")],
                    [sym("u<"), [sym("-"), sym("ov0"), sym("ns")], sym("nsz")]
                  ],
                  [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("ov0"), 7n]]],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                      [
                        sym("let*"),
                        [
                          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ov0"), sym("tg")]]],
                          [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ps"), 8n]],
                            0n,
                            [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                          ],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                            [
                              sym("let"),
                              [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 24n],
                                [
                                  sym("vstore"),
                                  [sym("vec"), sym("i8"), 16n],
                                  sym("to_p"),
                                  8n,
                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 16n],
                                  [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 32n],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                      [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16n],
                                        sym("to_p"),
                                        16n,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 40n],
                                      [
                                        sym("progn"),
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          8n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                        ],
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          24n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 48n],
                                        [
                                          sym("progn"),
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            8n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                          ],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            24n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                          ],
                                          [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("u>="), sym("ctot"), 56n],
                                          [
                                            sym("let"),
                                            [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 16n]]],
                                            [
                                              sym("while"),
                                              [sym(">="), sym("off"), 8n],
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                sym("off"),
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                              ],
                                              [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                                            ],
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              8n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("ps"), 8n]],
                                0n,
                                [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                              ],
                              [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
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
                    sym("or"),
                    [sym("u<"), [sym("-"), sym("ov1"), sym("os")], sym("osz")],
                    [sym("u<"), [sym("-"), sym("ov1"), sym("ns")], sym("nsz")]
                  ],
                  [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("ov1"), 7n]]],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                      [
                        sym("let*"),
                        [
                          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ov1"), sym("tg")]]],
                          [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ps"), 16n]],
                            0n,
                            [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                          ],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                            [
                              sym("let"),
                              [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 24n],
                                [
                                  sym("vstore"),
                                  [sym("vec"), sym("i8"), 16n],
                                  sym("to_p"),
                                  8n,
                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 16n],
                                  [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 32n],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                      [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16n],
                                        sym("to_p"),
                                        16n,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 40n],
                                      [
                                        sym("progn"),
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          8n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                        ],
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          24n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 48n],
                                        [
                                          sym("progn"),
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            8n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                          ],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            24n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                          ],
                                          [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("u>="), sym("ctot"), 56n],
                                          [
                                            sym("let"),
                                            [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 16n]]],
                                            [
                                              sym("while"),
                                              [sym(">="), sym("off"), 8n],
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                sym("off"),
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                              ],
                                              [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                                            ],
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              8n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("ps"), 16n]],
                                0n,
                                [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                              ],
                              [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                  [sym("sb"), sym("i64"), 0n],
                  [sym("se"), sym("i64"), 0n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 232n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                    [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 16n],
                    [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 104n],
                      [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8n]]],
                        [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                        [sym("set!"), sym("se"), [sym("+"), [sym("+"), sym("scan"), 16n], [sym("shl"), sym("n"), 3n]]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 168n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                          [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24n]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sub"), 32n],
                          [
                            sym("progn"),
                            [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 32n]],
                            [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("=="), sym("sub"), 24n],
                              [sym("=="), sym("sub"), 40n],
                              [sym("=="), sym("sub"), 120n],
                              [sym("=="), sym("sub"), 152n],
                              [sym("=="), sym("sub"), 176n],
                              [sym("=="), sym("sub"), 200n]
                            ],
                            [
                              sym("progn"),
                              [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8n]],
                              [sym("set!"), sym("se"), [sym("+"), sym("scan"), 16n]]
                            ],
                            [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]],
                [
                  sym("while"),
                  [sym("u<"), sym("sb"), sym("se")],
                  [
                    sym("let"),
                    [[sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0n]]],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("u<"), [sym("-"), sym("ov"), sym("os")], sym("osz")],
                        [sym("u<"), [sym("-"), sym("ov"), sym("ns")], sym("nsz")]
                      ],
                      [
                        sym("let"),
                        [[sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]],
                        [
                          sym("if"),
                          [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                          [
                            sym("let*"),
                            [
                              [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ov"), sym("tg")]]],
                              [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                            ],
                            [
                              sym("if"),
                              [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("sb")],
                                0n,
                                [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                              ],
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                                [
                                  sym("let"),
                                  [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 24n],
                                    [
                                      sym("vstore"),
                                      [sym("vec"), sym("i8"), 16n],
                                      sym("to_p"),
                                      8n,
                                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 16n],
                                      [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 32n],
                                        [
                                          sym("progn"),
                                          [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            16n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("=="), sym("ctot"), 40n],
                                          [
                                            sym("progn"),
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              8n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                            ],
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              24n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("=="), sym("ctot"), 48n],
                                            [
                                              sym("progn"),
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                8n,
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                              ],
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                24n,
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                              ],
                                              [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                            ],
                                            [
                                              sym("if"),
                                              [sym("u>="), sym("ctot"), 56n],
                                              [
                                                sym("let"),
                                                [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 16n]]],
                                                [
                                                  sym("while"),
                                                  [sym(">="), sym("off"), 8n],
                                                  [
                                                    sym("vstore"),
                                                    [sym("vec"), sym("i8"), 16n],
                                                    sym("to_p"),
                                                    sym("off"),
                                                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                                  ],
                                                  [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                                                ],
                                                [
                                                  sym("vstore"),
                                                  [sym("vec"), sym("i8"), 16n],
                                                  sym("to_p"),
                                                  8n,
                                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("sb")],
                                    0n,
                                    [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                                  ],
                                  [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                                ]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8n]]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), [sym("ptr->i64"), sym("to_p")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_gc_scan_major_loop_sbin",
      [
        [sym("scan_s"), sym("i64")],
        [sym("to_p_in"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("nsz"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("osz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("scan"), sym("i64"), sym("scan_s")],
          [
            sym("sbin_tab"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648n]], 0n]
          ],
          [sym("to_p"), sym("ptr"), [sym("i64->ptr"), sym("to_p_in")]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("scan"), [sym("ptr->i64"), sym("to_p")]],
          [
            sym("let*"),
            [
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
              [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
              [sym("sb"), sym("i64"), 0n],
              [sym("se"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 8n],
              [
                sym("progn"),
                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8n]],
                [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 232n],
                [
                  sym("progn"),
                  [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                  [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 16n],
                  [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 104n],
                    [
                      sym("let"),
                      [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8n]]],
                      [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                      [sym("set!"), sym("se"), [sym("+"), [sym("+"), sym("scan"), 16n], [sym("shl"), sym("n"), 3n]]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 168n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                        [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 32n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 32n]],
                          [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), sym("sub"), 24n],
                            [sym("=="), sym("sub"), 40n],
                            [sym("=="), sym("sub"), 120n],
                            [sym("=="), sym("sub"), 152n],
                            [sym("=="), sym("sub"), 176n],
                            [sym("=="), sym("sub"), 200n]
                          ],
                          [
                            sym("progn"),
                            [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8n]],
                            [sym("set!"), sym("se"), [sym("+"), sym("scan"), 16n]]
                          ],
                          [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]],
            [
              sym("while"),
              [sym("u<"), sym("sb"), sym("se")],
              [
                sym("let*"),
                [
                  [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0n]],
                  [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]
                ],
                [
                  sym("if"),
                  [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                  [
                    sym("let"),
                    [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")],
                        [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                          [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("sb")],
                            0n,
                            [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                          ],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                            [
                              sym("let"),
                              [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 24n],
                                [
                                  sym("vstore"),
                                  [sym("vec"), sym("i8"), 16n],
                                  sym("to_p"),
                                  8n,
                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 16n],
                                  [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 32n],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                      [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16n],
                                        sym("to_p"),
                                        16n,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 40n],
                                      [
                                        sym("progn"),
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          8n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                        ],
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          24n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 48n],
                                        [
                                          sym("progn"),
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            8n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                          ],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            24n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                          ],
                                          [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                        ],
                                        [
                                          sym("let"),
                                          [[sym("end"), sym("i64"), [sym("-"), sym("ctot"), 16n]], [sym("off"), sym("i64"), 8n]],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            sym("end"),
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("end")]
                                          ],
                                          [
                                            sym("while"),
                                            [sym("<"), sym("off"), sym("end")],
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              sym("off"),
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                            ],
                                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 16n]]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("sb")],
                                0n,
                                [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                              ],
                              [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("tg"), 2n], [sym("!="), sym("sbin_tab"), 0n]],
                        [
                          sym("if"),
                          [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 144n],
                          [
                            sym("let"),
                            [
                              [sym("m"), sym("i64"), [sym("-"), sym("obj"), 16n]],
                              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sbin_tab")], 8n]],
                              [sym("sep"), sym("i64"), [sym("+"), sym("sbin_tab"), 16n]],
                              [sym("si"), sym("i64"), 0n]
                            ],
                            [
                              sym("while"),
                              [sym("<"), sym("si"), sym("slen")],
                              [
                                sym("let"),
                                [[sym("soff"), sym("i64"), [sym("shl"), sym("si"), 4n]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sep")], sym("soff")], sym("m")],
                                  [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sep")], [sym("+"), sym("soff"), 8n], 1n],
                                    [sym("break")]
                                  ]
                                ]
                              ],
                              [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8n]]
            ]
          ]
        ],
        [sym("ret"), [sym("ptr->i64"), sym("to_p")]]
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
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
          [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
          [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 8n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_w1s_gc_scan_range_2gen",
              [sym("+"), sym("p"), 8n],
              [sym("+"), sym("p"), 24n],
              sym("ns"),
              sym("ne"),
              sym("os"),
              sym("oe"),
              sym("to_slot"),
              sym("is_maj")
            ],
            [sym("ret"), [sym("+"), sym("p"), 24n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("sub"), 24n],
              [sym("=="), sym("sub"), 40n],
              [sym("=="), sym("sub"), 120n],
              [sym("=="), sym("sub"), 152n],
              [sym("=="), sym("sub"), 176n],
              [sym("=="), sym("sub"), 200n]
            ],
            [
              sym("call-void"),
              "rt_w1s_gc_scan_range_2gen",
              [sym("+"), sym("p"), 8n],
              [sym("+"), sym("p"), 16n],
              sym("ns"),
              sym("ne"),
              sym("os"),
              sym("oe"),
              sym("to_slot"),
              sym("is_maj")
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 32n],
              [
                sym("call-void"),
                "rt_w1s_gc_scan_range_2gen",
                [sym("+"), sym("p"), 32n],
                [sym("+"), sym("p"), sym("totb")],
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                sym("is_maj")
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 104n],
                [
                  sym("let"),
                  [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), 8n]], 0n]]],
                  [
                    sym("call-void"),
                    "rt_w1s_gc_scan_range_2gen",
                    [sym("+"), sym("p"), 16n],
                    [sym("+"), sym("p"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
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
                  [sym("=="), sym("sub"), 168n],
                  [
                    sym("call-void"),
                    "rt_w1s_gc_scan_range_2gen",
                    [sym("+"), sym("p"), 16n],
                    [sym("+"), sym("p"), 24n],
                    sym("ns"),
                    sym("ne"),
                    sym("os"),
                    sym("oe"),
                    sym("to_slot"),
                    sym("is_maj")
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [
                      sym("call-void"),
                      "rt_w1s_gc_scan_range_2gen",
                      [sym("+"), sym("p"), 16n],
                      [sym("+"), sym("p"), sym("totb")],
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
          ]
        ],
        [sym("ret"), [sym("+"), sym("p"), sym("totb")]]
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
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
          [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]]
        ],
        [
          sym("let*"),
          [
            [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
            [sym("dst"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]],
            [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("to_slot")],
            0n,
            [sym("+"), sym("dst"), sym("totb")]
          ],
          [sym("store"), sym("i64"), sym("dp"), 0n, sym("hdr")],
          [
            sym("if"),
            [sym("=="), sym("totb"), 24n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
              [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("totb"), 16n],
              [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
              [
                sym("if"),
                [sym("=="), sym("totb"), 32n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                  [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                  [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("totb"), 40n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                    [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                    [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]],
                    [sym("store"), sym("i64"), sym("dp"), 32n, [sym("load"), sym("i64"), sym("op"), 32n]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("totb"), 48n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                      [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                      [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]],
                      [sym("store"), sym("i64"), sym("dp"), 32n, [sym("load"), sym("i64"), sym("op"), 32n]],
                      [sym("store"), sym("i64"), sym("dp"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("sp"), sym("i64"), [sym("+"), sym("obj"), 8n]],
                        [sym("wp"), sym("i64"), [sym("+"), sym("dst"), 8n]],
                        [sym("end_p"), sym("i64"), [sym("+"), sym("dst"), sym("totb")]]
                      ],
                      [
                        sym("while"),
                        [sym("u<="), [sym("+"), sym("wp"), 16n], sym("end_p")],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("wp")],
                          0n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("wp")],
                          8n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n]
                        ],
                        [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 16n]],
                        [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 16n]]
                      ],
                      [
                        sym("if"),
                        [sym("u<"), sym("wp"), sym("end_p")],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("wp")],
                          0n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), sym("dst"), 1n]],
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cur"), sym("i64"), sym("s_i")],
          [
            sym("to_p"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]]
          ]
        ],
        [
          sym("while"),
          [sym("u<"), sym("cur"), sym("e_i")],
          [
            sym("let"),
            [[sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
            [
              sym("if"),
              [sym("u<"), [sym("-"), sym("ov"), sym("ns")], sym("nsz")],
              [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]],
                [
                  sym("if"),
                  [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                  [
                    sym("let*"),
                    [
                      [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ov"), sym("tg")]]],
                      [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("cur")],
                        0n,
                        [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                        [
                          sym("let"),
                          [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                          [
                            sym("if"),
                            [sym("=="), sym("ctot"), 24n],
                            [
                              sym("vstore"),
                              [sym("vec"), sym("i8"), 16n],
                              sym("to_p"),
                              8n,
                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("ctot"), 16n],
                              [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 32n],
                                [
                                  sym("progn"),
                                  [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                  [
                                    sym("vstore"),
                                    [sym("vec"), sym("i8"), 16n],
                                    sym("to_p"),
                                    16n,
                                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 40n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("vstore"),
                                      [sym("vec"), sym("i8"), 16n],
                                      sym("to_p"),
                                      8n,
                                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                    ],
                                    [
                                      sym("vstore"),
                                      [sym("vec"), sym("i8"), 16n],
                                      sym("to_p"),
                                      24n,
                                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 48n],
                                    [
                                      sym("progn"),
                                      [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16n],
                                        sym("to_p"),
                                        8n,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                      ],
                                      [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16n],
                                        sym("to_p"),
                                        24n,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                      ],
                                      [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("u>="), sym("ctot"), 56n],
                                      [
                                        sym("let"),
                                        [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 16n]]],
                                        [
                                          sym("while"),
                                          [sym(">="), sym("off"), 8n],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            sym("off"),
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                          ],
                                          [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                                        ],
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          8n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("cur")],
                            0n,
                            [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                          ],
                          [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n, [sym("ptr->i64"), sym("to_p")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_gc_scan_minor_loop",
      [
        [sym("scan_s"), sym("i64")],
        [sym("to_p_in"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("nsz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("scan"), sym("i64"), sym("scan_s")],
          [sym("to_p"), sym("ptr"), [sym("i64->ptr"), sym("to_p_in")]],
          [sym("tagged_span"), sym("i64"), [sym("and"), [sym("+"), sym("nsz"), 7n], -8n]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("scan"), [sym("ptr->i64"), sym("to_p")]],
          [
            sym("let*"),
            [
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 8n],
              [
                sym("let"),
                [
                  [sym("ps"), sym("i64"), sym("scan")],
                  [sym("ov0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8n]],
                  [sym("ov1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16n]]
                ],
                [sym("set!"), sym("scan"), [sym("+"), sym("scan"), 24n]],
                [
                  sym("if"),
                  [sym("u<"), [sym("-"), sym("ov0"), sym("ns")], sym("tagged_span")],
                  [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("ov0"), 7n]]],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                      [
                        sym("let*"),
                        [
                          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("and"), sym("ov0"), -8n]]],
                          [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ps"), 8n]],
                            0n,
                            [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                          ],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                            [
                              sym("let"),
                              [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 24n],
                                [
                                  sym("vstore"),
                                  [sym("vec"), sym("i8"), 16n],
                                  sym("to_p"),
                                  8n,
                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 16n],
                                  [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 32n],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                      [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16n],
                                        sym("to_p"),
                                        16n,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 40n],
                                      [
                                        sym("progn"),
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          8n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                        ],
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          24n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 48n],
                                        [
                                          sym("progn"),
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            8n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                          ],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            24n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                          ],
                                          [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("u>="), sym("ctot"), 56n],
                                          [
                                            sym("let"),
                                            [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 16n]]],
                                            [
                                              sym("while"),
                                              [sym(">="), sym("off"), 8n],
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                sym("off"),
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                              ],
                                              [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                                            ],
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              8n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("ps"), 8n]],
                                0n,
                                [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                              ],
                              [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("u<"), [sym("-"), sym("ov1"), sym("ns")], sym("tagged_span")],
                  [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("ov1"), 7n]]],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                      [
                        sym("let*"),
                        [
                          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("and"), sym("ov1"), -8n]]],
                          [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ps"), 16n]],
                            0n,
                            [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                          ],
                          [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                            [
                              sym("let"),
                              [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                              [
                                sym("if"),
                                [sym("=="), sym("ctot"), 24n],
                                [
                                  sym("vstore"),
                                  [sym("vec"), sym("i8"), 16n],
                                  sym("to_p"),
                                  8n,
                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("ctot"), 16n],
                                  [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 32n],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                      [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16n],
                                        sym("to_p"),
                                        16n,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 40n],
                                      [
                                        sym("progn"),
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          8n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                        ],
                                        [
                                          sym("vstore"),
                                          [sym("vec"), sym("i8"), 16n],
                                          sym("to_p"),
                                          24n,
                                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 48n],
                                        [
                                          sym("progn"),
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            8n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                          ],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            24n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                          ],
                                          [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("u>="), sym("ctot"), 56n],
                                          [
                                            sym("let"),
                                            [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 16n]]],
                                            [
                                              sym("while"),
                                              [sym(">="), sym("off"), 8n],
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                sym("off"),
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                              ],
                                              [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                                            ],
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              8n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("ps"), 16n]],
                                0n,
                                [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                              ],
                              [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                  [sym("sb"), sym("i64"), 0n],
                  [sym("se"), sym("i64"), 0n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 232n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                    [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 16n],
                    [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 104n],
                      [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8n]]],
                        [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                        [sym("set!"), sym("se"), [sym("+"), [sym("+"), sym("scan"), 16n], [sym("shl"), sym("n"), 3n]]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 168n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16n]],
                          [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24n]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sub"), 32n],
                          [
                            sym("progn"),
                            [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 32n]],
                            [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                          ],
                          [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("shr"), 38305832n, [sym("shr"), sym("sub"), 3n]], 1n], 0n],
                            [
                              sym("progn"),
                              [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8n]],
                              [sym("set!"), sym("se"), [sym("+"), sym("scan"), 16n]]
                            ],
                            [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]],
                [
                  sym("while"),
                  [sym("u<"), sym("sb"), sym("se")],
                  [
                    sym("let"),
                    [[sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0n]]],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("ov"), sym("ns")], sym("tagged_span")],
                      [
                        sym("let"),
                        [[sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]],
                        [
                          sym("if"),
                          [sym("u<"), [sym("-"), sym("tg"), 1n], 6n],
                          [
                            sym("let*"),
                            [
                              [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("and"), sym("ov"), -8n]]],
                              [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]]
                            ],
                            [
                              sym("if"),
                              [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                              [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("sb")],
                                0n,
                                [sym("or"), [sym("-"), sym("chdr"), 1n], sym("tg")]
                              ],
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), sym("to_p"), 0n, sym("chdr")],
                                [
                                  sym("let"),
                                  [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 24n],
                                    [
                                      sym("vstore"),
                                      [sym("vec"), sym("i8"), 16n],
                                      sym("to_p"),
                                      8n,
                                      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("ctot"), 16n],
                                      [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("ctot"), 32n],
                                        [
                                          sym("progn"),
                                          [sym("store"), sym("i64"), sym("to_p"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                                          [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16n],
                                            sym("to_p"),
                                            16n,
                                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [sym("=="), sym("ctot"), 40n],
                                          [
                                            sym("progn"),
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              8n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                            ],
                                            [
                                              sym("vstore"),
                                              [sym("vec"), sym("i8"), 16n],
                                              sym("to_p"),
                                              24n,
                                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                            ]
                                          ],
                                          [
                                            sym("if"),
                                            [sym("=="), sym("ctot"), 48n],
                                            [
                                              sym("progn"),
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                8n,
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                              ],
                                              [
                                                sym("vstore"),
                                                [sym("vec"), sym("i8"), 16n],
                                                sym("to_p"),
                                                24n,
                                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                                              ],
                                              [sym("store"), sym("i64"), sym("to_p"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                                            ],
                                            [
                                              sym("if"),
                                              [sym("u>="), sym("ctot"), 56n],
                                              [
                                                sym("let"),
                                                [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 16n]]],
                                                [
                                                  sym("while"),
                                                  [sym(">="), sym("off"), 8n],
                                                  [
                                                    sym("vstore"),
                                                    [sym("vec"), sym("i8"), 16n],
                                                    sym("to_p"),
                                                    sym("off"),
                                                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                                  ],
                                                  [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                                                ],
                                                [
                                                  sym("vstore"),
                                                  [sym("vec"), sym("i8"), 16n],
                                                  sym("to_p"),
                                                  8n,
                                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                                                ]
                                              ]
                                            ]
                                          ]
                                        ]
                                      ]
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1n]],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("sb")],
                                    0n,
                                    [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                                  ],
                                  [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                                ]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8n]]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), [sym("ptr->i64"), sym("to_p")]]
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
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0n]],
          [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
          [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 8n],
          [
            sym("let*"),
            [
              [sym("ov0"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]],
              [sym("tg0"), sym("i64"), [sym("and"), sym("ov0"), 7n]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("tg0"), 0n], [sym("!="), sym("ov0"), 7n]],
              [
                sym("let"),
                [[sym("obj0"), sym("i64"), [sym("-"), sym("ov0"), sym("tg0")]]],
                [
                  sym("if"),
                  [sym("u<"), [sym("-"), sym("obj0"), sym("ns")], sym("nsz")],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("pp"),
                    8n,
                    [sym("call"), "rt_w1s_gc_copy_nursery", sym("obj0"), sym("tg0"), sym("to_slot")]
                  ]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("ov1"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]],
                [sym("tg1"), sym("i64"), [sym("and"), sym("ov1"), 7n]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("tg1"), 0n], [sym("!="), sym("ov1"), 7n]],
                [
                  sym("let"),
                  [[sym("obj1"), sym("i64"), [sym("-"), sym("ov1"), sym("tg1")]]],
                  [
                    sym("if"),
                    [sym("u<"), [sym("-"), sym("obj1"), sym("ns")], sym("nsz")],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("pp"),
                      16n,
                      [sym("call"), "rt_w1s_gc_copy_nursery", sym("obj1"), sym("tg1"), sym("to_slot")]
                    ]
                  ]
                ]
              ]
            ],
            [sym("ret"), [sym("+"), sym("p"), 24n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("sub"), 24n],
              [sym("=="), sym("sub"), 40n],
              [sym("=="), sym("sub"), 120n],
              [sym("=="), sym("sub"), 152n],
              [sym("=="), sym("sub"), 176n],
              [sym("=="), sym("sub"), 200n]
            ],
            [
              sym("let*"),
              [
                [sym("ov"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]],
                [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("ov"), 7n]],
                [
                  sym("let"),
                  [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                  [
                    sym("if"),
                    [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("pp"),
                      8n,
                      [sym("call"), "rt_w1s_gc_copy_nursery", sym("obj"), sym("tg"), sym("to_slot")]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 32n],
              [
                sym("call-void"),
                "rt_w1s_gc_scan_range_minor",
                [sym("+"), sym("p"), 32n],
                [sym("+"), sym("p"), sym("totb")],
                sym("ns"),
                sym("nsz"),
                sym("to_slot")
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 104n],
                [
                  sym("let"),
                  [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]]],
                  [
                    sym("call-void"),
                    "rt_w1s_gc_scan_range_minor",
                    [sym("+"), sym("p"), 16n],
                    [sym("+"), sym("p"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
                    sym("ns"),
                    sym("nsz"),
                    sym("to_slot")
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 168n],
                  [
                    sym("let*"),
                    [
                      [sym("ov"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]],
                      [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("ov"), 7n]],
                      [
                        sym("let"),
                        [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                        [
                          sym("if"),
                          [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                          [
                            sym("store"),
                            sym("i64"),
                            sym("pp"),
                            16n,
                            [sym("call"), "rt_w1s_gc_copy_nursery", sym("obj"), sym("tg"), sym("to_slot")]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [
                      sym("call-void"),
                      "rt_w1s_gc_scan_range_minor",
                      [sym("+"), sym("p"), 16n],
                      [sym("+"), sym("p"), sym("totb")],
                      sym("ns"),
                      sym("nsz"),
                      sym("to_slot")
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), [sym("+"), sym("p"), sym("totb")]]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur_fp"), sym("i64"), [sym("fp-get")]]],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("cur_fp"), 0n], [sym("=="), [sym("and"), sym("cur_fp"), 7n], 0n]],
          [
            sym("let"),
            [
              [
                sym("nslots"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
              [
                sym("let"),
                [
                  [sym("s_beg"), sym("i64"), [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]]],
                  [sym("s_end"), sym("i64"), [sym("-"), sym("cur_fp"), 8n]]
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
          [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0n]]
        ]
      ],
      [
        sym("let"),
        [[sym("seg"), sym("i64"), [sym("tc-load"), sym("ffi-saved-fp")]]],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("seg"), 0n], [sym("=="), [sym("and"), sym("seg"), 7n], 0n]],
          [
            sym("let"),
            [[sym("sfp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 8n]]],
            [
              sym("while"),
              [sym("and"), [sym("!="), sym("sfp"), 0n], [sym("=="), [sym("and"), sym("sfp"), 7n], 0n]],
              [
                sym("let"),
                [
                  [
                    sym("nslots"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sfp"), 8n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
                  [
                    sym("let"),
                    [
                      [sym("s_beg"), sym("i64"), [sym("-"), sym("sfp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]]],
                      [sym("s_end"), sym("i64"), [sym("-"), sym("sfp"), 8n]]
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
              [sym("set!"), sym("sfp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sfp")], 0n]]
            ]
          ],
          [sym("set!"), sym("seg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 0n]]
        ]
      ],
      [
        sym("call-void"),
        "rt_w1s_gc_scan_range_minor",
        [sym("+"), sym("tc"), 232n],
        [sym("+"), sym("tc"), 264n],
        sym("ns"),
        sym("nsz"),
        sym("to_slot")
      ],
      [
        sym("call-void"),
        "rt_w1s_gc_scan_range_minor",
        [sym("+"), sym("tc"), 65480n],
        [sym("+"), sym("tc"), 65488n],
        sym("ns"),
        sym("nsz"),
        sym("to_slot")
      ],
      [
        sym("call-void"),
        "rt_w1s_gc_scan_range_minor",
        [sym("+"), sym("tc"), 69744n],
        [sym("+"), sym("tc"), 69800n],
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
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
          ],
          [
            sym("jre"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
          ],
          [
            sym("jrs2"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n]
          ],
          [
            sym("jre2"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("jrs"), 0n], [sym("u<"), sym("jrs"), sym("jre")]],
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
          [sym("and"), [sym("!="), sym("jrs2"), 0n], [sym("u<"), sym("jrs2"), sym("jre2")]],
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
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
            ]
          ],
          [
            sym("while"),
            [sym("!="), sym("jnode"), 0n],
            [
              sym("let"),
              [
                [
                  sym("cs"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554408n]], 0n]
                ],
                [
                  sym("ce"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554416n]], 0n]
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
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554424n]], 0n]
            ]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
        [
          sym("if"),
          [sym(">"), sym("eargc"), 0n],
          [
            sym("call-void"),
            "rt_w1s_gc_scan_range_minor",
            [sym("+"), sym("tc"), 512n],
            [sym("+"), sym("tc"), [sym("+"), 512n, [sym("*"), sym("eargc"), 8n]]],
            sym("ns"),
            sym("nsz"),
            sym("to_slot")
          ]
        ]
      ],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("non-main")], 0n],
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
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n],
              0n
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
          [sym("ri"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("rbuf"), 0n], [sym(">"), sym("rcnt"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("ri"), sym("rcnt")],
            [
              sym("let"),
              [
                [
                  sym("slot_addr"),
                  sym("i64"),
                  [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8n, 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("slot_addr"), 1n], 0n],
                [
                  sym("let"),
                  [[sym("wob"), sym("i64"), [sym("-"), sym("slot_addr"), 1n]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wob")], 0n], 1n], 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("_wnx"),
                          sym("i64"),
                          [sym("call"), "rt_w1s_gc_scan_obj_minor", sym("wob"), sym("ns"), sym("nsz"), sym("to_slot")]
                        ]
                      ],
                      [sym("set!"), sym("_wnx"), 0n]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0n]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7n]]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("ov"), 7n]],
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
                          0n,
                          [sym("call"), "rt_w1s_gc_copy_nursery", sym("obj"), sym("tg"), sym("to_slot")]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("prev_addr"), sym("i64"), [sym("+"), sym("tc"), 104n]],
          [sym("cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]],
          [
            sym("nsz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
              [sym("-"), sym("ne"), sym("ns")],
              0n
            ]
          ],
          [
            sym("osz"),
            sym("i64"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("is_maj"), 0n],
                [sym("!="), sym("os"), 0n],
                [sym("u>"), sym("oe"), sym("os")]
              ],
              [sym("-"), sym("oe"), sym("os")],
              0n
            ]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [
                sym("nxt"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 24n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u<"), [sym("-"), sym("cur"), sym("ns")], sym("nsz")],
                [sym("u<"), [sym("-"), sym("cur"), sym("os")], sym("osz")]
              ],
              [
                sym("let"),
                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                  [
                    sym("let"),
                    [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1n]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0n, sym("moved")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24n]], 0n, sym("nxt")],
                    [sym("set!"), sym("prev_addr"), [sym("+"), sym("moved"), 24n]]
                  ],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0n, sym("nxt")],
                    [
                      sym("let"),
                      [[sym("wsp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_weak_swept"]]]],
                      [
                        sym("store"),
                        sym("i64"),
                        sym("wsp"),
                        0n,
                        [sym("+"), [sym("load"), sym("i64"), sym("wsp"), 0n], 1n]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("prev_addr"), [sym("+"), sym("cur"), 24n]]
            ],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
            0n
          ],
          [
            sym("let"),
            [[sym("dirty"), sym("i64"), [sym("tc-load"), sym("weak-sym-dirty")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("dirty"), 1n], 0n],
                [sym("and"), [sym("!="), sym("is_maj"), 0n], [sym("!="), [sym("and"), sym("dirty"), 2n], 0n]]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("bkts"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                  ],
                  [sym("bend"), sym("i64"), [sym("+"), sym("bkts"), 131072n]],
                  [sym("bp"), sym("i64"), sym("bkts")],
                  [sym("any_surv"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("u<"), sym("bp"), sym("bend")],
                  [
                    sym("let"),
                    [[sym("scur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("scur"), 0n],
                      [
                        sym("let"),
                        [[sym("pa"), sym("i64"), sym("bp")]],
                        [
                          sym("while"),
                          [sym("!="), sym("scur"), 0n],
                          [
                            sym("let"),
                            [
                              [
                                sym("snxt"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("scur"), 24n]], 0n]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u<"), [sym("-"), sym("scur"), sym("ns")], sym("nsz")],
                                [sym("u<"), [sym("-"), sym("scur"), sym("os")], sym("osz")]
                              ],
                              [
                                sym("let"),
                                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scur")], 0n]]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                                  [
                                    sym("let"),
                                    [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1n]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("moved")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24n]], 0n, sym("snxt")],
                                    [sym("set!"), sym("pa"), [sym("+"), sym("moved"), 24n]],
                                    [sym("set!"), sym("any_surv"), 1n]
                                  ],
                                  [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("snxt")],
                                    [
                                      sym("let"),
                                      [[sym("wsp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_weak_swept"]]]],
                                      [
                                        sym("store"),
                                        sym("i64"),
                                        sym("wsp"),
                                        0n,
                                        [sym("+"), [sym("load"), sym("i64"), sym("wsp"), 0n], 1n]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("set!"), sym("pa"), [sym("+"), sym("scur"), 24n]]
                            ],
                            [sym("set!"), sym("scur"), sym("snxt")]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("bp"), [sym("+"), sym("bp"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("is_maj"), 0n],
                  [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0n], 2n, 0n]],
                  [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("old-start")], 0n],
                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0n], 1n, 0n]],
                    [
                      sym("tc-store"),
                      sym("weak-sym-dirty"),
                      [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("any_surv"), 0n], [sym("!="), [sym("and"), sym("dirty"), 2n], 0n]],
                        2n,
                        0n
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
        0n,
        0n,
        sym("to_ptr_slot"),
        0n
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur_fp"), sym("i64"), [sym("fp-get")]]],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("cur_fp"), 0n], [sym("=="), [sym("and"), sym("cur_fp"), 7n], 0n]],
          [
            sym("let"),
            [
              [
                sym("nslots"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
              [
                sym("let"),
                [
                  [sym("s_beg"), sym("i64"), [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]]],
                  [sym("s_end"), sym("i64"), [sym("-"), sym("cur_fp"), 8n]]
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
          [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0n]]
        ]
      ],
      [
        sym("let"),
        [[sym("seg"), sym("i64"), [sym("tc-load"), sym("ffi-saved-fp")]]],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("seg"), 0n], [sym("=="), [sym("and"), sym("seg"), 7n], 0n]],
          [
            sym("let"),
            [[sym("sfp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 8n]]],
            [
              sym("while"),
              [sym("and"), [sym("!="), sym("sfp"), 0n], [sym("=="), [sym("and"), sym("sfp"), 7n], 0n]],
              [
                sym("let"),
                [
                  [
                    sym("nslots"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sfp"), 8n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
                  [
                    sym("let"),
                    [
                      [sym("s_beg"), sym("i64"), [sym("-"), sym("sfp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]]],
                      [sym("s_end"), sym("i64"), [sym("-"), sym("sfp"), 8n]]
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
              [sym("set!"), sym("sfp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sfp")], 0n]]
            ]
          ],
          [sym("set!"), sym("seg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 0n]]
        ]
      ],
      [
        sym("call-void"),
        "rt_w1s_gc_scan_range_2gen",
        [sym("+"), sym("tc"), 232n],
        [sym("+"), sym("tc"), 264n],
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
        [sym("+"), sym("tc"), 65480n],
        [sym("+"), sym("tc"), 65488n],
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
        [sym("+"), sym("tc"), 69744n],
        [sym("+"), sym("tc"), 69800n],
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
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
          ],
          [
            sym("jre"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
          ],
          [
            sym("jrs2"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n]
          ],
          [
            sym("jre2"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("jrs"), 0n], [sym("u<"), sym("jrs"), sym("jre")]],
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
          [sym("and"), [sym("!="), sym("jrs2"), 0n], [sym("u<"), sym("jrs2"), sym("jre2")]],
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
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
            ]
          ],
          [
            sym("while"),
            [sym("!="), sym("jnode"), 0n],
            [
              sym("let"),
              [
                [
                  sym("cs"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554408n]], 0n]
                ],
                [
                  sym("ce"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554416n]], 0n]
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
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554424n]], 0n]
            ]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
        [
          sym("if"),
          [sym(">"), sym("eargc"), 0n],
          [
            sym("call-void"),
            "rt_w1s_gc_scan_range_2gen",
            [sym("+"), sym("tc"), 512n],
            [sym("+"), sym("tc"), [sym("+"), 512n, [sym("*"), sym("eargc"), 8n]]],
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
        [sym("=="), [sym("tc-load"), sym("non-main")], 0n],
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
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n],
              0n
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
        [sym("!="), sym("scan_rem"), 0n],
        [
          sym("let"),
          [
            [sym("rcnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
            [sym("rbuf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
            [sym("ri"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("rbuf"), 0n], [sym(">"), sym("rcnt"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("ri"), sym("rcnt")],
              [
                sym("let"),
                [
                  [
                    sym("slot_addr"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("slot_addr"), 1n], 0n],
                  [
                    sym("let"),
                    [[sym("wob"), sym("i64"), [sym("-"), sym("slot_addr"), 1n]]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("is_maj"), 0n],
                        [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wob")], 0n], 1n], 0n]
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
                        [sym("set!"), sym("_wnx"), 0n]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0n]]],
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), [sym("and"), sym("ov"), 7n], 0n], [sym("!="), sym("ov"), 7n]],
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
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0n, sym("nv")]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_run",
      null,
      sym("->"),
      null,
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
              [sym("=="), sym("sz0"), 0n],
              [sym("if"), [sym("u>"), sym("ne"), sym("ns")], [sym("-"), sym("ne"), sym("ns")], 65536n],
              sym("sz0")
            ]
          ],
          [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
          [
            sym("used_n"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>="), sym("cur_hp"), sym("ns")]],
              [sym("-"), sym("cur_hp"), sym("ns")],
              0n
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
          [
            sym("and"),
            [sym("!="), [sym("and"), sym("alt_s"), 1n], 0n],
            [sym("or"), [sym("=="), sym("os"), 0n], [sym("=="), [sym("call"), "rt_w1s_ring_ok", sym("ns")], 0n]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_ring_leave", sym("os"), sym("oe")],
            [sym("set!"), sym("alt_s"), 0n],
            [sym("set!"), sym("alt_e"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("maj_req"), 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n], 0n],
              [
                sym("let"),
                [
                  [
                    sym("sb_bytes"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n]
                  ],
                  [
                    sym("sb_cnt"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n]
                  ],
                  [
                    sym("sb_thresh"),
                    sym("i64"),
                    [sym("if"), [sym("u>"), sym("nsz"), 16777216n], sym("nsz"), 16777216n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("u>="), sym("sb_bytes"), sym("sb_thresh")], [sym("u>="), sym("sb_cnt"), 128n]],
                  [sym("set!"), sym("maj_req"), 1n]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("ftab"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("maj_req"), 0n], [sym("!="), sym("ftab"), 0n]],
                [
                  sym("let"),
                  [
                    [sym("flen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ftab")], 8n]],
                    [sym("fhd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ftab")], 24n]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [
                        sym("and"),
                        [sym(">="), sym("flen"), 64n],
                        [sym(">="), sym("flen"), [sym("shl"), [sym("shr"), sym("fhd"), 32n], 1n]]
                      ],
                      [sym(">="), [sym("and"), sym("fhd"), 4294967295n], 64n]
                    ],
                    [sym("set!"), sym("maj_req"), 1n]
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
          [
            sym("and"),
            [sym("=="), sym("os"), 0n],
            [sym("!="), sym("ns"), 0n],
            [sym("=="), sym("maj_req"), 0n]
          ],
          [
            sym("let*"),
            [
              [
                sym("init_osz"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("u>="), sym("nsz"), 1048576n]],
                  [sym("shl"), sym("nsz"), 1n],
                  [sym("if"), [sym("u<"), sym("nsz"), 65536n], 65536n, sym("nsz")]
                ]
              ],
              [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("init_osz"), 3n, 34n, -1n, 0n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
            ],
            [sym("tc-store"), sym("old-start"), sym("m")],
            [sym("tc-store"), sym("old-bump"), sym("m")],
            [sym("tc-store"), sym("old-end"), [sym("+"), sym("m"), sym("init_osz")]],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("semi-size")], 0n],
              [sym("tc-store"), sym("semi-size"), sym("init_osz")]
            ],
            [sym("set!"), sym("os"), sym("m")],
            [sym("set!"), sym("ob"), sym("m")],
            [sym("set!"), sym("oe"), [sym("+"), sym("m"), sym("init_osz")]]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("os"), 0n], [sym("=="), sym("ns"), 0n]],
          [
            sym("let"),
            [[sym("to_s"), sym("i64"), sym("alt_s")], [sym("to_e"), sym("i64"), sym("alt_e")]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("to_s"), 0n],
                [sym("u<"), [sym("-"), sym("to_e"), sym("to_s")], sym("nsz")]
              ],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("to_s"), 0n], [sym("u>"), sym("to_e"), sym("to_s")]],
                  [sym("sys-void"), sym("munmap"), sym("to_s"), [sym("-"), sym("to_e"), sym("to_s")]]
                ],
                [
                  sym("let"),
                  [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("nsz"), 3n, 34n, -1n, 0n]]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                  ],
                  [sym("set!"), sym("to_s"), sym("m")],
                  [sym("set!"), sym("to_e"), [sym("+"), sym("m"), sym("nsz")]]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("to_slot"), sym("i64"), [sym("+"), sym("tc"), 56n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n, sym("to_s")],
              [
                sym("let"),
                [[sym("new_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]]],
                [sym("tc-store"), sym("nursery-start"), sym("to_s")],
                [sym("tc-store"), sym("nursery-end"), sym("to_e")],
                [sym("tc-store"), sym("nursery-size"), [sym("-"), sym("to_e"), sym("to_s")]],
                [sym("tc-store"), sym("old-alt-start"), sym("ns")],
                [sym("tc-store"), sym("old-alt-end"), sym("ne")],
                [sym("tc-store"), sym("old-bump"), 0n],
                [sym("tc-store"), sym("is-major"), 0n],
                [sym("tc-store"), sym("remset-count"), 0n],
                [sym("tc-store"), sym("gc-minor-cnt"), [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], 1n]],
                [sym("tc-store"), sym("gc-bytes-live"), [sym("-"), sym("new_hp"), sym("to_s")]],
                [sym("hp-set"), sym("new_hp")],
                [sym("hl-set"), sym("to_e")],
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("to_e")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("new_hp")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("new_hp")]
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
            [sym("=="), sym("maj_req"), 0n],
            [sym("!="), sym("ns"), 0n],
            [sym("!="), sym("os"), 0n],
            [sym("u<="), [sym("+"), sym("ob"), sym("used_n")], sym("oe")]
          ],
          [
            sym("let"),
            [
              [sym("to_slot"), sym("i64"), [sym("+"), sym("tc"), 56n]],
              [sym("scan_s"), sym("i64"), sym("ob")],
              [
                sym("nsz_cur"),
                sym("i64"),
                [sym("if"), [sym("u>"), sym("ne"), sym("ns")], [sym("-"), sym("ne"), sym("ns")], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("ob"), sym("os")],
              [sym("call-void"), "rt_w1s_thp_hint_heap", sym("os"), [sym("-"), sym("oe"), sym("os")]]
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
              [
                [
                  sym("new_ob"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1s_gc_scan_minor_loop",
                    sym("scan_s"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n],
                    sym("ns"),
                    sym("nsz_cur")
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n, sym("new_ob")],
              [sym("call-void"), "rt_w1s_gc_sweep_syms_2gen", sym("tc"), sym("ns"), sym("ne"), 0n, 0n, 0n],
              [
                sym("call-void"),
                "rt_w1s_fut_weak_sweep",
                sym("tc"),
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                0n
              ],
              [sym("tc-store"), sym("remset-count"), 0n],
              [sym("tc-store"), sym("gc-minor-cnt"), [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], 1n]],
              [sym("tc-store"), sym("gc-bytes-live"), [sym("-"), sym("new_ob"), sym("os")]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("alt_s"), 0n],
                  [sym("=="), [sym("and"), sym("alt_s"), 1n], 0n],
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
                  [sym("tc-store"), sym("old-alt-start"), 0n],
                  [sym("tc-store"), sym("old-alt-end"), 0n]
                ]
              ],
              [sym("set!"), sym("ne"), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]],
              [sym("tc-store"), sym("nursery-end"), sym("ne")],
              [sym("hp-set"), sym("ns")],
              [sym("hl-set"), sym("ne")],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("ne")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("ns")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("ns")]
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
              [sym("if"), [sym("u>="), sym("ob"), sym("os")], [sym("-"), sym("ob"), sym("os")], 0n]
            ],
            [sym("extra_need"), sym("i64"), [sym("if"), [sym(">"), sym("maj_req"), 1n], sym("maj_req"), 0n]],
            [
              sym("need0"),
              sym("i64"),
              [sym("+"), [sym("+"), [sym("+"), sym("old_used"), sym("used_n")], sym("extra_need")], 4096n]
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
                [sym("u<"), [sym("+"), sym("semi0"), sym("nsz")], 65536n],
                65536n,
                [sym("+"), sym("semi0"), sym("nsz")]
              ]
            ],
            [sym("ring_keep"), sym("i64"), [sym("and"), sym("alt_s"), 1n]],
            [sym("ring_use"), sym("i64"), 0n],
            [sym("new_old"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("u<"), sym("new_sz"), sym("need")],
            [
              sym("if"),
              [sym("u>="), sym("new_sz"), 4294967296n],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
            ],
            [sym("set!"), sym("new_sz"), [sym("shl"), sym("new_sz"), 1n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("ring_keep"), 0n],
            [
              sym("if"),
              [sym("u<="), sym("new_sz"), 1073741824n],
              [
                sym("progn"),
                [sym("set!"), sym("new_old"), [sym("and"), sym("alt_s"), -2n]],
                [sym("set!"), sym("ring_use"), 1n]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_ring_leave", sym("os"), sym("oe")],
                [sym("set!"), sym("ring_keep"), 0n],
                [sym("set!"), sym("alt_s"), 0n],
                [sym("set!"), sym("alt_e"), 0n]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("new_old"), 0n],
              [sym("=="), sym("alt_s"), 0n],
              [sym("u<="), sym("new_sz"), 1073741824n],
              [sym("!="), [sym("call"), "rt_w1s_ring_ok", sym("ns")], 0n]
            ],
            [
              sym("let"),
              [[sym("rm"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 1073741824n, 3n, 16418n, -1n, 0n]]],
              [
                sym("if"),
                [sym("and"), [sym(">"), sym("rm"), 0n], [sym("u<="), sym("rm"), -4096n]],
                [sym("progn"), [sym("set!"), sym("new_old"), sym("rm")], [sym("set!"), sym("ring_use"), 1n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("new_old"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("new_old"), [sym("sys"), sym("mmap"), 0n, sym("new_sz"), 3n, 34n, -1n, 0n]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("new_old"), 0n], [sym("u>"), sym("new_old"), -4096n]],
                [
                  sym("let"),
                  [[sym("min_sz"), sym("i64"), [sym("and"), [sym("+"), sym("need0"), 4095n], -4096n]]],
                  [
                    sym("if"),
                    [sym("u<"), sym("min_sz"), sym("new_sz")],
                    [
                      sym("progn"),
                      [sym("set!"), sym("new_sz"), sym("min_sz")],
                      [sym("set!"), sym("new_old"), [sym("sys"), sym("mmap"), 0n, sym("new_sz"), 3n, 34n, -1n, 0n]]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("new_old"), 0n], [sym("u>"), sym("new_old"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
              ]
            ]
          ],
          [sym("call-void"), "rt_w1s_thp_hint_heap", sym("new_old"), sym("new_sz")],
          [
            sym("progn"),
            [
              sym("let*"),
              [
                [sym("tmp_slot"), sym("ptr"), [sym("alloca"), 8n]],
                [sym("to_slot"), sym("i64"), [sym("ptr->i64"), sym("tmp_slot")]],
                [
                  sym("nsz_cur"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
                    [sym("-"), sym("ne"), sym("ns")],
                    0n
                  ]
                ],
                [
                  sym("osz_cur"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
                    [sym("-"), sym("oe"), sym("os")],
                    0n
                  ]
                ]
              ],
              [sym("store"), sym("i64"), sym("tmp_slot"), 0n, sym("new_old")],
              [
                sym("call-void"),
                "rt_w1s_gc_scan_all_roots",
                sym("tc"),
                sym("ns"),
                sym("ne"),
                sym("os"),
                sym("oe"),
                sym("to_slot"),
                1n,
                0n
              ],
              [
                sym("let*"),
                [
                  [sym("to_p0"), sym("i64"), [sym("load"), sym("i64"), sym("tmp_slot"), 0n]],
                  [
                    sym("final_to"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n], 0n],
                      [
                        sym("call"),
                        "rt_w1s_gc_scan_major_loop",
                        sym("new_old"),
                        sym("to_p0"),
                        sym("ns"),
                        sym("nsz_cur"),
                        sym("os"),
                        sym("osz_cur")
                      ],
                      [
                        sym("call"),
                        "rt_w1s_gc_scan_major_loop_sbin",
                        sym("new_old"),
                        sym("to_p0"),
                        sym("ns"),
                        sym("nsz_cur"),
                        sym("os"),
                        sym("osz_cur")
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
                  1n
                ],
                [
                  sym("call-void"),
                  "rt_w1s_fut_weak_sweep",
                  sym("tc"),
                  sym("ns"),
                  sym("ne"),
                  sym("os"),
                  sym("oe"),
                  1n
                ],
                [sym("call-void"), "rt_w1s_sbin_sweep", sym("tc")],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("os"), 0n],
                    [sym("u>"), sym("oe"), sym("os")],
                    [sym("=="), sym("ring_keep"), 0n]
                  ],
                  [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                ],
                [sym("tc-store"), sym("old-start"), sym("new_old")],
                [sym("tc-store"), sym("old-end"), [sym("+"), sym("new_old"), sym("new_sz")]],
                [sym("tc-store"), sym("old-bump"), sym("final_to")],
                [
                  sym("let*"),
                  [
                    [sym("live_o"), sym("i64"), [sym("-"), sym("final_to"), sym("new_old")]],
                    [sym("s_need"), sym("i64"), [sym("shl"), sym("live_o"), 1n]],
                    [sym("s_cur"), sym("i64"), [sym("if"), [sym("=="), sym("semi0"), 0n], sym("new_sz"), sym("semi0")]]
                  ],
                  [
                    sym("while"),
                    [sym("u<="), sym("s_cur"), sym("s_need")],
                    [sym("set!"), sym("s_cur"), [sym("shl"), sym("s_cur"), 1n]]
                  ],
                  [sym("tc-store"), sym("semi-size"), sym("s_cur")],
                  [sym("tc-store"), sym("gc-bytes-live"), sym("live_o")]
                ],
                [sym("tc-store"), sym("remset-count"), 0n],
                [sym("tc-store"), sym("is-major"), 0n],
                [sym("tc-store"), sym("gc-major-cnt"), [sym("+"), [sym("tc-load"), sym("gc-major-cnt")], 1n]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("alt_s"), 0n],
                    [sym("=="), sym("ring_keep"), 0n],
                    [sym("!="), sym("alt_s"), sym("os")],
                    [sym("u>"), sym("alt_e"), sym("alt_s")]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("ns"), 0n],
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
                [sym("tc-store"), sym("old-alt-start"), 0n],
                [sym("tc-store"), sym("old-alt-end"), 0n],
                [
                  sym("if"),
                  [sym("!="), sym("ns"), 0n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("ne"), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]],
                    [sym("tc-store"), sym("nursery-end"), sym("ne")],
                    [sym("hp-set"), sym("ns")],
                    [sym("hl-set"), sym("ne")],
                    [
                      sym("if"),
                      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("ne")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("ns")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("ns")]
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
                      [sym("if"), [sym("!="), sym("ns"), 0n], [sym("-"), sym("ne"), sym("ns")], 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("ring_use"), 0n],
                    [
                      sym("call-void"),
                      "rt_w1s_old_trim",
                      sym("new_old"),
                      sym("new_sz"),
                      [sym("-"), sym("final_to"), sym("new_old")],
                      sym("extra_need"),
                      sym("ysz")
                    ],
                    [
                      sym("progn"),
                      [
                        sym("tc-store"),
                        sym("old-end"),
                        [
                          sym("+"),
                          sym("new_old"),
                          [
                            sym("call"),
                            "rt_w1s_old_keep",
                            sym("new_sz"),
                            [sym("-"), sym("final_to"), sym("new_old")],
                            sym("extra_need"),
                            sym("ysz")
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("ring_keep"), 0n],
                        [
                          sym("progn"),
                          [sym("tc-store"), sym("old-alt-start"), [sym("or"), sym("os"), 1n]],
                          [sym("tc-store"), sym("old-alt-end"), [sym("+"), sym("os"), 1073741824n]]
                        ],
                        [
                          sym("let"),
                          [[sym("rm2"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 1073741824n, 3n, 16418n, -1n, 0n]]],
                          [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("rm2"), 0n], [sym("u<="), sym("rm2"), -4096n]],
                            [
                              sym("progn"),
                              [sym("tc-store"), sym("old-alt-start"), [sym("or"), sym("rm2"), 1n]],
                              [sym("tc-store"), sym("old-alt-end"), [sym("+"), sym("rm2"), 1073741824n]]
                            ],
                            [
                              sym("let"),
                              [[sym("te"), sym("i64"), [sym("and"), [sym("+"), [sym("tc-load"), sym("old-end")], 4095n], -4096n]]],
                              [
                                sym("sys-void"),
                                sym("munmap"),
                                sym("te"),
                                [sym("-"), [sym("+"), sym("new_old"), 1073741824n], sym("te")]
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
      sym("routine"),
      "rt_w1s_req_room",
      [[sym("req"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("req"), 0n], [sym("ret"), 0n]],
      [
        sym("let"),
        [[sym("r4"), sym("i64"), [sym("shl"), sym("req"), 2n]]],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 320n]], 0n],
            2n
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
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 336n]], 0n]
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
      "rt_w1s_old_keep",
      [
        [sym("new_sz"), sym("i64")],
        [sym("live_o"), sym("i64")],
        [sym("req"), sym("i64")],
        [sym("young"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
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
            sym("live_k"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              sym("live_o"),
              [sym("shl"), sym("live_o"), 1n]
            ]
          ],
          [
            sym("k0"),
            sym("i64"),
            [sym("+"), [sym("+"), sym("live_k"), [sym("call"), "rt_w1s_req_room", sym("req")]], 4096n]
          ],
          [sym("semi"), sym("i64"), [sym("tc-load"), sym("semi-size")]],
          [
            sym("k1"),
            sym("i64"),
            [sym("+"), [sym("if"), [sym("u>"), sym("semi"), sym("k0")], sym("semi"), sym("k0")], sym("yz")]
          ],
          [sym("keep"), sym("i64"), [sym("and"), [sym("+"), sym("k1"), 4095n], -4096n]]
        ],
        [sym("ret"), [sym("if"), [sym("u<"), sym("keep"), sym("new_sz")], sym("keep"), sym("new_sz")]]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("keep"),
            sym("i64"),
            [sym("call"), "rt_w1s_old_keep", sym("new_sz"), sym("live_o"), sym("req"), sym("young")]
          ]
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
      "rt_w1s_ring_ok",
      [[sym("ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("ns"), 0n], [sym("!="), [sym("tc-load"), sym("non-main")], 0n]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("rb"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n]
          ]
        ],
        [
          sym("ret"),
          [sym("if"), [sym("and"), [sym("!="), sym("rb"), 0n], [sym("=="), sym("rb"), sym("ns")]], 1n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_ring_leave",
      [[sym("os"), sym("i64")], [sym("oe"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("rs"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
          [sym("sb"), sym("i64"), [sym("and"), sym("rs"), -2n]],
          [sym("rr"), sym("i64"), [sym("-"), [sym("tc-load"), sym("old-alt-end")], sym("sb")]]
        ],
        [sym("if"), [sym("=="), [sym("and"), sym("rs"), 1n], 0n], [sym("ret")]],
        [sym("tc-store"), sym("old-alt-start"), 0n],
        [sym("tc-store"), sym("old-alt-end"), 0n],
        [sym("sys-void"), sym("munmap"), sym("sb"), sym("rr")],
        [
          sym("if"),
          [sym("!="), sym("os"), 0n],
          [
            sym("let"),
            [[sym("te"), sym("i64"), [sym("and"), [sym("+"), sym("oe"), 4095n], -4096n]]],
            [
              sym("if"),
              [sym("u<"), sym("te"), [sym("+"), sym("os"), sym("rr")]],
              [sym("sys-void"), sym("munmap"), sym("te"), [sym("-"), [sym("+"), sym("os"), sym("rr")], sym("te")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_gc_grow_for",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      null,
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
              [sym("and"), [sym("!="), sym("cur_s"), 0n], [sym("u>="), sym("cur_hp"), sym("cur_s")]],
              [sym("-"), sym("cur_hp"), sym("cur_s")],
              0n
            ]
          ],
          [sym("need"), sym("i64"), [sym("+"), sym("live"), sym("nbytes")]],
          [
            sym("cur_sz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("cur_s"), 0n], [sym("u>"), sym("cur_e"), sym("cur_s")]],
              [sym("-"), sym("cur_e"), sym("cur_s")],
              65536n
            ]
          ],
          [sym("new_sz"), sym("i64"), [sym("if"), [sym("u<"), sym("cur_sz"), 65536n], 65536n, sym("cur_sz")]]
        ],
        [
          sym("while"),
          [sym("u<"), sym("new_sz"), sym("need")],
          [
            sym("if"),
            [sym("u>="), sym("new_sz"), 2147483648n],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
          ],
          [sym("set!"), sym("new_sz"), [sym("shl"), sym("new_sz"), 1n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1n], 0n],
          [
            sym("call-void"),
            "rt_w1s_ring_leave",
            [sym("tc-load"), sym("old-start")],
            [sym("tc-load"), sym("old-end")]
          ]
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
              [sym("!="), sym("alt_s"), 0n],
              [sym("u>"), sym("alt_e"), sym("alt_s")],
              [sym("!="), sym("alt_s"), sym("os")]
            ],
            [
              sym("progn"),
              [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
              [sym("tc-store"), sym("old-alt-start"), 0n],
              [sym("tc-store"), sym("old-alt-end"), 0n]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("new_sz"), 3n, 34n, -1n, 0n]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
          ],
          [
            sym("if"),
            [sym("=="), sym("cur_s"), 0n],
            [
              sym("progn"),
              [sym("tc-store"), sym("nursery-start"), sym("m")],
              [sym("tc-store"), sym("nursery-end"), [sym("+"), sym("m"), sym("new_sz")]],
              [sym("tc-store"), sym("nursery-size"), sym("new_sz")],
              [sym("hp-set"), sym("m")],
              [sym("hl-set"), [sym("+"), sym("m"), sym("new_sz")]],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [
                  sym("let"),
                  [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]],
                    0n,
                    [sym("+"), sym("m"), sym("new_sz")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("m")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("m")]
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
        [sym("u>"), sym("nbytes"), 536870912n],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
      ],
      [
        sym("let"),
        [
          [
            sym("sz"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("nbytes"), 0n], 8n, [sym("and"), [sym("+"), sym("nbytes"), 7n], -8n]]
          ],
          [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_lock"]]],
          [sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let-mv"),
            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
            [sym("cas"), sym("i64"), sym("lp"), 0n, 0n, 1n],
            [sym("if"), sym("ok"), [sym("break")]]
          ],
          [sym("spin-hint")]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("lkp"),
          0n,
          [sym("or"), [sym("load"), sym("i64"), sym("lkp"), 0n], 1n]
        ],
        [
          sym("let*"),
          [
            [sym("pp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]]],
            [sym("pe_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]]],
            [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("pp_addr"), 0n]],
            [sym("pend"), sym("i64"), [sym("load"), sym("i64"), sym("pe_addr"), 0n]]
          ],
          [
            sym("if"),
            [sym("u>"), [sym("+"), sym("p"), sym("sz")], sym("pend")],
            [
              sym("let*"),
              [
                [sym("need"), sym("i64"), [sym("+"), sym("sz"), 16n]],
                [
                  sym("chunk"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("u<"), sym("need"), 8388608n],
                    8388608n,
                    [sym("and"), [sym("+"), sym("need"), 4095n], -4096n]
                  ]
                ],
                [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("chunk"), 3n, 34n, -1n, 0n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    sym("lkp"),
                    0n,
                    [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0n], -2n]
                  ],
                  [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
                  [sym("call-void"), "rt_gc_oom"],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("impl"),
                [
                  sym("static"),
                  [sym("set!"), sym("p"), sym("m")],
                  [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                  [sym("store"), sym("i64"), sym("pe_addr"), 0n, sym("pend")]
                ],
                [
                  sym("portable"),
                  [
                    sym("let"),
                    [[sym("hp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]]]],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("m")],
                      0n,
                      [sym("load"), sym("i64"), sym("hp_addr"), 0n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, sym("chunk")],
                    [sym("store"), sym("i64"), sym("hp_addr"), 0n, sym("m")]
                  ],
                  [sym("set!"), sym("p"), [sym("+"), sym("m"), 16n]],
                  [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                  [sym("store"), sym("i64"), sym("pe_addr"), 0n, sym("pend")]
                ]
              ]
            ]
          ],
          [sym("store"), sym("i64"), sym("pp_addr"), 0n, [sym("+"), sym("p"), sym("sz")]],
          [
            sym("store"),
            sym("i64"),
            sym("lkp"),
            0n,
            [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0n], -2n]
          ],
          [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
          [sym("ret"), sym("p")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_perm_alloc_grow_nolock",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), sym("nbytes"), 536870912n],
        [
          sym("let"),
          [[sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
          [
            sym("store"),
            sym("i64"),
            sym("lkp"),
            0n,
            [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0n], -2n]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_lock"]], 0n, 0n],
          [sym("call-void"), "rt_prim_oob"],
          [sym("ret"), 0n]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("sz"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("nbytes"), 0n], 8n, [sym("and"), [sym("+"), sym("nbytes"), 7n], -8n]]
          ],
          [sym("need"), sym("i64"), [sym("+"), sym("sz"), 16n]],
          [
            sym("chunk"),
            sym("i64"),
            [
              sym("if"),
              [sym("u<"), sym("need"), 8388608n],
              8388608n,
              [sym("and"), [sym("+"), sym("need"), 4095n], -4096n]
            ]
          ],
          [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("chunk"), 3n, 34n, -1n, 0n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
          [
            sym("let"),
            [[sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
            [
              sym("store"),
              sym("i64"),
              sym("lkp"),
              0n,
              [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0n], -2n]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_lock"]], 0n, 0n],
            [sym("call-void"), "rt_gc_oom"],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("impl"),
          [
            sym("static"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]],
              0n,
              [sym("+"), sym("m"), sym("chunk")]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]],
              0n,
              [sym("+"), sym("m"), sym("sz")]
            ],
            [sym("ret"), sym("m")]
          ],
          [
            sym("portable"),
            [
              sym("let"),
              [[sym("hp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]]]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("m")],
                0n,
                [sym("load"), sym("i64"), sym("hp_addr"), 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, sym("chunk")],
              [sym("store"), sym("i64"), sym("hp_addr"), 0n, sym("m")]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]],
              0n,
              [sym("+"), sym("m"), sym("chunk")]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]],
              0n,
              [sym("+"), [sym("+"), sym("m"), 16n], sym("sz")]
            ],
            [sym("ret"), [sym("+"), sym("m"), 16n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_freeze_val_nolock",
      [
        [sym("v"), sym("i64")],
        [sym("depth"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("nsz"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("osz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [
        sym("if"),
        [sym(">"), sym("depth"), 1024n],
        [
          sym("let"),
          [[sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
          [
            sym("store"),
            sym("i64"),
            sym("lkp"),
            0n,
            [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0n], -2n]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_lock"]], 0n, 0n],
          [sym("call-void"), "rt_sb_stack_err"],
          [sym("ret"), sym("v")]
        ]
      ],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]],
        [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1n], 6n], [sym("ret"), sym("v")]],
        [
          sym("let"),
          [[sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]]],
          [
            sym("if"),
            [
              sym("not"),
              [
                sym("or"),
                [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")]
              ]
            ],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("tg"), 2n],
                  [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 144n]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16n]], 8n, 1n]
              ],
              [sym("ret"), sym("v")]
            ]
          ],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
              [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]]
            ],
            [
              sym("let*"),
              [
                [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                [
                  sym("sz"),
                  sym("i64"),
                  [sym("if"), [sym("<="), sym("totb"), 0n], 8n, [sym("and"), [sym("+"), sym("totb"), 7n], -8n]]
                ],
                [sym("pp_i"), sym("i64"), [sym("sym-addr"), "rt_perm_ptr"]],
                [sym("pe_i"), sym("i64"), [sym("sym-addr"), "rt_perm_end"]],
                [sym("p0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pp_i")], 0n]],
                [sym("pend"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe_i")], 0n]],
                [sym("dst"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("u<="), sym("sz"), [sym("-"), sym("pend"), sym("p0")]],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pp_i")], 0n, [sym("+"), sym("p0"), sym("sz")]],
                  [sym("set!"), sym("dst"), sym("p0")]
                ],
                [sym("set!"), sym("dst"), [sym("call"), "rt_w1s_perm_alloc_grow_nolock", sym("sz")]]
              ],
              [
                sym("let"),
                [
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                  [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]]
                ],
                [sym("store"), sym("i64"), sym("dp"), 0n, sym("hdr")],
                [
                  sym("if"),
                  [sym("=="), sym("totb"), 24n],
                  [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16n],
                    sym("dp"),
                    8n,
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("totb"), 16n],
                    [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                    [
                      sym("if"),
                      [sym("=="), sym("totb"), 32n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                        [
                          sym("vstore"),
                          [sym("vec"), sym("i8"), 16n],
                          sym("dp"),
                          16n,
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("totb"), 40n],
                        [
                          sym("progn"),
                          [
                            sym("vstore"),
                            [sym("vec"), sym("i8"), 16n],
                            sym("dp"),
                            8n,
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                          ],
                          [
                            sym("vstore"),
                            [sym("vec"), sym("i8"), 16n],
                            sym("dp"),
                            24n,
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("totb"), 48n],
                          [
                            sym("progn"),
                            [
                              sym("vstore"),
                              [sym("vec"), sym("i8"), 16n],
                              sym("dp"),
                              8n,
                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                            ],
                            [
                              sym("vstore"),
                              [sym("vec"), sym("i8"), 16n],
                              sym("dp"),
                              24n,
                              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 24n]
                            ],
                            [sym("store"), sym("i64"), sym("dp"), 40n, [sym("load"), sym("i64"), sym("op"), 40n]]
                          ],
                          [
                            sym("if"),
                            [sym("u>="), sym("totb"), 56n],
                            [
                              sym("let"),
                              [[sym("off"), sym("i64"), [sym("-"), sym("totb"), 16n]]],
                              [
                                sym("while"),
                                [sym(">="), sym("off"), 8n],
                                [
                                  sym("vstore"),
                                  [sym("vec"), sym("i8"), 16n],
                                  sym("dp"),
                                  sym("off"),
                                  [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), sym("off")]
                                ],
                                [sym("set!"), sym("off"), [sym("-"), sym("off"), 16n]]
                              ],
                              [
                                sym("vstore"),
                                [sym("vec"), sym("i8"), 16n],
                                sym("dp"),
                                8n,
                                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("op"), 8n]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), sym("dst"), 1n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 8n],
                [
                  sym("let"),
                  [[sym("cur_dst"), sym("i64"), sym("dst")]],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [
                      sym("let*"),
                      [
                        [sym("cv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_dst")], 8n]],
                        [sym("ctg"), sym("i64"), [sym("and"), sym("cv"), 7n]]
                      ],
                      [
                        sym("if"),
                        [sym("u<"), [sym("-"), sym("ctg"), 1n], 6n],
                        [
                          sym("let"),
                          [[sym("cobj"), sym("i64"), [sym("-"), sym("cv"), sym("ctg")]]],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("u<"), [sym("-"), sym("cobj"), sym("ns")], sym("nsz")],
                              [sym("u<"), [sym("-"), sym("cobj"), sym("os")], sym("osz")]
                            ],
                            [
                              sym("let"),
                              [[sym("chdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cobj")], 0n]]],
                              [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("chdr"), 1n], 0n],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  [sym("i64->ptr"), sym("cur_dst")],
                                  8n,
                                  [sym("or"), [sym("-"), sym("chdr"), 1n], sym("ctg")]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("fcv"),
                                      sym("i64"),
                                      [
                                        sym("call"),
                                        "rt_w1s_freeze_val_nolock",
                                        sym("cv"),
                                        [sym("+"), sym("depth"), 1n],
                                        sym("ns"),
                                        sym("nsz"),
                                        sym("os"),
                                        sym("osz")
                                      ]
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_dst")], 8n, sym("fcv")]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("=="), sym("ctg"), 2n],
                                [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cobj")], 0n], 248n], 144n]
                              ],
                              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cobj"), 16n]], 8n, 1n]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("dv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_dst")], 16n]]],
                      [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("dv"), 7n], 1n],
                        [
                          sym("let"),
                          [[sym("dobj"), sym("i64"), [sym("-"), sym("dv"), 1n]]],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("u<"), [sym("-"), sym("dobj"), sym("ns")], sym("nsz")],
                              [sym("u<"), [sym("-"), sym("dobj"), sym("os")], sym("osz")]
                            ],
                            [
                              sym("let"),
                              [[sym("dhdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dobj")], 0n]]],
                              [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("dhdr"), 1n], 0n],
                                [
                                  sym("progn"),
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("cur_dst")],
                                    16n,
                                    [sym("or"), [sym("-"), sym("dhdr"), 1n], 1n]
                                  ],
                                  [sym("break")]
                                ]
                              ],
                              [
                                sym("let*"),
                                [
                                  [sym("p1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pp_i")], 0n]],
                                  [sym("pe1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pe_i")], 0n]],
                                  [sym("ndst"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym("u<="), 24n, [sym("-"), sym("pe1"), sym("p1")]],
                                  [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pp_i")], 0n, [sym("+"), sym("p1"), 24n]],
                                    [sym("set!"), sym("ndst"), sym("p1")]
                                  ],
                                  [sym("set!"), sym("ndst"), [sym("call"), "rt_w1s_perm_alloc_grow_nolock", 24n]]
                                ],
                                [
                                  sym("let"),
                                  [
                                    [sym("ndp"), sym("ptr"), [sym("i64->ptr"), sym("ndst")]],
                                    [sym("dop"), sym("ptr"), [sym("i64->ptr"), sym("dobj")]]
                                  ],
                                  [sym("store"), sym("i64"), sym("ndp"), 0n, sym("dhdr")],
                                  [
                                    sym("vstore"),
                                    [sym("vec"), sym("i8"), 16n],
                                    sym("ndp"),
                                    8n,
                                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("dop"), 8n]
                                  ],
                                  [sym("store"), sym("i64"), sym("dop"), 0n, [sym("or"), sym("ndst"), 1n]],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_dst")], 16n, [sym("or"), sym("ndst"), 1n]],
                                  [sym("set!"), sym("cur_dst"), sym("ndst")],
                                  [sym("continue")]
                                ]
                              ]
                            ],
                            [sym("break")]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("dtg"), sym("i64"), [sym("and"), sym("dv"), 7n]]],
                        [
                          sym("if"),
                          [sym("u<"), [sym("-"), sym("dtg"), 1n], 6n],
                          [
                            sym("let"),
                            [[sym("dobj2"), sym("i64"), [sym("-"), sym("dv"), sym("dtg")]]],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u<"), [sym("-"), sym("dobj2"), sym("ns")], sym("nsz")],
                                [sym("u<"), [sym("-"), sym("dobj2"), sym("os")], sym("osz")]
                              ],
                              [
                                sym("let"),
                                [[sym("dhdr2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dobj2")], 0n]]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("dhdr2"), 1n], 0n],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("cur_dst")],
                                    16n,
                                    [sym("or"), [sym("-"), sym("dhdr2"), 1n], sym("dtg")]
                                  ],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("fdv"),
                                        sym("i64"),
                                        [
                                          sym("call"),
                                          "rt_w1s_freeze_val_nolock",
                                          sym("dv"),
                                          [sym("+"), sym("depth"), 1n],
                                          sym("ns"),
                                          sym("nsz"),
                                          sym("os"),
                                          sym("osz")
                                        ]
                                      ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_dst")], 16n, sym("fdv")]
                                  ]
                                ]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("=="), sym("dtg"), 2n],
                                  [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dobj2")], 0n], 248n],
                                    144n
                                  ]
                                ],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("dobj2"), 16n]], 8n, 1n]
                              ]
                            ]
                          ]
                        ]
                      ],
                      [sym("break")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 16n],
                  [sym("ret"), [sym("or"), sym("dst"), sym("tg")]],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("shr"), 38305832n, [sym("shr"), sym("sub"), 3n]], 1n], 0n],
                    [
                      sym("let*"),
                      [
                        [sym("ev1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dst")], 8n]],
                        [sym("etg1"), sym("i64"), [sym("and"), sym("ev1"), 7n]]
                      ],
                      [
                        sym("if"),
                        [sym("u<"), [sym("-"), sym("etg1"), 1n], 6n],
                        [
                          sym("let"),
                          [
                            [
                              sym("fv1"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_w1s_freeze_val_nolock",
                                sym("ev1"),
                                [sym("+"), sym("depth"), 1n],
                                sym("ns"),
                                sym("nsz"),
                                sym("os"),
                                sym("osz")
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("fv1"), sym("ev1")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dst")], 8n, sym("fv1")]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 168n],
                      [
                        sym("let*"),
                        [
                          [sym("ev2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dst")], 16n]],
                          [sym("etg2"), sym("i64"), [sym("and"), sym("ev2"), 7n]]
                        ],
                        [
                          sym("if"),
                          [sym("u<"), [sym("-"), sym("etg2"), 1n], 6n],
                          [
                            sym("let"),
                            [
                              [
                                sym("fv2"),
                                sym("i64"),
                                [
                                  sym("call"),
                                  "rt_w1s_freeze_val_nolock",
                                  sym("ev2"),
                                  [sym("+"), sym("depth"), 1n],
                                  sym("ns"),
                                  sym("nsz"),
                                  sym("os"),
                                  sym("osz")
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("fv2"), sym("ev2")],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dst")], 16n, sym("fv2")]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 32n],
                        [
                          sym("let"),
                          [[sym("off"), sym("i64"), 32n]],
                          [
                            sym("while"),
                            [sym("u<"), sym("off"), sym("totb")],
                            [
                              sym("let*"),
                              [
                                [
                                  sym("ev3"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0n]
                                ],
                                [sym("etg3"), sym("i64"), [sym("and"), sym("ev3"), 7n]]
                              ],
                              [
                                sym("if"),
                                [sym("u<"), [sym("-"), sym("etg3"), 1n], 6n],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("fv3"),
                                      sym("i64"),
                                      [
                                        sym("call"),
                                        "rt_w1s_freeze_val_nolock",
                                        sym("ev3"),
                                        [sym("+"), sym("depth"), 1n],
                                        sym("ns"),
                                        sym("nsz"),
                                        sym("os"),
                                        sym("osz")
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("!="), sym("fv3"), sym("ev3")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0n, sym("fv3")]
                                  ]
                                ]
                              ]
                            ],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sub"), 104n],
                          [
                            sym("let"),
                            [
                              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dst")], 8n]],
                              [sym("i"), sym("i64"), 0n]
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
                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), 16n]], sym("i"), 8n, 0n]
                                  ],
                                  [sym("etg"), sym("i64"), [sym("and"), sym("ev"), 7n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("u<"), [sym("-"), sym("etg"), 1n], 6n],
                                  [
                                    sym("let"),
                                    [[sym("eobj"), sym("i64"), [sym("-"), sym("ev"), sym("etg")]]],
                                    [
                                      sym("if"),
                                      [
                                        sym("or"),
                                        [sym("u<"), [sym("-"), sym("eobj"), sym("ns")], sym("nsz")],
                                        [sym("u<"), [sym("-"), sym("eobj"), sym("os")], sym("osz")]
                                      ],
                                      [
                                        sym("let"),
                                        [[sym("ehdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("eobj")], 0n]]],
                                        [
                                          sym("if"),
                                          [sym("!="), [sym("and"), sym("ehdr"), 1n], 0n],
                                          [
                                            sym("storex"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("dst"), 16n]],
                                            sym("i"),
                                            8n,
                                            0n,
                                            [sym("or"), [sym("-"), sym("ehdr"), 1n], sym("etg")]
                                          ],
                                          [
                                            sym("let"),
                                            [
                                              [
                                                sym("fev"),
                                                sym("i64"),
                                                [
                                                  sym("call"),
                                                  "rt_w1s_freeze_val_nolock",
                                                  sym("ev"),
                                                  [sym("+"), sym("depth"), 1n],
                                                  sym("ns"),
                                                  sym("nsz"),
                                                  sym("os"),
                                                  sym("osz")
                                                ]
                                              ]
                                            ],
                                            [
                                              sym("storex"),
                                              sym("i64"),
                                              [sym("i64->ptr"), [sym("+"), sym("dst"), 16n]],
                                              sym("i"),
                                              8n,
                                              0n,
                                              sym("fev")
                                            ]
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [
                                          sym("and"),
                                          [sym("=="), sym("etg"), 2n],
                                          [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("eobj")], 0n], 248n], 144n]
                                        ],
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("eobj"), 16n]], 8n, 1n]
                                      ]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("sub"), 232n],
                            [
                              sym("let"),
                              [[sym("off"), sym("i64"), 16n]],
                              [
                                sym("while"),
                                [sym("u<"), sym("off"), sym("totb")],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("ev4"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0n]
                                    ],
                                    [sym("etg4"), sym("i64"), [sym("and"), sym("ev4"), 7n]]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("u<"), [sym("-"), sym("etg4"), 1n], 6n],
                                    [
                                      sym("let"),
                                      [[sym("eobj4"), sym("i64"), [sym("-"), sym("ev4"), sym("etg4")]]],
                                      [
                                        sym("if"),
                                        [
                                          sym("or"),
                                          [sym("u<"), [sym("-"), sym("eobj4"), sym("ns")], sym("nsz")],
                                          [sym("u<"), [sym("-"), sym("eobj4"), sym("os")], sym("osz")]
                                        ],
                                        [
                                          sym("let"),
                                          [[sym("ehdr4"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("eobj4")], 0n]]],
                                          [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("ehdr4"), 1n], 0n],
                                            [
                                              sym("store"),
                                              sym("i64"),
                                              [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]],
                                              0n,
                                              [sym("or"), [sym("-"), sym("ehdr4"), 1n], sym("etg4")]
                                            ],
                                            [
                                              sym("let"),
                                              [
                                                [
                                                  sym("fev4"),
                                                  sym("i64"),
                                                  [
                                                    sym("call"),
                                                    "rt_w1s_freeze_val_nolock",
                                                    sym("ev4"),
                                                    [sym("+"), sym("depth"), 1n],
                                                    sym("ns"),
                                                    sym("nsz"),
                                                    sym("os"),
                                                    sym("osz")
                                                  ]
                                                ]
                                              ],
                                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("off")]], 0n, sym("fev4")]
                                            ]
                                          ]
                                        ],
                                        [
                                          sym("if"),
                                          [
                                            sym("and"),
                                            [sym("=="), sym("etg4"), 2n],
                                            [
                                              sym("=="),
                                              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("eobj4")], 0n], 248n],
                                              144n
                                            ]
                                          ],
                                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("eobj4"), 16n]], 8n, 1n]
                                        ]
                                      ]
                                    ]
                                  ]
                                ],
                                [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                              ]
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
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("v"), 7n]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]],
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
            [
              sym("nsz"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
                [sym("-"), sym("ne"), sym("ns")],
                0n
              ]
            ],
            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
            [
              sym("osz"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
                [sym("-"), sym("oe"), sym("os")],
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("not"),
              [
                sym("or"),
                [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")]
              ]
            ],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("tg"), 2n],
                  [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 144n]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16n]], 8n, 1n]
              ],
              [sym("ret"), sym("v")]
            ]
          ],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
              [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]]
            ]
          ],
          [
            sym("let"),
            [
              [sym("lp_i"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
              [sym("lkp_i"), sym("i64"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("lp_i")], 0n, 0n, 1n],
                [sym("if"), sym("ok"), [sym("break")]]
              ],
              [sym("spin-hint")]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("lkp_i")],
              0n,
              [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lkp_i")], 0n], 1n]
            ],
            [
              sym("let"),
              [
                [
                  sym("res"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1s_freeze_val_nolock",
                    sym("v"),
                    0n,
                    sym("ns"),
                    sym("nsz"),
                    sym("os"),
                    sym("osz")
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("lkp_i")],
                0n,
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lkp_i")], 0n], -2n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lp_i")], 0n, 0n],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_fwd_range",
      [[sym("s"), sym("i64")], [sym("e"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [
            sym("nsz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
              [sym("-"), sym("ne"), sym("ns")],
              0n
            ]
          ],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
          [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
          [
            sym("osz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
              [sym("-"), sym("oe"), sym("os")],
              0n
            ]
          ],
          [sym("cur"), sym("i64"), sym("s")]
        ],
        [
          sym("while"),
          [sym("u<"), sym("cur"), sym("e")],
          [
            sym("let*"),
            [
              [sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("v"), 7n]],
              [
                sym("let"),
                [[sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                    [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")]
                  ],
                  [
                    sym("let"),
                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("cur")],
                        0n,
                        [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_fwd_all_roots",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("cur_fp"), sym("i64"), [sym("fp-get")]]
        ],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("cur_fp"), 0n], [sym("=="), [sym("and"), sym("cur_fp"), 7n], 0n]],
          [
            sym("let"),
            [
              [
                sym("nslots"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur_fp"), 8n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
              [
                sym("call-void"),
                "rt_w1s_fwd_range",
                [sym("-"), sym("cur_fp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]],
                [sym("-"), sym("cur_fp"), 8n]
              ]
            ]
          ],
          [sym("set!"), sym("cur_fp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_fp")], 0n]]
        ],
        [
          sym("let"),
          [[sym("seg"), sym("i64"), [sym("tc-load"), sym("ffi-saved-fp")]]],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("seg"), 0n], [sym("=="), [sym("and"), sym("seg"), 7n], 0n]],
            [
              sym("let"),
              [[sym("sfp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 8n]]],
              [
                sym("while"),
                [sym("and"), [sym("!="), sym("sfp"), 0n], [sym("=="), [sym("and"), sym("sfp"), 7n], 0n]],
                [
                  sym("let"),
                  [
                    [
                      sym("nslots"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sfp"), 8n]], 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("nslots"), 0n], [sym("<"), sym("nslots"), 65536n]],
                    [
                      sym("call-void"),
                      "rt_w1s_fwd_range",
                      [sym("-"), sym("sfp"), [sym("*"), [sym("+"), sym("nslots"), 1n], 8n]],
                      [sym("-"), sym("sfp"), 8n]
                    ]
                  ]
                ],
                [sym("set!"), sym("sfp"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sfp")], 0n]]
              ]
            ],
            [sym("set!"), sym("seg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("seg")], 0n]]
          ]
        ],
        [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("tc"), 232n], [sym("+"), sym("tc"), 264n]],
        [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("tc"), 65480n], [sym("+"), sym("tc"), 65488n]],
        [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("tc"), 69744n], [sym("+"), sym("tc"), 69800n]],
        [
          sym("let"),
          [
            [
              sym("jrs"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
            ],
            [
              sym("jre"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
            ],
            [
              sym("jrs2"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n]
            ],
            [
              sym("jre2"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("jrs"), 0n], [sym("u<"), sym("jrs"), sym("jre")]],
            [sym("call-void"), "rt_w1s_fwd_range", sym("jrs"), sym("jre")]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("jrs2"), 0n], [sym("u<"), sym("jrs2"), sym("jre2")]],
            [sym("call-void"), "rt_w1s_fwd_range", sym("jrs2"), sym("jre2")]
          ],
          [
            sym("let"),
            [
              [
                sym("jnode"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
              ]
            ],
            [
              sym("while"),
              [sym("!="), sym("jnode"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("cs"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554408n]], 0n]
                  ],
                  [
                    sym("ce"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554416n]], 0n]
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
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jnode"), 33554424n]], 0n]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("eargc"), sym("i64"), [sym("tc-load"), sym("extra-argc")]]],
          [
            sym("if"),
            [sym(">"), sym("eargc"), 0n],
            [
              sym("call-void"),
              "rt_w1s_fwd_range",
              [sym("+"), sym("tc"), 512n],
              [sym("+"), sym("tc"), [sym("+"), 512n, [sym("*"), sym("eargc"), 8n]]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("non-main")], 0n],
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
            [sym("ri"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("rbuf"), 0n], [sym(">"), sym("rcnt"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("ri"), sym("rcnt")],
              [
                sym("let"),
                [
                  [
                    sym("slot_addr"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("slot_addr"), 1n], 0n],
                  [sym("call-void"), "rt_w1s_fwd_obj", [sym("-"), sym("slot_addr"), 1n]],
                  [sym("call-void"), "rt_w1s_fwd_range", sym("slot_addr"), [sym("+"), sym("slot_addr"), 8n]]
                ]
              ],
              [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1n]]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
          [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
          [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("hdr"), 1n], 0n], [sym("ret")]],
        [
          sym("if"),
          [sym("=="), sym("sub"), 8n],
          [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 8n], [sym("+"), sym("p"), 24n]],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("shr"), 38305832n, [sym("shr"), sym("sub"), 3n]], 1n], 0n],
            [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 8n], [sym("+"), sym("p"), 16n]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 32n],
              [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 32n], [sym("+"), sym("p"), sym("totb")]],
              [
                sym("if"),
                [sym("=="), sym("sub"), 104n],
                [
                  sym("call-void"),
                  "rt_w1s_fwd_range",
                  [sym("+"), sym("p"), 16n],
                  [
                    sym("+"),
                    sym("p"),
                    [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n], 3n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 168n],
                  [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 16n], [sym("+"), sym("p"), 24n]],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [sym("call-void"), "rt_w1s_fwd_range", [sym("+"), sym("p"), 16n], [sym("+"), sym("p"), sym("totb")]]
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
      "rt_w1s_promote_init_prefix",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
          [
            sym("rb"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n]
          ],
          [
            sym("re"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0n]
          ],
          [sym("cur"), sym("i64"), [sym("hp-get")]],
          [sym("nb"), sym("i64"), [sym("and"), [sym("+"), sym("cur"), 4095n], -4096n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("rb"), 0n],
            [sym("!="), sym("ns"), sym("rb")],
            [sym("<"), sym("nsz"), 65536n],
            [sym("!="), [sym("tc-load"), sym("nursery-end")], [sym("+"), sym("ns"), sym("nsz")]],
            [sym("!="), [sym("hl-get")], [sym("+"), sym("ns"), sym("nsz")]],
            [sym("u<"), sym("cur"), sym("ns")],
            [sym("u>"), [sym("+"), sym("nb"), sym("nsz")], sym("re")],
            [sym("u<"), [sym("+"), sym("nb"), sym("nsz")], sym("nb")]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("tc-load"), sym("old-start")], 0n],
            [sym("!="), [sym("tc-load"), sym("remset-count")], 0n],
            [sym("!="), [sym("tc-load"), sym("gc-minor-cnt")], 0n],
            [sym("!="), [sym("tc-load"), sym("gc-major-cnt")], 0n],
            [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("!="), [sym("tc-load"), sym("non-main")], 0n],
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
              0n
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("tc-store"),
          sym("gc-bytes-alloc"),
          [sym("+"), [sym("tc-load"), sym("gc-bytes-alloc")], [sym("-"), sym("cur"), sym("ns")]]
        ],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]],
          0n,
          sym("nb")
        ],
        [sym("tc-store"), sym("nursery-start"), sym("nb")],
        [sym("tc-store"), sym("nursery-end"), [sym("+"), sym("nb"), sym("nsz")]],
        [sym("hp-set"), sym("nb")],
        [sym("hl-set"), [sym("+"), sym("nb"), sym("nsz")]],
        [sym("tc-store"), sym("weak-sym-dirty"), 0n],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_freeze_const_globals",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_w1s_promote_init_prefix"], 0n],
        [
          sym("progn"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 1n],
          [sym("call-void"), "rt_w1s_prefault_nursery"],
          [sym("ret")]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [
            sym("nsz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
              [sym("-"), sym("ne"), sym("ns")],
              0n
            ]
          ],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
          [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
          [
            sym("osz"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
              [sym("-"), sym("oe"), sym("os")],
              0n
            ]
          ],
          [sym("cur"), sym("i64"), [sym("sym-addr"), "xa_const_globals_start"]],
          [sym("end"), sym("i64"), [sym("sym-addr"), "xa_const_globals_end"]],
          [sym("sr_cur"), sym("i64"), [sym("sym-addr"), "rt_static_roots_start"]],
          [sym("sr_end"), sym("i64"), [sym("sym-addr"), "rt_static_roots_end"]],
          [sym("tv_addr"), sym("i64"), [sym("sym-addr"), "rt_val_t"]],
          [sym("tv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tv_addr")], 0n]],
          [sym("has_tv"), sym("b1"), [sym("and"), [sym("!="), sym("tv"), 0n], [sym("!="), sym("tv"), 7n]]],
          [
            sym("bkts0"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u<"), sym("cur"), sym("end")],
            [sym("u<"), sym("sr_cur"), sym("sr_end")],
            sym("has_tv"),
            [sym("!="), sym("bkts0"), 0n]
          ],
          [
            sym("let"),
            [
              [sym("lp_i"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
              [sym("lkp_i"), sym("i64"), [sym("+"), sym("tc"), 432n]]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("lp_i")], 0n, 0n, 1n],
                [sym("if"), sym("ok"), [sym("break")]]
              ],
              [sym("spin-hint")]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("lkp_i")],
              0n,
              [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lkp_i")], 0n], 1n]
            ],
            [
              sym("while"),
              [sym("u<"), sym("cur"), sym("end")],
              [
                sym("let*"),
                [
                  [sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("v"), 7n]],
                  [
                    sym("let"),
                    [
                      [
                        sym("fv"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_w1s_freeze_val_nolock",
                          sym("v"),
                          0n,
                          sym("ns"),
                          sym("nsz"),
                          sym("os"),
                          sym("osz")
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("fv"), sym("v")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("fv")]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8n]]
            ],
            [
              sym("while"),
              [sym("u<"), sym("sr_cur"), sym("sr_end")],
              [
                sym("let*"),
                [
                  [sym("sv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sr_cur")], 0n]],
                  [sym("stg"), sym("i64"), [sym("and"), sym("sv"), 7n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("stg"), 0n], [sym("!="), sym("sv"), 7n]],
                  [
                    sym("let"),
                    [
                      [
                        sym("fsv"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_w1s_freeze_val_nolock",
                          sym("sv"),
                          0n,
                          sym("ns"),
                          sym("nsz"),
                          sym("os"),
                          sym("osz")
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("fsv"), sym("sv")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sr_cur")], 0n, sym("fsv")]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("sr_cur"), [sym("+"), sym("sr_cur"), 8n]]
            ],
            [
              sym("if"),
              sym("has_tv"),
              [
                sym("let"),
                [
                  [
                    sym("ftv"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w1s_freeze_val_nolock",
                      sym("tv"),
                      0n,
                      sym("ns"),
                      sym("nsz"),
                      sym("os"),
                      sym("osz")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("ftv"), sym("tv")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tv_addr")], 0n, sym("ftv")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("bkts0"), 0n],
              [
                sym("let"),
                [
                  [sym("bend0"), sym("i64"), [sym("+"), sym("bkts0"), 131072n]],
                  [sym("bp0"), sym("i64"), sym("bkts0")]
                ],
                [
                  sym("while"),
                  [sym("u<"), sym("bp0"), sym("bend0")],
                  [
                    sym("let"),
                    [[sym("sc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp0")], 0n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("sc0"), 0n],
                      [
                        sym("let"),
                        [[sym("pa0"), sym("i64"), sym("bp0")]],
                        [
                          sym("while"),
                          [sym("!="), sym("sc0"), 0n],
                          [
                            sym("let"),
                            [
                              [
                                sym("snxt0"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc0"), 24n]], 0n]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u<"), [sym("-"), sym("sc0"), sym("ns")], sym("nsz")],
                                [sym("u<"), [sym("-"), sym("sc0"), sym("os")], sym("osz")]
                              ],
                              [
                                sym("let*"),
                                [
                                  [
                                    sym("fv0"),
                                    sym("i64"),
                                    [
                                      sym("call"),
                                      "rt_w1s_freeze_val_nolock",
                                      [sym("or"), sym("sc0"), 5n],
                                      0n,
                                      sym("ns"),
                                      sym("nsz"),
                                      sym("os"),
                                      sym("osz")
                                    ]
                                  ],
                                  [sym("mv0"), sym("i64"), [sym("and"), sym("fv0"), -8n]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa0")], 0n, sym("mv0")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("mv0"), 24n]], 0n, sym("snxt0")],
                                [sym("set!"), sym("pa0"), [sym("+"), sym("mv0"), 24n]]
                              ],
                              [sym("set!"), sym("pa0"), [sym("+"), sym("sc0"), 24n]]
                            ],
                            [sym("set!"), sym("sc0"), sym("snxt0")]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("bp0"), [sym("+"), sym("bp0"), 8n]]
                ]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("lkp_i")],
              0n,
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lkp_i")], 0n], -2n]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lp_i")], 0n, 0n]
          ]
        ],
        [sym("call-void"), "rt_w1s_fwd_all_roots"],
        [
          sym("let"),
          [
            [sym("has_heap_sym"), sym("i64"), 0n],
            [sym("prev_addr"), sym("i64"), [sym("+"), sym("tc"), 104n]],
            [sym("sym_cur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]
          ],
          [
            sym("while"),
            [sym("!="), sym("sym_cur"), 0n],
            [
              sym("let"),
              [
                [
                  sym("nxt"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sym_cur"), 24n]], 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("u<"), [sym("-"), sym("sym_cur"), sym("ns")], sym("nsz")],
                  [sym("u<"), [sym("-"), sym("sym_cur"), sym("os")], sym("osz")]
                ],
                [
                  sym("let"),
                  [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_cur")], 0n]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                    [
                      sym("let"),
                      [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1n]]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev_addr")], 0n, sym("moved")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24n]], 0n, sym("nxt")],
                      [sym("set!"), sym("prev_addr"), [sym("+"), sym("moved"), 24n]]
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("has_heap_sym"), 1n],
                      [sym("set!"), sym("prev_addr"), [sym("+"), sym("sym_cur"), 24n]]
                    ]
                  ]
                ],
                [sym("set!"), sym("prev_addr"), [sym("+"), sym("sym_cur"), 24n]]
              ],
              [sym("set!"), sym("sym_cur"), sym("nxt")]
            ]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
              0n
            ],
            [
              sym("let*"),
              [
                [
                  sym("bkts"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                ],
                [sym("bend"), sym("i64"), [sym("+"), sym("bkts"), 131072n]],
                [sym("bp"), sym("i64"), sym("bkts")]
              ],
              [
                sym("while"),
                [sym("u<"), sym("bp"), sym("bend")],
                [
                  sym("let"),
                  [[sym("sc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("sc"), 0n],
                    [
                      sym("let"),
                      [[sym("pa"), sym("i64"), sym("bp")]],
                      [
                        sym("while"),
                        [sym("!="), sym("sc"), 0n],
                        [
                          sym("let"),
                          [
                            [
                              sym("snxt"),
                              sym("i64"),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 24n]], 0n]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("u<"), [sym("-"), sym("sc"), sym("ns")], sym("nsz")],
                              [sym("u<"), [sym("-"), sym("sc"), sym("os")], sym("osz")]
                            ],
                            [
                              sym("let"),
                              [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0n]]],
                              [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                                [
                                  sym("let"),
                                  [[sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1n]]],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("moved")],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("moved"), 24n]], 0n, sym("snxt")],
                                  [sym("set!"), sym("pa"), [sym("+"), sym("moved"), 24n]]
                                ],
                                [
                                  sym("progn"),
                                  [sym("set!"), sym("has_heap_sym"), 1n],
                                  [sym("set!"), sym("pa"), [sym("+"), sym("sc"), 24n]]
                                ]
                              ]
                            ],
                            [sym("set!"), sym("pa"), [sym("+"), sym("sc"), 24n]]
                          ],
                          [sym("set!"), sym("sc"), sym("snxt")]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("bp"), [sym("+"), sym("bp"), 8n]]
              ],
              [sym("if"), [sym("=="), sym("has_heap_sym"), 0n], [sym("tc-store"), sym("weak-sym-dirty"), 0n]]
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_sigaction_ign_pipe",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sa"), sym("ptr"), [sym("alloca"), 32n]]],
        [sym("memset"), sym("sa"), 0n, 32n],
        [sym("store"), sym("i64"), sym("sa"), 0n, 1n],
        [sym("sys-void"), sym("rt_sigaction"), 13n, [sym("ptr->i64"), sym("sa")], 0n, 8n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_sig_dfl_child",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("apple"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("sa"), sym("ptr"), [sym("alloca"), 32n]]],
            [sym("memset"), sym("sa"), 0n, 32n],
            [sym("sys-void"), sym("rt_sigaction"), 13n, [sym("ptr->i64"), sym("sa")], 0n, 8n],
            [sym("sys-void"), sym("rt_sigaction"), 25n, [sym("ptr->i64"), sym("sa")], 0n, 8n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_init_main_stk",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("lim"), sym("i64"), [sym("call"), "rt_pal_stack_limit"]]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]],
              0n,
              sym("lim")
            ],
            [sym("tc-store"), sym("stack-limit"), sym("lim")],
            [sym("ret")]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("rlim"), sym("ptr"), [sym("alloca"), 16n]],
              [sym("rc"), sym("i64"), [sym("sys"), sym("getrlimit"), 3n, [sym("ptr->i64"), sym("rlim")]]]
            ],
            [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret")]],
            [
              sym("let*"),
              [
                [sym("slim0"), sym("i64"), [sym("load"), sym("i64"), sym("rlim"), 0n]],
                [
                  sym("slim"),
                  sym("i64"),
                  [sym("if"), [sym("u>"), sym("slim0"), 1073741824n], 1073741824n, sym("slim0")]
                ],
                [
                  sym("envp"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
                ]
              ],
              [
                sym("while"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("envp")], 0n], 0n],
                [sym("set!"), sym("envp"), [sym("+"), sym("envp"), 8n]]
              ],
              [sym("set!"), sym("envp"), [sym("+"), sym("envp"), 8n]],
              [
                sym("let"),
                [[sym("execfn"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("=="), 1n, 1n],
                  [
                    sym("let"),
                    [
                      [sym("atype"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("envp")], 0n]],
                      [sym("aval"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("envp")], 8n]]
                    ],
                    [sym("set!"), sym("envp"), [sym("+"), sym("envp"), 16n]],
                    [
                      sym("if"),
                      [sym("=="), sym("atype"), 31n],
                      [sym("progn"), [sym("set!"), sym("execfn"), sym("aval")], [sym("break")]]
                    ],
                    [sym("if"), [sym("=="), sym("atype"), 0n], [sym("break")]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("top"), sym("i64"), 0n]],
                  [
                    sym("if"),
                    [sym("!="), sym("execfn"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("let"),
                        [[sym("p"), sym("i64"), sym("execfn")]],
                        [
                          sym("while"),
                          [
                            sym("!="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]],
                            0n
                          ],
                          [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
                        ],
                        [sym("set!"), sym("top"), [sym("+"), sym("p"), 1n]]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("top"),
                      [
                        sym("+"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0n],
                        [sym("+"), [sym("shr"), sym("slim"), 2n], 16384n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("top"), [sym("and"), [sym("+"), sym("top"), 4103n], -4096n]],
                  [
                    sym("let*"),
                    [
                      [sym("bot"), sym("i64"), [sym("-"), sym("top"), sym("slim")]],
                      [
                        sym("rsv"),
                        sym("i64"),
                        [sym("if"), [sym("u<"), sym("slim"), 1048576n], [sym("shr"), sym("slim"), 2n], 262144n]
                      ],
                      [sym("lim"), sym("i64"), [sym("+"), sym("bot"), sym("rsv")]],
                      [
                        sym("argv0"),
                        sym("i64"),
                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0n], 8n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("u<"), sym("lim"), sym("argv0")],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]],
                          0n,
                          sym("lim")
                        ],
                        [sym("tc-store"), sym("stack-limit"), sym("lim")]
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
      "rt_b_cli_args",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [
        sym("ret"),
        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_user_cli_list"]], 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_argv",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [
        sym("let*"),
        [
          [
            sym("argc"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0n]
          ],
          [
            sym("argv_base"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0n]
          ],
          [sym("i"), sym("i64"), [sym("-"), sym("argc"), 1n]],
          [sym("acc"), sym("val"), [null]]
        ],
        [
          sym("while"),
          [sym(">="), sym("i"), 0n],
          [
            sym("let*"),
            [
              [
                sym("cstr"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv_base")], sym("i"), 8n, 0n]
              ],
              [sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("cstr")]]
            ],
            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
            [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_time_ns",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("tot"), sym("i64"), [sym("call"), "rt_pal_clock_ns"]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">="), sym("tot"), 0n],
                [sym("=="), [sym("sar"), [sym("shl"), sym("tot"), 3n], 3n], sym("tot")]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("tot"), 3n]]]
            ],
            [sym("ret"), [sym("call-rt"), "rt_u64_to_val", sym("tot")]]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
              [sym("rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1n, [sym("ptr->i64"), sym("ts")]]],
              [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 0n]],
              [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 8n]],
              [sym("tot"), sym("i64"), [sym("+"), [sym("*"), sym("sec"), 1000000000n], sym("nsec")]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">="), sym("tot"), 0n],
                [sym("=="), [sym("sar"), [sym("shl"), sym("tot"), 3n], 3n], sym("tot")]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("tot"), 3n]]]
            ],
            [sym("ret"), [sym("call-rt"), "rt_u64_to_val", sym("tot")]]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 1 System capability-checked file I/O, mmap-file, ELF chunk output,
 * filesystem syscalls (stat/mkdir/rename/unlink/readdir), and path-restricted sys-exec routines.
 */
export function xaAirRtW1sOsIoRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1s_io_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_io"]]
    ],
    [
      sym("routine"),
      "rt_w1s_chk_cap",
      [[sym("need"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("need"), 0n],
            [sym("!="), [sym("and"), [sym("tc-load"), sym("caps-mask")], sym("need")], sym("need")]
          ],
          [sym("call-void"), "rt_sb_cap_err"]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_sb_tick",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_sandbox_tick"]
    ],
    [
      sym("routine"),
      "rt_w1s_str_check_no_nul",
      [[sym("s"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret")]]
        ],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
            [sym("base"), sym("i64"), [sym("+"), sym("obj"), 16n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("q"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("i")]], 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [
                    sym("and"),
                    [sym("and"), [sym("-"), sym("q"), 72340172838076673n], [sym("xor"), sym("q"), -1n]],
                    -9187201950435737472n
                  ],
                  0n
                ],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret")]]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("if"),
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base")], sym("i")]],
                0n
              ],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_file_str_storage",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u<"), sym("sz"), 65536n],
            [sym("u<"), sym("nsz"), 4194304n],
            [sym("u>"), sym("sz"), sym("nsz")],
            [sym("!="), [sym("tc-load"), sym("sandbox")], 0n],
            [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
            [sym("!="), [sym("tc-load"), sym("gc-major-cnt")], 0n],
            [sym("!="), [sym("tc-load"), sym("old-alt-start")], 0n],
            [sym("=="), [sym("call"), "rt_w1s_ring_ok", [sym("tc-load"), sym("nursery-start")]], 0n]
          ],
          [sym("tailcall"), "rt_alloc", sym("sz")]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("old-start")], 0n],
          [
            sym("let"),
            [
              [
                sym("isz"),
                sym("i64"),
                [sym("if"), [sym("u<="), sym("nsz"), 33554432n], [sym("shl"), sym("nsz"), 1n], 67108864n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_w1s_old_try_init", sym("isz")], 0n],
              [sym("tailcall"), "rt_alloc", sym("sz")]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
            [sym("next"), sym("i64"), [sym("+"), sym("ob"), sym("sz")]],
            [
              sym("budget"),
              sym("i64"),
              [
                sym("if"),
                [sym("u<="), sym("nsz"), 33554432n],
                [sym("+"), sym("nsz"), [sym("shr"), sym("nsz"), 1n]],
                50331648n
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), [sym("-"), sym("next"), [sym("tc-load"), sym("old-start")]], sym("budget")],
              [sym("u>"), sym("next"), [sym("tc-load"), sym("old-end")]]
            ],
            [sym("tailcall"), "rt_alloc", sym("sz")]
          ],
          [sym("tc-store"), sym("old-bump"), sym("next")],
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
      "rt_w1s_str_alloc_large",
      [[sym("nbytes"), sym("i64")], [sym("file_snapshot"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("nbytes"), 0n], [sym("u>"), sym("nbytes"), 536870888n]],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
      ],
      [sym("if"), [sym("=="), sym("nbytes"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("let*"),
        [
          [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("nbytes"), 24n], -8n]],
          [
            sym("p"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("file_snapshot"), 0n],
              [sym("call"), "rt_w1s_file_str_storage", sym("totb")],
              [sym("call"), "rt_alloc", sym("totb")]
            ]
          ],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("nbytes")],
        [sym("store"), sym("i8"), sym("pp"), [sym("+"), 16n, sym("nbytes")], [sym("trunc"), sym("i8"), 0n]],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_str_from_buf",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("let"),
        [
          [
            sym("out"),
            sym("val"),
            [
              sym("if"),
              [sym("u>"), sym("n"), 67108864n],
              [sym("call"), "rt_w1s_str_alloc_large", sym("n"), 0n],
              [sym("call"), "rt_str_alloc", sym("n")]
            ]
          ]
        ],
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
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
        [[sym("n"), sym("i64"), 0n]],
        [
          sym("while"),
          [
            sym("!="),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("n")]],
            0n
          ],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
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
        [[sym("off"), sym("i64"), 0n]],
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
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), -1n]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_out_oflags",
      [[sym("sb"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("sb"), 2n], [sym("ret"), 526913n]],
      [
        sym("impl"),
        [sym("linux-kernel"), [sym("ret"), 524353n]],
        [sym("portable"), [sym("ret"), 524865n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_trunc_tail",
      [[sym("fd"), sym("i64")], [sym("n"), sym("i64")], [sym("wrc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("linux-kernel"),
          [
            sym("if"),
            [sym("!="), sym("wrc"), 0n],
            [
              sym("let"),
              [[sym("zrc"), sym("i64"), -4n]],
              [
                sym("while"),
                [sym("=="), sym("zrc"), -4n],
                [sym("set!"), sym("zrc"), [sym("sys"), sym("ftruncate"), sym("fd"), 0n]]
              ],
              [sym("ret"), sym("wrc")]
            ]
          ],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), -4n]],
            [
              sym("while"),
              [sym("=="), sym("rc"), -4n],
              [sym("set!"), sym("rc"), [sym("sys"), sym("ftruncate"), sym("fd"), sym("n")]]
            ],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("ret"), 0n]]
          ],
          [
            sym("let*"),
            [
              [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">="), sym("src"), 0n],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("st"), 0n], 61440n], 32768n]
              ],
              [sym("ret"), 0n]
            ],
            [sym("ret"), -1n]
          ]
        ],
        [sym("portable"), [sym("ret"), sym("wrc")]]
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
          [sym("flags"), sym("i64"), [sym("if"), [sym("!="), sym("noreserve"), 0n], 16418n, 34n]],
          [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("nbytes"), 3n, sym("flags"), -1n, 0n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
          [sym("ret"), -1n]
        ],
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
        [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1n]]],
        [sym("if"), [sym("<="), sym("ncap"), 0n], [sym("ret"), -1n]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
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
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                ]
              ],
              [
                sym("mlft"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
              ]
            ],
            [sym("if"), [sym("u>"), sym("used_sb"), sym("mlft")], [sym("ret"), -2n]],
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
                [sym("ret"), -2n]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("nbuf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0n]]],
          [sym("if"), [sym("<="), sym("nbuf"), 0n], [sym("ret"), -1n]],
          [
            sym("if"),
            [sym(">"), sym("used"), 0n],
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
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("sbuf"), sym("ptr"), [sym("alloca"), 4096n]],
          [sym("off"), sym("i64"), 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
          0n,
          [sym("+"), sym("fd"), 1n]
        ],
        [
          sym("let"),
          [[sym("sb_i"), sym("i64"), [sym("ptr->i64"), sym("sbuf")]]],
          [
            sym("while"),
            [sym("<"), sym("off"), 4096n],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sys"),
                    sym("read"),
                    sym("fd"),
                    [sym("+"), sym("sb_i"), sym("off")],
                    [sym("-"), 4096n, sym("off")]
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
              [
                sym("if"),
                [sym("<"), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [
                    sym("if"),
                    [sym("=="), sym("off"), 0n],
                    [sym("ret"), [sym("data"), "rt_d_empty"]],
                    [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("sb_i"), sym("off")]]
                  ]
                ]
              ],
              [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
            ]
          ],
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 67112960n, 1n]]],
            [
              sym("if"),
              [sym("<="), sym("m"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("m")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 67112960n],
            [sym("memcpy"), [sym("i64->ptr"), sym("m")], sym("sbuf"), sym("off")],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let*"),
                [
                  [sym("rem"), sym("i64"), [sym("-"), 67108865n, sym("off")]],
                  [sym("chunk"), sym("i64"), [sym("if"), [sym(">"), sym("rem"), 65536n], 65536n, sym("rem")]],
                  [
                    sym("rc"),
                    sym("i64"),
                    [sym("sys"), sym("read"), sym("fd"), [sym("+"), sym("m"), sym("off")], sym("chunk")]
                  ]
                ],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [
                  sym("if"),
                  [sym("<"), sym("rc"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                    [sym("sys-void"), sym("munmap"), sym("m"), 67112960n],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_w1s_io_err"],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]],
                [
                  sym("if"),
                  [sym(">"), sym("off"), 67108864n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                    [sym("sys-void"), sym("munmap"), sym("m"), 67112960n],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rf_toolarge"]],
                    [sym("ret"), [null]]
                  ]
                ]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
            [sym("sys-void"), sym("close"), sym("fd")],
            [
              sym("let"),
              [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("m"), sym("off")]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
              [sym("sys-void"), sym("munmap"), sym("m"), 67112960n],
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
        sym("impl"),
        [
          sym("android"),
          [sym("tailcall"), "rt_w1s_fstatat_out", sym("dirfd"), sym("cpath"), sym("fstat_flags"), sym("out")]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("buf"), sym("ptr"), [sym("alloca"), 256n]],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sys"),
                  sym("statx"),
                  sym("dirfd"),
                  sym("cpath"),
                  sym("stx_flags"),
                  2047n,
                  [sym("ptr->i64"), sym("buf")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("rc"), 0n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  sym("out"),
                  0n,
                  [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("buf"), 28n]], 65535n]
                ],
                [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("buf"), 40n]],
                [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("buf"), 112n]],
                [sym("store"), sym("i64"), sym("out"), 24n, [sym("load"), sym("i64"), sym("buf"), 32n]],
                [
                  sym("store"),
                  sym("i64"),
                  sym("out"),
                  32n,
                  [
                    sym("or"),
                    [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 136n]], 32n],
                    [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 140n]], 4294967295n]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("rc"), -38n], [sym("=="), sym("rc"), -1n]],
              [sym("tailcall"), "rt_w1s_fstatat_out", sym("dirfd"), sym("cpath"), sym("fstat_flags"), sym("out")]
            ],
            [sym("ret"), sym("rc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_fstatat_out",
      [
        [sym("dirfd"), sym("i64")],
        [sym("cpath"), sym("i64")],
        [sym("fstat_flags"), sym("i64")],
        [sym("out"), sym("ptr")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("buf"), sym("ptr"), [sym("alloca"), 256n]],
          [
            sym("rc"),
            sym("i64"),
            [
              sym("sys"),
              sym("newfstatat"),
              sym("dirfd"),
              sym("cpath"),
              [sym("ptr->i64"), sym("buf")],
              sym("fstat_flags")
            ]
          ]
        ],
        [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret"), sym("rc")]],
        [
          sym("let*"),
          [
            [sym("st_dev"), sym("i64"), [sym("load"), sym("i64"), sym("buf"), 0n]],
            [
              sym("maj"),
              sym("i64"),
              [
                sym("or"),
                [sym("and"), [sym("shr"), sym("st_dev"), 8n], 4095n],
                [sym("and"), [sym("shr"), sym("st_dev"), 32n], 4294963200n]
              ]
            ],
            [
              sym("min"),
              sym("i64"),
              [
                sym("or"),
                [sym("and"), sym("st_dev"), 255n],
                [sym("and"), [sym("shr"), sym("st_dev"), 12n], 4294967040n]
              ]
            ],
            [
              sym("mode"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("arch-id")], 0n],
                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 24n]], 4294967295n],
                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 16n]], 4294967295n]
              ]
            ]
          ],
          [sym("store"), sym("i64"), sym("out"), 0n, sym("mode")],
          [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("buf"), 48n]],
          [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("buf"), 88n]],
          [sym("store"), sym("i64"), sym("out"), 24n, [sym("load"), sym("i64"), sym("buf"), 8n]],
          [sym("store"), sym("i64"), sym("out"), 32n, [sym("or"), [sym("shl"), sym("maj"), 32n], sym("min")]],
          [sym("ret"), 0n]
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
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("ps"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("rc"), sym("i64"), [sym("call"), "rt_pal_fstat", sym("fd"), [sym("ptr->i64"), sym("ps")]]]
            ],
            [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret"), sym("rc")]],
            [
              sym("store"),
              sym("i64"),
              sym("out"),
              0n,
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("ps"), 0n]]
            ],
            [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("ps"), 8n]],
            [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("ps"), 16n]],
            [sym("store"), sym("i64"), sym("out"), 24n, [sym("load"), sym("i64"), sym("ps"), 32n]],
            [sym("store"), sym("i64"), sym("out"), 32n, [sym("load"), sym("i64"), sym("ps"), 40n]],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("emp_c"),
                sym("i64"),
                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_empty"]], 2n], 16n]
              ]
            ],
            [sym("tailcall"), "rt_w1s_stat_at", sym("fd"), sym("emp_c"), 4096n, 4096n, sym("out")]
          ]
        ]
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
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("ps"), sym("ptr"), [sym("alloca"), 48n]],
              [
                sym("rc"),
                sym("i64"),
                [sym("call"), "rt_pal_stat", sym("cpath"), sym("nofollow"), [sym("ptr->i64"), sym("ps")]]
              ]
            ],
            [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret"), sym("rc")]],
            [
              sym("store"),
              sym("i64"),
              sym("out"),
              0n,
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("ps"), 0n]]
            ],
            [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("ps"), 8n]],
            [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("ps"), 16n]],
            [sym("store"), sym("i64"), sym("out"), 24n, [sym("load"), sym("i64"), sym("ps"), 32n]],
            [sym("store"), sym("i64"), sym("out"), 32n, [sym("load"), sym("i64"), sym("ps"), 40n]],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [sym("stx_fl"), sym("i64"), [sym("if"), [sym("!="), sym("nofollow"), 0n], 2304n, 2048n]],
              [sym("fstat_fl"), sym("i64"), [sym("if"), [sym("!="), sym("nofollow"), 0n], 256n, 0n]]
            ],
            [sym("tailcall"), "rt_w1s_stat_at", -100n, sym("cpath"), sym("stx_fl"), sym("fstat_fl"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_read_file",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
        [
          sym("if"),
          [sym("=="), sym("sb"), 2n],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 2n], 2n],
            [sym("call-void"), "rt_sb_cap_err"]
          ]
        ],
        [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
        [
          sym("let*"),
          [
            [sym("oflags"), sym("i64"), [sym("+"), 524288n, [sym("if"), [sym("=="), sym("sb"), 2n], 2048n, 0n]]],
            [
              sym("fd"),
              sym("i64"),
              [
                sym("sys"),
                sym("openat"),
                -100n,
                [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
                sym("oflags"),
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("fd"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
              [
                sym("mode"),
                sym("i64"),
                [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 0n]]
              ],
              [
                sym("fsize"),
                sym("i64"),
                [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 8n]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("src"), 0n], [sym("=="), [sym("and"), sym("mode"), 61440n], 16384n]],
              [
                sym("progn"),
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), sym("sb"), 2n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_w1s_io_err"],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("tailcall"), "rt_w1s_read_stream", sym("fd")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("fsize"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), sym("sb"), 2n],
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
              [sym("u>"), sym("fsize"), 268435456n],
              [
                sym("progn"),
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("let*"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("fsize"), 24n], -8n]],
                  [
                    sym("used_sb"),
                    sym("i64"),
                    [
                      sym("-"),
                      [sym("hp-get")],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                    ]
                  ],
                  [
                    sym("mlft"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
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
                    [sym("ret"), [null]]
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
                [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
                0n,
                [sym("+"), sym("fd"), 1n]
              ],
              [
                sym("let"),
                [
                  [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("fsize"), 1n]],
                  [sym("off"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("off"), sym("fsize")],
                  [
                    sym("let*"),
                    [
                      [sym("buf"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n, sym("off")]],
                      [
                        sym("rc"),
                        sym("i64"),
                        [sym("sys"), sym("read"), sym("fd"), sym("buf"), [sym("-"), sym("fsize"), sym("off")]]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("<"), sym("rc"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("call-void"), "rt_w1s_io_err"],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("off"), sym("fsize")],
                  [
                    sym("let"),
                    [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8n, sym("off")],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                      sym("off"),
                      [sym("trunc"), sym("i8"), 0n]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("ret"), sym("out")]
              ]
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
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("content")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
          [sym("oflags"), sym("i64"), [sym("+"), 524865n, [sym("if"), [sym("=="), sym("sb"), 2n], 2048n, 0n]]],
          [
            sym("fd"),
            sym("i64"),
            [
              sym("sys"),
              sym("openat"),
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
              sym("oflags"),
              420n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("fd"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sb"), 2n],
          [
            sym("let*"),
            [
              [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
              [
                sym("mode"),
                sym("i64"),
                [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 0n]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("src"), 0n], [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n]],
              [
                sym("progn"),
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8n]],
            [
              sym("wrc"),
              sym("i64"),
              [sym("call"), "rt_w1s_write_all_chk", sym("fd"), [sym("+"), sym("co"), 16n], sym("slen")]
            ]
          ],
          [sym("sys-void"), sym("close"), sym("fd")],
          [
            sym("if"),
            [sym("<"), sym("wrc"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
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
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("content")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
          [sym("base_flags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 656449n, 558145n]],
          [
            sym("oflags"),
            sym("i64"),
            [sym("+"), sym("base_flags"), [sym("if"), [sym("=="), sym("sb"), 2n], 2048n, 0n]]
          ],
          [
            sym("fd"),
            sym("i64"),
            [
              sym("sys"),
              sym("openat"),
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
              sym("oflags"),
              420n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("fd"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sb"), 2n],
          [
            sym("let*"),
            [
              [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
              [
                sym("mode"),
                sym("i64"),
                [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 0n]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("src"), 0n], [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n]],
              [
                sym("progn"),
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8n]],
            [
              sym("wrc"),
              sym("i64"),
              [sym("call"), "rt_w1s_write_all_chk", sym("fd"), [sym("+"), sym("co"), 16n], sym("slen")]
            ]
          ],
          [sym("sys-void"), sym("close"), sym("fd")],
          [
            sym("if"),
            [sym("<"), sym("wrc"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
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
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_sb_mmap"]],
          [sym("ret"), [null]]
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
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
              526336n,
              0n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("fd"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
            [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
            [
              sym("mode"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 0n]]
            ],
            [
              sym("fsize"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 8n]]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("src"), 0n],
            [
              sym("progn"),
              [sym("sys-void"), sym("close"), sym("fd")],
              [sym("call-void"), "rt_w1s_io_err"],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n],
            [
              sym("progn"),
              [sym("sys-void"), sym("close"), sym("fd")],
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_mmf_notreg"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("u>"), sym("fsize"), 536870888n],
            [
              sym("progn"),
              [sym("sys-void"), sym("close"), sym("fd")],
              [sym("call-void"), "rt_w1s_io_err"],
              [sym("ret"), [null]]
            ]
          ],
          [sym("if"), [sym("=="), sym("fsize"), 0n], [sym("tailcall"), "rt_w1s_read_stream", sym("fd")]],
          [
            sym("let"),
            [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
              0n,
              [sym("+"), sym("fd"), 1n]
            ],
            [
              sym("let"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("fsize"), 1n]],
                [sym("off"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("off"), sym("fsize")],
                [
                  sym("let*"),
                  [
                    [sym("buf"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n, sym("off")]],
                    [
                      sym("rc"),
                      sym("i64"),
                      [sym("sys"), sym("read"), sym("fd"), sym("buf"), [sym("-"), sym("fsize"), sym("off")]]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("<"), sym("rc"), 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("call-void"), "rt_w1s_io_err"],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                ]
              ],
              [
                sym("let"),
                [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8n, sym("off")],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                  sym("off"),
                  [sym("trunc"), sym("i8"), 0n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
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
        [[sym("bp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]], [sym("seen_cr"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("bp"), 1n]]],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("rc"), 0n],
              [sym("ret"), [sym("if"), [sym("!="), sym("seen_cr"), 0n], 2n, 1n]]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), 4n]],
            [
              sym("let"),
              [
                [
                  sym("b"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("b"), 10n],
                [sym("ret"), [sym("if"), [sym("!="), sym("seen_cr"), 0n], 2n, 1n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("!="), sym("b"), 13n], [sym("!="), sym("seen_cr"), 0n]],
                [sym("ret"), 3n]
              ],
              [sym("set!"), sym("seen_cr"), 1n]
            ]
          ]
        ],
        [sym("ret"), 3n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_rl_poison",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      null,
      [sym("call-void"), "rt_w1s_proc_lock"],
      [
        sym("if"),
        [sym("=="), sym("ctx"), 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_rl_stdin_poison"]], 0n, 1n],
        [
          sym("let"),
          [
            [
              sym("sp"),
              sym("ptr"),
              [
                sym("i64->ptr"),
                [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("ctx"), 63n], 5n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("ctx")],
            [
              sym("let"),
              [[sym("ofd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]]],
              [
                sym("if"),
                [sym(">="), sym("ofd"), 0n],
                [sym("store"), sym("i64"), sym("sp"), 24n, [sym("or"), sym("ofd"), 4294967296n]]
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
            [sym("=="), sym("ctx"), 0n],
            [
              sym("!="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_rl_stdin_poison"]], 0n],
              0n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rl_toolarge"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("let*"),
            [
              [
                sym("used_sb"),
                sym("i64"),
                [
                  sym("-"),
                  [sym("hp-get")],
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                ]
              ],
              [
                sym("mlft"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>"), sym("used_sb"), sym("mlft")],
                [sym("u>"), 65536n, [sym("-"), sym("mlft"), sym("used_sb")]]
              ],
              [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), [null]]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]]],
          [
            sym("if"),
            [sym("<="), sym("buf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [sym("cap"), sym("i64"), 65536n],
              [sym("n"), sym("i64"), 0n],
              [sym("got"), sym("i64"), 0n],
              [sym("lim"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("buf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("cap")],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("if"),
                [sym("=="), sym("n"), sym("cap")],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("u>="), sym("cap"), 16777216n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("lim"), [sym("call"), "rt_w1s_rl_lookahead", sym("fd")]],
                      [sym("break")]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1n]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                      [
                        sym("let*"),
                        [
                          [
                            sym("used_sb"),
                            sym("i64"),
                            [
                              sym("-"),
                              [sym("hp-get")],
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                            ]
                          ],
                          [
                            sym("mlft"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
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
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            [sym("call-void"), "rt_sandbox_mem_err"],
                            [sym("ret"), [null]]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("nbuf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0n]]],
                      [
                        sym("if"),
                        [sym("<="), sym("nbuf"), 0n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                          [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                          [sym("call-void"), "rt_w1s_io_err"],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("memcpy"), [sym("i64->ptr"), sym("nbuf")], [sym("i64->ptr"), sym("buf")], sym("n")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("nbuf")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("ncap")],
                      [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                      [sym("set!"), sym("buf"), sym("nbuf")],
                      [sym("set!"), sym("cap"), sym("ncap")]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), [sym("+"), sym("buf"), sym("n")], 1n]]],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                [
                  sym("if"),
                  [sym("<"), sym("rc"), 0n],
                  [sym("progn"), [sym("set!"), sym("got"), 0n], [sym("break")]]
                ],
                [sym("set!"), sym("got"), 1n],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("n")]],
                    10n
                  ],
                  [sym("break")]
                ],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("lim"), 3n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                [sym("call-void"), "rt_w1s_rl_poison", sym("ctx")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rl_toolarge"]],
                [sym("ret"), [null]]
              ]
            ],
            [sym("if"), [sym("=="), sym("lim"), 4n], [sym("set!"), sym("got"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("got"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("lim"), 2n],
                [
                  sym("and"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("=="),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("n"), 1n]]
                    ],
                    13n
                  ]
                ]
              ],
              [sym("set!"), sym("n"), [sym("-"), sym("n"), 1n]]
            ],
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("n"), 0n], [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]],
              [
                sym("let*"),
                [
                  [
                    sym("used_sb"),
                    sym("i64"),
                    [
                      sym("-"),
                      [sym("hp-get")],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                    ]
                  ],
                  [
                    sym("mlft"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("used_sb"), sym("mlft")],
                    [
                      sym("u>"),
                      [sym("+"), sym("cap"), [sym("and"), [sym("+"), sym("n"), 24n], -8n]],
                      [sym("-"), sym("mlft"), sym("used_sb")]
                    ]
                  ],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                    [sym("call-void"), "rt_sandbox_mem_err"],
                    [sym("ret"), [null]]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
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
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [sym("tailcall"), "rt_w1s_fd_read_line", 0n, 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_unpack_i64pair",
      [
        [sym("p_in"), sym("i64")],
        [sym("dst_end"), sym("i64")],
        [sym("pobj"), sym("i64")],
        [sym("robj"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pobj")], 8n]],
          [sym("rlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("robj")], 8n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("plen"), 0n],
            [sym("<"), sym("rlen"), 0n],
            [sym("!="), [sym("and"), sym("rlen"), 1n], 0n],
            [sym("u>"), sym("plen"), 67108864n],
            [sym("u>"), sym("rlen"), 67108864n]
          ],
          [sym("ret"), -1n]
        ],
        [
          sym("let"),
          [
            [sym("p"), sym("i64"), sym("p_in")],
            [sym("pi"), sym("i64"), 0n],
            [sym("ri"), sym("i64"), 0n],
            [
              sym("next_rel"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), 0n, sym("rlen")],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("robj")], 16n],
                -1n
              ]
            ],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("pobj"), 16n]]],
            [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("robj"), 16n]]]
          ],
          [
            sym("while"),
            [sym("<"), sym("pi"), sym("plen")],
            [
              sym("let"),
              [[sym("v"), sym("i64"), 0n]],
              [
                sym("if"),
                [sym("=="), sym("pi"), sym("next_rel")],
                [
                  sym("progn"),
                  [sym("set!"), sym("v"), [sym("loadx"), sym("i64"), sym("rp"), [sym("+"), sym("ri"), 1n], 8n, 0n]],
                  [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 2n]],
                  [
                    sym("set!"),
                    sym("next_rel"),
                    [
                      sym("if"),
                      [sym("<"), sym("ri"), sym("rlen")],
                      [sym("loadx"), sym("i64"), sym("rp"), sym("ri"), 8n, 0n],
                      -1n
                    ]
                  ]
                ],
                [sym("set!"), sym("v"), [sym("loadx"), sym("i64"), sym("pp"), sym("pi"), 8n, 0n]]
              ],
              [sym("set!"), sym("pi"), [sym("+"), sym("pi"), 1n]],
              [
                sym("if"),
                [sym("<"), sym("v"), 0n],
                [
                  sym("let"),
                  [[sym("zc"), sym("i64"), [sym("-"), 0n, sym("v")]]],
                  [sym("if"), [sym("u>"), sym("zc"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1n]],
                  [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("zc")]]
                ],
                [
                  sym("let"),
                  [[sym("cnt"), sym("i64"), [sym("shr"), sym("v"), 56n]]],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("u>"), sym("cnt"), 7n],
                      [sym("u>"), sym("cnt"), [sym("-"), sym("dst_end"), sym("p")]]
                    ],
                    [sym("ret"), -1n]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("val_u"),
                        sym("i64"),
                        [sym("and"), sym("v"), [sym("-"), [sym("shl"), 1n, [sym("shl"), sym("cnt"), 3n]], 1n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">="), [sym("-"), sym("dst_end"), sym("p")], 8n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, sym("val_u")],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("cnt")]]
                      ],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), 0n]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("cnt")],
                          [sym("store"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n, [sym("trunc"), sym("i8"), sym("val_u")]],
                          [sym("set!"), sym("val_u"), [sym("shr"), sym("val_u"), 8n]],
                          [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("if"), [sym("!="), sym("ri"), sym("rlen")], [sym("ret"), -1n]],
          [sym("ret"), sym("p")]
        ]
      ]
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
          [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
          [
            sym("let"),
            [[sym("el"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 7n]]],
            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 15n]],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("el"), 7n], 0n],
              [
                sym("let"),
                [[sym("v"), sym("i64"), [sym("sar"), sym("el"), 3n]]],
                [
                  sym("if"),
                  [sym("<"), sym("v"), 0n],
                  [
                    sym("let"),
                    [[sym("zc"), sym("i64"), [sym("-"), 0n, sym("v")]]],
                    [sym("if"), [sym("u>"), sym("zc"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1n]],
                    [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("zc")]]
                  ],
                  [
                    sym("let"),
                    [[sym("cnt"), sym("i64"), [sym("shr"), sym("v"), 56n]]],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("u>"), sym("cnt"), 7n],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("dst_end"), sym("p")]]
                      ],
                      [sym("ret"), -1n]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("val_u"),
                          sym("i64"),
                          [sym("and"), sym("v"), [sym("-"), [sym("shl"), 1n, [sym("shl"), sym("cnt"), 3n]], 1n]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym(">="), [sym("-"), sym("dst_end"), sym("p")], 8n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, sym("val_u")],
                          [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("cnt")]]
                        ],
                        [
                          sym("let"),
                          [[sym("k"), sym("i64"), 0n]],
                          [
                            sym("while"),
                            [sym("<"), sym("k"), sym("cnt")],
                            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n, [sym("trunc"), sym("i8"), sym("val_u")]],
                            [sym("set!"), sym("val_u"), [sym("shr"), sym("val_u"), 8n]],
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("el"), 7n], 2n],
                [
                  sym("let*"),
                  [
                    [sym("sobj"), sym("i64"), [sym("-"), sym("el"), 2n]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sobj")], 8n]]
                  ],
                  [sym("if"), [sym("u>"), sym("slen"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1n]],
                  [
                    sym("if"),
                    [sym(">"), sym("slen"), 0n],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), sym("p")],
                      [sym("i64->ptr"), [sym("+"), sym("sobj"), 16n]],
                      sym("slen")
                    ]
                  ],
                  [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("slen")]]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("el"), 7n], 5n],
                  [
                    sym("let"),
                    [[sym("vobj"), sym("i64"), [sym("-"), sym("el"), 5n]]],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 0n], 248n], 104n],
                      [sym("ret"), -1n]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 8n], 2n],
                      [sym("ret"), -1n]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("pv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 16n]],
                        [sym("rv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 24n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("!="), [sym("and"), sym("pv"), 7n], 5n],
                          [sym("!="), [sym("and"), sym("rv"), 7n], 5n]
                        ],
                        [sym("ret"), -1n]
                      ],
                      [
                        sym("let"),
                        [
                          [sym("pobj"), sym("i64"), [sym("-"), sym("pv"), 5n]],
                          [sym("robj"), sym("i64"), [sym("-"), sym("rv"), 5n]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pobj")], 0n], 248n], 136n],
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("robj")], 0n], 248n], 136n]
                          ],
                          [sym("ret"), -1n]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("np"),
                              sym("i64"),
                              [sym("call"), "rt_w1s_unpack_i64pair", sym("p"), sym("dst_end"), sym("pobj"), sym("robj")]
                            ]
                          ],
                          [sym("if"), [sym("<"), sym("np"), 0n], [sym("ret"), -1n]],
                          [sym("set!"), sym("p"), sym("np")]
                        ]
                      ]
                    ]
                  ],
                  [sym("ret"), -1n]
                ]
              ]
            ]
          ]
        ],
        [sym("if"), [sym("!="), sym("cur"), 7n], [sym("ret"), -1n]],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_b_write_elf_raw",
      [[sym("path"), sym("val")], [sym("chunks"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("chunks")], 7n], 1n],
        [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("chunks")], 1n]],
          [sym("hdr_w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8n]],
          [sym("tail"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("co")], 16n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hdr_w"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("tsz"), sym("i64"), [sym("sar"), sym("hdr_w"), 3n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("tsz"), 0n], [sym("u>"), sym("tsz"), 268435456n]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [sym("msz"), sym("i64"), [sym("+"), sym("tsz"), 4096n]],
              [sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("msz"), 0n]]
            ],
            [
              sym("if"),
              [sym("<="), sym("buf"), 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("call"), "rt_w1s_unpack_chunks", sym("buf"), sym("tail"), [sym("+"), sym("buf"), sym("tsz")]],
                0n
              ],
              [
                sym("progn"),
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                [sym("oflags"), sym("i64"), [sym("call"), "rt_w1s_out_oflags", sym("sb")]],
                [
                  sym("fd"),
                  sym("i64"),
                  [
                    sym("sys"),
                    sym("openat"),
                    -100n,
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
                    sym("oflags"),
                    493n
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("sb"), 2n],
                [
                  sym("let*"),
                  [
                    [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
                    [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                    [
                      sym("mode"),
                      sym("i64"),
                      [sym("if"), [sym("<"), sym("src"), 0n], 0n, [sym("load"), sym("i64"), sym("st"), 0n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("src"), 0n], [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n]],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                      [sym("call-void"), "rt_w1s_io_err"],
                      [sym("ret"), [null]]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("wrc"), sym("i64"), [sym("call"), "rt_w1s_write_all_chk", sym("fd"), sym("buf"), sym("tsz")]]],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("oflags"), 512n], 0n],
                  [
                    sym("set!"),
                    sym("wrc"),
                    [
                      sym("call"),
                      "rt_w1s_trunc_tail",
                      sym("fd"),
                      [sym("if"), [sym("=="), sym("wrc"), 0n], sym("tsz"), 0n],
                      sym("wrc")
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), sym("wrc"), 0n], [sym("sys-void"), sym("fchmod"), sym("fd"), 493n]],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("msz")],
                [
                  sym("if"),
                  [sym("<"), sym("wrc"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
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
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 2n], 2n],
          [sym("call-void"), "rt_sb_cap_err"]
        ]
      ],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
          [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]],
          [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_path", sym("cpath"), 0n, sym("st")]]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("rc"), -2n], [sym("=="), sym("rc"), -20n], [sym("=="), sym("rc"), -36n]],
            [sym("ret"), [null]],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
            [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8n]],
            [sym("mtime"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16n]],
            [
              sym("dir_v"),
              sym("val"),
              [sym("if"), [sym("=="), [sym("and"), sym("mode"), 61440n], 16384n], [sym("true")], [null]]
            ],
            [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("dir_v"), [null]]],
            [
              sym("l2"),
              sym("val"),
              [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("mode"), 3n]], sym("l1")]
            ],
            [
              sym("mt_v"),
              sym("val"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">="), sym("mtime"), -1152921504606846976n],
                  [sym("<="), sym("mtime"), 1152921504606846975n]
                ],
                [sym("fix-word"), [sym("shl"), sym("mtime"), 3n]],
                [sym("call"), "rt_i64_to_val", sym("mtime")]
              ]
            ],
            [sym("l3"), sym("val"), [sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
            [
              sym("sz_v"),
              sym("val"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">="), sym("fsize"), -1152921504606846976n],
                  [sym("<="), sym("fsize"), 1152921504606846975n]
                ],
                [sym("fix-word"), [sym("shl"), sym("fsize"), 3n]],
                [sym("call"), "rt_i64_to_val", sym("fsize")]
              ]
            ]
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
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 2n], 2n],
          [sym("call-void"), "rt_sb_cap_err"]
        ]
      ],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
          [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]],
          [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_path", sym("cpath"), 1n, sym("st")]]
        ],
        [
          sym("if"),
          [sym("<"), sym("rc"), 0n],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("rc"), -2n], [sym("=="), sym("rc"), -20n], [sym("=="), sym("rc"), -36n]],
            [sym("ret"), [null]],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
            [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8n]],
            [sym("mtime"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16n]],
            [
              sym("dir_v"),
              sym("val"),
              [sym("if"), [sym("=="), [sym("and"), sym("mode"), 61440n], 16384n], [sym("true")], [null]]
            ],
            [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("dir_v"), [null]]],
            [
              sym("l2"),
              sym("val"),
              [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("mode"), 3n]], sym("l1")]
            ],
            [
              sym("mt_v"),
              sym("val"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">="), sym("mtime"), -1152921504606846976n],
                  [sym("<="), sym("mtime"), 1152921504606846975n]
                ],
                [sym("fix-word"), [sym("shl"), sym("mtime"), 3n]],
                [sym("call"), "rt_i64_to_val", sym("mtime")]
              ]
            ],
            [sym("l3"), sym("val"), [sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
            [
              sym("sz_v"),
              sym("val"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">="), sym("fsize"), -1152921504606846976n],
                  [sym("<="), sym("fsize"), 1152921504606846975n]
                ],
                [sym("fix-word"), [sym("shl"), sym("fsize"), 3n]],
                [sym("call"), "rt_i64_to_val", sym("fsize")]
              ]
            ]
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
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("buf"), sym("ptr"), [sym("alloca"), 4096n]],
          [sym("buf_i"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
          [
            sym("rc"),
            sym("i64"),
            [
              sym("sys"),
              sym("readlinkat"),
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
              sym("buf_i"),
              4096n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("rc"), 0n], [sym(">="), sym("rc"), 4096n]],
          [sym("ret"), [null]]
        ],
        [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("buf_i"), sym("rc")]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_getcwd",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [
        sym("let*"),
        [
          [sym("buf"), sym("ptr"), [sym("alloca"), 4096n]],
          [sym("buf_i"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
          [sym("rc"), sym("i64"), [sym("sys"), sym("getcwd"), sym("buf_i"), 4096n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("rc"), 2n],
            [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), 0n]], 47n]
          ],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("buf_i"), [sym("-"), sym("rc"), 1n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_write_stdout",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("so"), sym("i64"), [sym("-"), sym("ws"), 2n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
            [
              sym("wrc"),
              sym("i64"),
              [sym("call"), "rt_w1s_write_all_chk", 1n, [sym("+"), sym("so"), 16n], sym("slen")]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("wrc"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [sym("ret"), [sym("true")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_fd_read_bytes",
      [[sym("fdv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("fd"), sym("i64"), [sym("call"), "rt_val_to_raw_i64", sym("fdv")]],
          [sym("max_n"), sym("i64"), [sym("call"), "rt_val_to_raw_i64", sym("nv")]]
        ],
        [sym("call-void"), "rt_w1s_chk_cap", [sym("if"), [sym("u<="), sym("fd"), 2n], 1n, 3n]],
        [
          sym("if"),
          [sym("<"), sym("fd"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("max_n"), 0n], [sym("u>"), sym("max_n"), 268435456n]],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("max_n"), 0n],
          [
            sym("let*"),
            [
              [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", 16n]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
            ],
            [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), 16n, 8n], 248n]],
            [sym("store"), sym("i64"), sym("pp"), 8n, 0n],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
          ]
        ],
        [
          sym("if"),
          [sym("<="), sym("max_n"), 4096n],
          [
            sym("let"),
            [[sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]], [sym("r"), sym("i64"), -4n]],
            [
              sym("while"),
              [sym("=="), sym("r"), -4n],
              [sym("set!"), sym("r"), [sym("call"), "rt_pal_read", sym("fd"), sym("sbuf"), sym("max_n")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("r"), 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("r")], 7n], -8n]],
                [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n]],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("r")],
              [
                sym("if"),
                [sym(">"), sym("r"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("raw"), 16n]],
                    [sym("i64->ptr"), sym("sbuf")],
                    sym("r")
                  ]
                ]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("max_n"), 4095n], -4096n]],
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("let*"),
              [
                [
                  sym("used_sb"),
                  sym("i64"),
                  [
                    sym("-"),
                    [sym("hp-get")],
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                  ]
                ],
                [
                  sym("mlft"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("u>"), sym("used_sb"), sym("mlft")],
                  [sym("u>"), sym("sz"), [sym("-"), sym("mlft"), sym("used_sb")]]
                ],
                [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), [null]]]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("buf"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", sym("sz")]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("buf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("sz")],
            [
              sym("let"),
              [[sym("r"), sym("i64"), -4n]],
              [
                sym("while"),
                [sym("=="), sym("r"), -4n],
                [sym("set!"), sym("r"), [sym("call"), "rt_pal_read", sym("fd"), sym("buf"), sym("max_n")]]
              ],
              [
                sym("if"),
                [sym("<"), sym("r"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                  [sym("call"), "rt_pal_munmap", sym("buf"), sym("sz")],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("r")], 7n], -8n]]],
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [
                    sym("let*"),
                    [
                      [
                        sym("used_sb"),
                        sym("i64"),
                        [
                          sym("-"),
                          [sym("hp-get")],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                        ]
                      ],
                      [
                        sym("mlft"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("u>"), sym("used_sb"), sym("mlft")],
                        [sym("u>"), [sym("+"), sym("sz"), sym("totb")], [sym("-"), sym("mlft"), sym("used_sb")]]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                        [sym("call"), "rt_pal_munmap", sym("buf"), sym("sz")],
                        [sym("call-void"), "rt_sandbox_mem_err"],
                        [sym("ret"), [null]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
                  ],
                  [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n]],
                  [sym("store"), sym("i64"), sym("pp"), 8n, sym("r")],
                  [
                    sym("if"),
                    [sym(">"), sym("r"), 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("raw"), 16n]],
                        [sym("i64->ptr"), sym("buf")],
                        sym("r")
                      ]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                  [sym("call"), "rt_pal_munmap", sym("buf"), sym("sz")],
                  [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_fd_write_bytes",
      [
        [sym("fdv"), sym("val")],
        [sym("buf"), sym("val")],
        [sym("offv"), sym("val")],
        [sym("lenv"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("fd"), sym("i64"), [sym("call"), "rt_val_to_raw_i64", sym("fdv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_val_to_raw_i64", sym("offv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_val_to_raw_i64", sym("lenv")]]
        ],
        [sym("call-void"), "rt_w1s_chk_cap", [sym("if"), [sym("u<="), sym("fd"), 2n], 1n, 5n]],
        [
          sym("if"),
          [sym("<"), sym("fd"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("w"), sym("i64"), [sym("val->i64"), sym("buf")]],
            [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]],
            [sym("obj"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 2n],
            [sym("set!"), sym("obj"), [sym("-"), sym("w"), 2n]],
            [
              sym("if"),
              [sym("=="), sym("tg"), 5n],
              [
                sym("let"),
                [[sym("o5"), sym("i64"), [sym("-"), sym("w"), 5n]]],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("o5")], 0n], 248n], 248n],
                  [sym("set!"), sym("obj"), sym("o5")],
                  [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
                ]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("let"),
            [[sym("blen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("off"), 0n],
                [sym("<"), sym("n"), 0n],
                [sym(">"), sym("off"), sym("blen")],
                [sym(">"), sym("n"), [sym("-"), sym("blen"), sym("off")]]
              ],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [[sym("sent"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("sent"), sym("n")],
                [
                  sym("let"),
                  [
                    [
                      sym("wrc"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_pal_write",
                        sym("fd"),
                        [sym("+"), [sym("+"), sym("obj"), 16n], [sym("+"), sym("off"), sym("sent")]],
                        [sym("-"), sym("n"), sym("sent")]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("wrc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("<="), sym("wrc"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                  ],
                  [sym("set!"), sym("sent"), [sym("+"), sym("sent"), sym("wrc")]]
                ]
              ],
              [sym("tailcall"), "rt_i64_to_val", sym("sent")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_mkdir",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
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
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
              493n
            ]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("rc"), 0n], [sym("=="), sym("rc"), -17n]],
            [sym("true")],
            [null]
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
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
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
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2n], 16n],
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("dst")], 2n], 16n]
            ]
          ]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0n], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_unlink",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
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
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
              0n
            ]
          ]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0n], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_readdir",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("tailcall"),
            "rt_pal_dir_list",
            [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]
          ]
        ],
        [sym("portable")]
      ],
      [
        sym("let*"),
        [
          [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 540672n, 589824n]],
          [
            sym("fd"),
            sym("i64"),
            [
              sym("sys"),
              sym("openat"),
              -100n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n],
              sym("oflags"),
              0n
            ]
          ]
        ],
        [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
        [
          sym("let"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("buf_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
            [sym("acc"), sym("val"), [null]]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
            0n,
            [sym("+"), sym("fd"), 1n]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let"),
              [[sym("nread"), sym("i64"), [sym("sys"), sym("getdents64"), sym("fd"), sym("buf_i"), 4096n]]],
              [sym("if"), [sym("=="), sym("nread"), -4n], [sym("continue")]],
              [sym("if"), [sym("<="), sym("nread"), 0n], [sym("break")]],
              [
                sym("let"),
                [[sym("pos"), sym("i64"), 0n]],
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
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 16n]]
                      ],
                      [
                        sym("b1"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 17n]]
                      ],
                      [sym("reclen"), sym("i64"), [sym("or"), sym("b0"), [sym("shl"), sym("b1"), 8n]]]
                    ],
                    [sym("if"), [sym("<="), sym("reclen"), 0n], [sym("break")]],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("reclen")]],
                    [
                      sym("let*"),
                      [
                        [sym("name_p"), sym("i64"), [sym("+"), sym("ent"), 19n]],
                        [
                          sym("c0"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0n]]
                        ],
                        [sym("skip"), sym("i64"), 0n]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("c0"), 46n],
                        [
                          sym("let"),
                          [
                            [
                              sym("c1"),
                              sym("i64"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 1n]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("c1"), 0n],
                            [sym("set!"), sym("skip"), 1n],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("=="), sym("c1"), 46n],
                                [
                                  sym("=="),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 2n]],
                                  0n
                                ]
                              ],
                              [sym("set!"), sym("skip"), 1n]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("skip"), 0n],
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
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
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
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym(">"), sym("fd"), 2n], [sym("sys-void"), sym("close"), sym("fd")]]
    ],
    [
      sym("routine"),
      "rt_w1s_exec_fail_p",
      [[sym("rc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("rc"), -2n],
          [sym("=="), sym("rc"), -13n],
          [sym("=="), sym("rc"), -8n],
          [sym("=="), sym("rc"), -20n],
          [sym("=="), sym("rc"), -40n]
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), sym("rc"), -36n],
          [sym("=="), sym("rc"), -21n],
          [sym("=="), sym("rc"), -7n],
          [sym("=="), sym("rc"), -26n],
          [sym("=="), sym("rc"), -5n]
        ],
        [sym("ret"), 1n]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_exec_fail_text",
      [[sym("buf"), sym("i64")], [sym("cap"), sym("i64")], [sym("cmd0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("clen"), sym("i64"), 0n], [sym("has_slash"), sym("i64"), 0n], [sym("n"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("clen"), 4096n],
          [
            sym("let"),
            [
              [
                sym("c"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]]
              ]
            ],
            [sym("if"), [sym("=="), sym("c"), 0n], [sym("break")]],
            [sym("if"), [sym("=="), sym("c"), 47n], [sym("set!"), sym("has_slash"), 1n]]
          ],
          [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1n]]
        ],
        [
          sym("let*"),
          [
            [sym("pre"), sym("i64"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w1s_sexec_pre"]], 2n]],
            [
              sym("post"),
              sym("i64"),
              [
                sym("-"),
                [
                  sym("val->i64"),
                  [
                    sym("if"),
                    [sym("!="), sym("has_slash"), 0n],
                    [sym("data"), "rt_d_w1s_sexec_post2"],
                    [sym("data"), "rt_d_w1s_sexec_post"]
                  ]
                ],
                2n
              ]
            ],
            [sym("prel"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pre")], 8n]],
            [sym("postl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("post")], 8n]]
          ],
          [
            sym("if"),
            [
              sym(">"),
              [sym("+"), [sym("+"), sym("prel"), sym("clen")], [sym("+"), sym("postl"), 1n]],
              sym("cap")
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("buf")],
            [sym("i64->ptr"), [sym("+"), sym("pre"), 16n]],
            sym("prel")
          ],
          [sym("set!"), sym("n"), sym("prel")],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("buf"), sym("n")]],
            [sym("i64->ptr"), sym("cmd0")],
            sym("clen")
          ],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("clen")]],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("buf"), sym("n")]],
            [sym("i64->ptr"), [sym("+"), sym("post"), 16n]],
            sym("postl")
          ],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("postl")]],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), [sym("+"), sym("buf"), sym("n")]],
            0n,
            [sym("trunc"), sym("i8"), 10n]
          ],
          [sym("ret"), [sym("+"), sym("n"), 1n]]
        ]
      ]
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
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("pfx")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("clen"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [
            sym("!="),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd_cstr")], sym("clen")]],
            0n
          ],
          [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1n]]
        ],
        [sym("if"), [sym("u>="), [sym("+"), sym("plen"), sym("clen"), 1n], 512n], [sym("ret")]],
        [
          sym("memcpy"),
          [sym("i64->ptr"), sym("pbuf")],
          [sym("i64->ptr"), [sym("+"), sym("po"), 16n]],
          sym("plen")
        ],
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), sym("pbuf"), sym("plen")]],
          [sym("i64->ptr"), sym("cmd_cstr")],
          [sym("+"), sym("clen"), 1n]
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
      [sym("call-void"), "rt_w1s_chk_cap", 16n],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("stdin_str")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("argv")], 7n], 1n],
        [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [
          [sym("av_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2064n]]],
          [sym("cur"), sym("val"), sym("argv")],
          [sym("argc"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [
            sym("if"),
            [sym(">="), sym("argc"), 256n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("elem"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
              ]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
            [
              sym("storex"),
              sym("i64"),
              [sym("i64->ptr"), sym("av_buf")],
              sym("argc"),
              8n,
              0n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("elem")], 2n], 16n]
            ],
            [sym("set!"), sym("argc"), [sym("+"), sym("argc"), 1n]],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("val->i64"), sym("cur")], 7n],
          [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
        ],
        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], sym("argc"), 8n, 0n, 0n],
        [
          sym("let*"),
          [
            [sym("p1"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
            [sym("p2"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
            [sym("p3"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
            [sym("r1"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p1"), 524288n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("r1"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("r2"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p2"), 524288n]]],
            [
              sym("if"),
              [sym("<"), sym("r2"), 0n],
              [
                sym("progn"),
                [
                  sym("sys-void"),
                  sym("close"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0n]]
                ],
                [
                  sym("sys-void"),
                  sym("close"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4n]]
                ],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("r3"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p3"), 524288n]]],
            [
              sym("if"),
              [sym("<"), sym("r3"), 0n],
              [
                sym("progn"),
                [
                  sym("sys-void"),
                  sym("close"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0n]]
                ],
                [
                  sym("sys-void"),
                  sym("close"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4n]]
                ],
                [
                  sym("sys-void"),
                  sym("close"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 0n]]
                ],
                [
                  sym("sys-void"),
                  sym("close"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 4n]]
                ],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("in_rd"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0n]]
              ],
              [
                sym("in_wr"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4n]]
              ],
              [
                sym("out_rd"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 0n]]
              ],
              [
                sym("out_wr"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 4n]]
              ],
              [
                sym("err_rd"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p3")], 0n]]
              ],
              [
                sym("err_wr"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p3")], 4n]]
              ],
              [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17n, 0n, 0n, 0n, 0n]]
            ],
            [
              sym("impl"),
              [
                sym("darwin"),
                [
                  sym("set!"),
                  sym("pid"),
                  [
                    sym("call"),
                    "rt_pal_spawn_exec_search",
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0n],
                    sym("av_buf"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n],
                    sym("in_rd"),
                    sym("out_wr"),
                    sym("err_wr")
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_w1s_exec_fail_p", sym("pid")], 0n],
                  [
                    sym("let*"),
                    [
                      [sym("mb"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4608n]]],
                      [
                        sym("ml"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_w1s_exec_fail_text",
                          sym("mb"),
                          4608n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0n]
                        ]
                      ]
                    ],
                    [sym("sys-void"), sym("close"), sym("in_rd")],
                    [sym("sys-void"), sym("close"), sym("in_wr")],
                    [sym("sys-void"), sym("close"), sym("out_rd")],
                    [sym("sys-void"), sym("close"), sym("out_wr")],
                    [sym("sys-void"), sym("close"), sym("err_rd")],
                    [sym("sys-void"), sym("close"), sym("err_wr")],
                    [
                      sym("let*"),
                      [
                        [sym("err_s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("mb"), sym("ml")]],
                        [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("err_s"), [null]]],
                        [sym("l2"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_empty"], sym("l1")]]
                      ],
                      [sym("ret"), [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), 127n, 3n]], sym("l2")]]
                    ]
                  ]
                ]
              ],
              [sym("portable")]
            ],
            [
              sym("if"),
              [sym("<"), sym("pid"), 0n],
              [
                sym("progn"),
                [sym("sys-void"), sym("close"), sym("in_rd")],
                [sym("sys-void"), sym("close"), sym("in_wr")],
                [sym("sys-void"), sym("close"), sym("out_rd")],
                [sym("sys-void"), sym("close"), sym("out_wr")],
                [sym("sys-void"), sym("close"), sym("err_rd")],
                [sym("sys-void"), sym("close"), sym("err_wr")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("pid"), 0n],
              [
                sym("let"),
                [
                  [sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0n]],
                  [
                    sym("envp"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
                  ],
                  [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]]
                ],
                [sym("call-void"), "rt_w1s_sig_dfl_child"],
                [sym("if"), [sym("!="), sym("in_rd"), 0n], [sym("sys-void"), sym("dup3"), sym("in_rd"), 0n, 0n]],
                [sym("if"), [sym("!="), sym("out_wr"), 1n], [sym("sys-void"), sym("dup3"), sym("out_wr"), 1n, 0n]],
                [sym("if"), [sym("!="), sym("err_wr"), 2n], [sym("sys-void"), sym("dup3"), sym("err_wr"), 2n, 0n]],
                [sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                [sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                [sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                [sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                [sym("call-void"), "rt_w1s_close_gt2", sym("err_rd")],
                [sym("call-void"), "rt_w1s_close_gt2", sym("err_wr")],
                [
                  sym("let"),
                  [[sym("has_slash"), sym("i64"), 0n], [sym("clen"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [
                      sym("and"),
                      [sym("<"), sym("clen"), 480n],
                      [
                        sym("!="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                        0n
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("=="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                        47n
                      ],
                      [sym("set!"), sym("has_slash"), 1n]
                    ],
                    [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("has_slash"), 0n],
                    [sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                    [
                      sym("if"),
                      [sym(">"), sym("clen"), 0n],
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
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_sexec_pre"]],
                  [sym("call-void"), "rt_write_all", 2n, sym("cmd0"), sym("clen")],
                  [
                    sym("if"),
                    [sym("!="), sym("has_slash"), 0n],
                    [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_sexec_post2"]],
                    [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_sexec_post"]]
                  ],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
                  [sym("sys-void"), sym("exit_group"), 127n]
                ]
              ]
            ],
            [sym("sys-void"), sym("close"), sym("in_rd")],
            [sym("sys-void"), sym("close"), sym("out_wr")],
            [sym("sys-void"), sym("close"), sym("err_wr")],
            [
              sym("let*"),
              [
                [sym("sobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("stdin_str")], 2n]],
                [sym("sin_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sobj0")], 8n]],
                [sym("sin_off"), sym("i64"), 0n],
                [sym("in_open"), sym("i64"), 0n],
                [sym("out_open"), sym("i64"), 1n],
                [sym("err_open"), sym("i64"), 1n],
                [sym("out_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]],
                [sym("out_used"), sym("i64"), 0n],
                [sym("out_cap"), sym("i64"), 65536n],
                [sym("err_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]],
                [sym("err_used"), sym("i64"), 0n],
                [sym("err_cap"), sym("i64"), 65536n],
                [sym("grow_rc"), sym("i64"), 0n],
                [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]],
                [sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
              ],
              [
                sym("if"),
                [sym(">"), sym("sin_len"), 0n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("fcntl"), sym("in_wr"), 4n, 2048n],
                  [sym("set!"), sym("in_open"), 1n]
                ],
                [sym("sys-void"), sym("close"), sym("in_wr")]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("out_buf"), 0n], [sym("<="), sym("err_buf"), 0n]],
                [sym("set!"), sym("grow_rc"), -1n],
                [
                  sym("while"),
                  [sym("!="), [sym("or"), sym("out_open"), sym("err_open"), sym("in_open")], 0n],
                  [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("pfd")],
                    0n,
                    [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("out_open"), 0n], sym("out_rd"), -1n]]
                  ],
                  [
                    sym("store"),
                    sym("i16"),
                    [sym("i64->ptr"), sym("pfd")],
                    4n,
                    [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("out_open"), 0n], 1n, 0n]]
                  ],
                  [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
                  [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("pfd")],
                    8n,
                    [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("err_open"), 0n], sym("err_rd"), -1n]]
                  ],
                  [
                    sym("store"),
                    sym("i16"),
                    [sym("i64->ptr"), sym("pfd")],
                    12n,
                    [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("err_open"), 0n], 1n, 0n]]
                  ],
                  [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 14n, [sym("trunc"), sym("i16"), 0n]],
                  [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("pfd")],
                    16n,
                    [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("in_open"), 0n], sym("in_wr"), -1n]]
                  ],
                  [
                    sym("store"),
                    sym("i16"),
                    [sym("i64->ptr"), sym("pfd")],
                    20n,
                    [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("in_open"), 0n], 4n, 0n]]
                  ],
                  [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 22n, [sym("trunc"), sym("i16"), 0n]],
                  [
                    sym("let"),
                    [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 3n, 0n, 0n, 8n]]],
                    [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
                    [sym("if"), [sym("<"), sym("prc"), 0n], [sym("break")]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("in_open"), 0n],
                        [
                          sym("!="),
                          [
                            sym("and"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 22n]],
                            65535n
                          ],
                          0n
                        ]
                      ],
                      [
                        sym("let"),
                        [[sym("rem_in"), sym("i64"), [sym("-"), sym("sin_len"), sym("sin_off")]]],
                        [
                          sym("if"),
                          [sym("<="), sym("rem_in"), 0n],
                          [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0n]],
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
                                  [sym("+"), [sym("-"), [sym("val->i64"), sym("stdin_str")], 2n], 16n, sym("sin_off")],
                                  sym("rem_in")
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("!="), sym("wrc"), -4n], [sym("!="), sym("wrc"), -11n]],
                              [
                                sym("if"),
                                [sym("<="), sym("wrc"), 0n],
                                [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0n]],
                                [
                                  sym("progn"),
                                  [sym("set!"), sym("sin_off"), [sym("+"), sym("sin_off"), sym("wrc")]],
                                  [
                                    sym("if"),
                                    [sym("u>="), sym("sin_off"), sym("sin_len")],
                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0n]]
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
                        [sym("!="), sym("out_open"), 0n],
                        [
                          sym("!="),
                          [
                            sym("and"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n]],
                            65535n
                          ],
                          0n
                        ]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("u>"), [sym("+"), sym("out_used"), 4096n], sym("out_cap")],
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
                              [sym("<="), sym("nb"), 0n],
                              [sym("progn"), [sym("set!"), sym("grow_rc"), sym("nb")], [sym("break")]]
                            ],
                            [sym("set!"), sym("out_buf"), sym("nb")],
                            [sym("set!"), sym("out_cap"), [sym("shl"), sym("out_cap"), 1n]]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("rrc"),
                              sym("i64"),
                              [sym("sys"), sym("read"), sym("out_rd"), [sym("+"), sym("out_buf"), sym("out_used")], 4096n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("rrc"), -4n],
                            [
                              sym("if"),
                              [sym("<="), sym("rrc"), 0n],
                              [sym("progn"), [sym("sys-void"), sym("close"), sym("out_rd")], [sym("set!"), sym("out_open"), 0n]],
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
                        [sym("!="), sym("err_open"), 0n],
                        [
                          sym("!="),
                          [
                            sym("and"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 14n]],
                            65535n
                          ],
                          0n
                        ]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("u>"), [sym("+"), sym("err_used"), 4096n], sym("err_cap")],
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
                              [sym("<="), sym("nb"), 0n],
                              [sym("progn"), [sym("set!"), sym("grow_rc"), sym("nb")], [sym("break")]]
                            ],
                            [sym("set!"), sym("err_buf"), sym("nb")],
                            [sym("set!"), sym("err_cap"), [sym("shl"), sym("err_cap"), 1n]]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("rrc"),
                              sym("i64"),
                              [sym("sys"), sym("read"), sym("err_rd"), [sym("+"), sym("err_buf"), sym("err_used")], 4096n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("!="), sym("rrc"), -4n],
                            [
                              sym("if"),
                              [sym("<="), sym("rrc"), 0n],
                              [sym("progn"), [sym("sys-void"), sym("close"), sym("err_rd")], [sym("set!"), sym("err_open"), 0n]],
                              [sym("set!"), sym("err_used"), [sym("+"), sym("err_used"), sym("rrc")]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("!="), sym("in_open"), 0n], [sym("sys-void"), sym("close"), sym("in_wr")]],
              [sym("if"), [sym("!="), sym("out_open"), 0n], [sym("sys-void"), sym("close"), sym("out_rd")]],
              [sym("if"), [sym("!="), sym("err_open"), 0n], [sym("sys-void"), sym("close"), sym("err_rd")]],
              [
                sym("if"),
                [sym("<"), sym("grow_rc"), 0n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("kill"), sym("pid"), 9n],
                  [
                    sym("while"),
                    [sym("=="), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0n, 0n], -4n],
                    [sym("set!"), sym("grow_rc"), sym("grow_rc")]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("out_buf"), 0n],
                    [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("err_buf"), 0n],
                    [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("grow_rc"), -2n],
                    [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                    [sym("call-void"), "rt_w1s_io_err"]
                  ],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0n, 0n],
              [
                sym("while"),
                [sym("=="), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0n, 0n], -4n],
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
                      [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0n]],
                      65535n
                    ]
                  ],
                  [sym("sig"), sym("i64"), [sym("and"), sym("status"), 127n]],
                  [
                    sym("code"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("sig"), 0n],
                      [sym("and"), [sym("shr"), sym("status"), 8n], 255n],
                      [sym("-"), 0n, sym("sig")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("u>"), sym("out_used"), 536870880n], [sym("u>"), sym("err_used"), 536870880n]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym(">"), sym("out_buf"), 0n],
                      [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                    ],
                    [
                      sym("if"),
                      [sym(">"), sym("err_buf"), 0n],
                      [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                    ],
                    [sym("call-void"), "rt_prim_oob"],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [
                    sym("let*"),
                    [
                      [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                      [sym("need"), sym("i64"), [sym("+"), sym("out_used"), sym("err_used"), 256n]],
                      [
                        sym("used_sb"),
                        sym("i64"),
                        [
                          sym("-"),
                          [sym("hp-get")],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                        ]
                      ],
                      [
                        sym("mlft"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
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
                          [sym(">"), sym("out_buf"), 0n],
                          [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("err_buf"), 0n],
                          [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                        ],
                        [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                        [sym("ret"), [null]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("err_used"), 0n], [sym(">"), sym("err_buf"), 0n]],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")],
                      [sym("set!"), sym("err_buf"), 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("out_buf"), 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("out_buf")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("out_cap")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("err_buf"), 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n, sym("err_buf")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]], 0n, sym("err_cap")]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("out_s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("out_buf"), sym("out_used")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                    [
                      sym("if"),
                      [sym(">"), sym("out_buf"), 0n],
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
                            [sym("=="), sym("err_used"), 0n],
                            [sym("data"), "rt_d_empty"],
                            [sym("call"), "rt_w1s_str_from_buf", sym("err_buf"), sym("err_used")]
                          ]
                        ]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]], 0n, 0n],
                      [
                        sym("if"),
                        [sym(">"), sym("err_buf"), 0n],
                        [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("err_s"), [null]]],
                          [sym("l2"), sym("val"), [sym("call"), "rt_b_cons", sym("out_s"), sym("l1")]]
                        ],
                        [sym("tailcall"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("code"), 3n]], sym("l2")]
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
  ];
}

/**
 * Returns Wave 1 System Unix domain socket builtins (listen/connect/accept/read-line/write/close)
 * with a lock-protected FD table, capability checks, and ppoll-based bounded timeouts.
 */
export function xaAirRtW1sUnixRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1s_ux_sb_chk",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1s_chk_cap", 8n]
    ],
    [
      sym("routine"),
      "rt_w1s_ux_lock",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_lock"]]],
          [sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let-mv"),
            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
            [sym("cas"), sym("i64"), sym("lp"), 0n, 0n, 1n],
            [sym("if"), sym("ok"), [sym("break")]]
          ],
          [sym("spin-hint")]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("lkp"),
          0n,
          [sym("or"), [sym("load"), sym("i64"), sym("lkp"), 0n], 16n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_ux_unlock",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lkp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
        [
          sym("store"),
          sym("i64"),
          sym("lkp"),
          0n,
          [sym("and"), [sym("load"), sym("i64"), sym("lkp"), 0n], -17n]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_lock"]], 0n, 0n]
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
        [sym("or"), [sym("<"), sym("fd"), 0n], [sym("u>="), sym("fd"), 4096n]],
        [
          sym("progn"),
          [sym("if"), [sym(">="), sym("fd"), 0n], [sym("sys-void"), sym("close"), sym("fd")]],
          [sym("ret"), [null]]
        ]
      ],
      [sym("call-void"), "rt_w1s_ux_lock"],
      [
        sym("let*"),
        [
          [sym("gp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_generation"]]],
          [sym("gen"), sym("i64"), [sym("load"), sym("i64"), sym("gp"), 0n]]
        ],
        [
          sym("if"),
          [sym("u>="), sym("gen"), 281474976710655n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_ux_unlock"],
            [sym("sys-void"), sym("close"), sym("fd")],
            [sym("ret"), [null]]
          ]
        ],
        [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1n]],
        [sym("store"), sym("i64"), sym("gp"), 0n, sym("gen")],
        [
          sym("let"),
          [[sym("handle"), sym("i64"), [sym("or"), [sym("shl"), sym("gen"), 12n], sym("fd")]]],
          [
            sym("storex"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_unix_fd_tab"]],
            sym("fd"),
            8n,
            0n,
            sym("handle")
          ],
          [sym("call-void"), "rt_w1s_ux_unlock"],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("handle"), 3n]]]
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
      [sym("if"), [sym("<"), sym("handle_i"), 4096n], [sym("ret"), -1n]],
      [
        sym("let"),
        [[sym("fd"), sym("i64"), [sym("and"), sym("handle_i"), 4095n]]],
        [sym("call-void"), "rt_w1s_ux_lock"],
        [
          sym("let*"),
          [
            [sym("tab"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_unix_fd_tab"]]],
            [sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("tab"), sym("fd"), 8n, 0n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("cur"), sym("handle_i")],
            [sym("progn"), [sym("call-void"), "rt_w1s_ux_unlock"], [sym("ret"), -1n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("remove_p"), 0n],
            [
              sym("progn"),
              [sym("storex"), sym("i64"), sym("tab"), sym("fd"), 8n, 0n, 0n],
              [sym("call-void"), "rt_w1s_ux_unlock"],
              [sym("ret"), sym("fd")]
            ],
            [
              sym("let"),
              [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030n, 0n]]],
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
      null,
      [sym("attrs"), sym("noguard")],
      [sym("memset"), [sym("i64->ptr"), sym("addr")], 0n, 112n],
      [sym("store"), sym("i16"), [sym("i64->ptr"), sym("addr")], 0n, [sym("trunc"), sym("i16"), 1n]],
      [
        sym("let*"),
        [
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]]
        ],
        [
          sym("if"),
          [sym(">"), sym("slen"), 0n],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("addr"), 2n]],
            [sym("i64->ptr"), [sym("+"), sym("po"), 16n]],
            sym("slen")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_now_ns",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1n, [sym("ptr->i64"), sym("ts")]]]
        ],
        [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), sym("rc")]],
        [
          sym("ret"),
          [
            sym("+"),
            [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0n], 1000000000n],
            [sym("load"), sym("i64"), sym("ts"), 8n]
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
        [[sym("pfd"), sym("ptr"), [sym("alloca"), 8n]], [sym("ts"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
        [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), sym("events")]],
        [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
        [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("tmo_ns"), 1000000000n]],
        [sym("store"), sym("i64"), sym("ts"), 8n, [sym("srem"), sym("tmo_ns"), 1000000000n]],
        [
          sym("ret"),
          [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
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
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("slen"), 1n], [sym(">"), sym("slen"), 107n]],
            [sym("ret"), [null]]
          ],
          [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
          [
            sym("let"),
            [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1n, 524289n, 0n]]],
            [sym("if"), [sym("<"), sym("sfd"), 0n], [sym("ret"), [null]]],
            [
              sym("if"),
              [sym("u>="), sym("sfd"), 4096n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [
                [sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112n]]],
                [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
                [sym("path_cstr"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]]
              ],
              [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("bind"), sym("sfd"), sym("sa"), 110n], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("<"), [sym("call"), "rt_w1s_stat_path", sym("path_cstr"), 1n, sym("st")], 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
              ],
              [
                sym("let*"),
                [
                  [sym("mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
                  [sym("ino"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24n]],
                  [sym("dev"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("mode"), 61440n], 49152n],
                  [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("<"), [sym("sys"), sym("fchmodat"), -100n, sym("path_cstr"), 384n, 0n], 0n],
                    [sym("<"), [sym("sys"), sym("listen"), sym("sfd"), 16n], 0n]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_w1s_stat_path", sym("path_cstr"), 1n, sym("st")], 0n],
                      [
                        sym("let"),
                        [
                          [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
                          [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24n]],
                          [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), [sym("and"), sym("cur_mode"), 61440n], 49152n],
                            [sym("=="), sym("cur_ino"), sym("ino")],
                            [sym("=="), sym("cur_dev"), sym("dev")]
                          ],
                          [sym("sys-void"), sym("unlinkat"), -100n, sym("path_cstr"), 0n]
                        ]
                      ]
                    ],
                    [sym("sys-void"), sym("close"), sym("sfd")],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("pub"), sym("val"), [sym("call"), "rt_w1s_ux_fd_publish", sym("sfd")]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("pub")], 7n],
                    [
                      sym("let"),
                      [[sym("pc2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]]],
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_w1s_stat_path", sym("pc2"), 1n, sym("st")], 0n],
                        [
                          sym("let"),
                          [
                            [sym("cur_mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
                            [sym("cur_ino"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24n]],
                            [sym("cur_dev"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), sym("cur_mode"), 61440n], 49152n],
                              [sym("=="), sym("cur_ino"), sym("ino")],
                              [sym("=="), sym("cur_dev"), sym("dev")]
                            ],
                            [sym("sys-void"), sym("unlinkat"), -100n, sym("pc2"), 0n]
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
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("slen"), 1n], [sym(">"), sym("slen"), 107n]],
            [sym("ret"), [null]]
          ],
          [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
          [
            sym("let"),
            [[sym("sfd"), sym("i64"), [sym("sys"), sym("socket"), 1n, 524289n, 0n]]],
            [sym("if"), [sym("<"), sym("sfd"), 0n], [sym("ret"), [null]]],
            [
              sym("if"),
              [sym("u>="), sym("sfd"), 4096n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [[sym("sa"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112n]]], [sym("rc"), sym("i64"), -4n]],
              [sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
              [
                sym("while"),
                [sym("=="), sym("rc"), -4n],
                [sym("set!"), sym("rc"), [sym("sys"), sym("connect"), sym("sfd"), sym("sa"), 110n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("rc"), 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("sfd")], [sym("ret"), [null]]]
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
      [sym("call-void"), "rt_w1s_helper_reap", 100n],
      [
        sym("let"),
        [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("lfd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 0n]]],
          [sym("if"), [sym("<"), sym("lfd"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("cfd"), sym("i64"), -4n]],
            [
              sym("while"),
              [sym("=="), sym("cfd"), -4n],
              [sym("set!"), sym("cfd"), [sym("sys"), sym("accept4"), sym("lfd"), 0n, 0n, 524288n]]
            ],
            [sym("sys-void"), sym("close"), sym("lfd")],
            [sym("if"), [sym("<"), sym("cfd"), 0n], [sym("ret"), [null]]],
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
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 0n]]],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]], [sym("deadline"), sym("i64"), -1n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
              0n,
              [sym("+"), sym("fd"), 1n]
            ],
            [
              sym("if"),
              [sym(">="), sym("tmo_ms"), 0n],
              [
                sym("let"),
                [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                [
                  sym("if"),
                  [sym("<"), sym("now"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let-mv"),
                  [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                  [sym("add-ovf"), sym("now"), [sym("*"), sym("tmo_ms"), 1000000n]],
                  [
                    sym("if"),
                    sym("ovf"),
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("ret"), [null]]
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
                  [sym("if"), [sym(">="), sym("tmo_ms"), 0n], [sym("+"), sym("max_b"), 1n], sym("max_b")]
                ],
                [sym("buf"), sym("i64"), 0n],
                [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), 0n],
                  [sym("got"), sym("i64"), 0n],
                  [sym("failed"), sym("i64"), 0n],
                  [sym("peek_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
                  [sym("pflags"), sym("i64"), [sym("if"), [sym(">="), sym("deadline"), 0n], 66n, 2n]]
                ],
                [
                  sym("while"),
                  [sym("=="), 1n, 1n],
                  [
                    sym("if"),
                    [sym(">="), sym("deadline"), 0n],
                    [
                      sym("let"),
                      [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                      [
                        sym("if"),
                        [sym("<="), sym("left"), 0n],
                        [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("u>="), sym("n"), sym("cap")],
                    [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("rem_cap"), sym("i64"), [sym("-"), sym("cap"), sym("n")]],
                      [sym("want"), sym("i64"), [sym("if"), [sym(">"), sym("rem_cap"), 4096n], 4096n, sym("rem_cap")]],
                      [
                        sym("rc"),
                        sym("i64"),
                        [sym("sys"), sym("recvfrom"), sym("fd"), sym("peek_buf"), sym("want"), sym("pflags"), 0n, 0n]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("and"), [sym(">="), sym("deadline"), 0n], [sym("=="), sym("rc"), -11n]],
                      [
                        sym("let"),
                        [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                        [
                          sym("if"),
                          [sym("<="), sym("left"), 0n],
                          [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                        ],
                        [
                          sym("let"),
                          [[sym("prc"), sym("i64"), [sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 1n, sym("left")]]],
                          [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("prc"), -4n], [sym(">"), sym("prc"), 0n]],
                            [sym("continue")]
                          ],
                          [sym("set!"), sym("failed"), 1n],
                          [sym("break")]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("rc"), 0n],
                      [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("rc"), 0n],
                      [
                        sym("progn"),
                        [sym("if"), [sym(">="), sym("deadline"), 0n], [sym("set!"), sym("failed"), 1n]],
                        [sym("break")]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("j"), sym("i64"), 0n], [sym("found_nl"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("rc")],
                        [
                          sym("if"),
                          [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("peek_buf")], sym("j")]],
                            10n
                          ],
                          [sym("progn"), [sym("set!"), sym("found_nl"), 1n], [sym("break")]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("consume"),
                            sym("i64"),
                            [sym("if"), [sym("!="), sym("found_nl"), 0n], [sym("+"), sym("j"), 1n], sym("rc")]
                          ],
                          [sym("cflags"), sym("i64"), [sym("if"), [sym(">="), sym("deadline"), 0n], 64n, 0n]],
                          [sym("off"), sym("i64"), 0n],
                          [sym("c_err"), sym("i64"), 0n]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("=="), sym("buf"), 0n], [sym(">"), [sym("+"), sym("n"), sym("consume")], 4096n]],
                          [
                            sym("let"),
                            [[sym("mb"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("cap"), 0n]]],
                            [
                              sym("if"),
                              [sym("<="), sym("mb"), 0n],
                              [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                            ],
                            [sym("set!"), sym("buf"), sym("mb")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("buf")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("cap")],
                            [
                              sym("let"),
                              [[sym("ci"), sym("i64"), 0n]],
                              [
                                sym("while"),
                                [sym("<"), sym("ci"), sym("n")],
                                [
                                  sym("store"),
                                  sym("i8"),
                                  [sym("i64->ptr"), sym("buf")],
                                  sym("ci"),
                                  [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sbuf")], sym("ci")]
                                ],
                                [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("let"),
                          [[sym("dst"), sym("i64"), [sym("if"), [sym("!="), sym("buf"), 0n], sym("buf"), sym("sbuf")]]],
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
                                    [sym("+"), [sym("+"), sym("dst"), sym("n")], sym("off")],
                                    [sym("-"), sym("consume"), sym("off")],
                                    sym("cflags"),
                                    0n,
                                    0n
                                  ]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("crc"), -4n],
                                [
                                  sym("progn"),
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym(">="), sym("deadline"), 0n],
                                      [sym("<="), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]], 0n]
                                    ],
                                    [sym("progn"), [sym("set!"), sym("c_err"), 1n], [sym("break")]]
                                  ],
                                  [sym("continue")]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("deadline"), 0n], [sym("=="), sym("crc"), -11n]],
                                [
                                  sym("let"),
                                  [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                                  [
                                    sym("if"),
                                    [sym("<="), sym("left"), 0n],
                                    [sym("progn"), [sym("set!"), sym("c_err"), 1n], [sym("break")]]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("prc"), sym("i64"), [sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 1n, sym("left")]]],
                                    [
                                      sym("if"),
                                      [sym("or"), [sym("=="), sym("prc"), -4n], [sym(">"), sym("prc"), 0n]],
                                      [sym("continue")]
                                    ],
                                    [sym("set!"), sym("c_err"), 1n],
                                    [sym("break")]
                                  ]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("<="), sym("crc"), 0n],
                                [sym("progn"), [sym("set!"), sym("c_err"), 1n], [sym("break")]]
                              ],
                              [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("crc")]]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("c_err"), 0n],
                          [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                        ],
                        [sym("set!"), sym("got"), 1n],
                        [
                          sym("if"),
                          [sym("!="), sym("found_nl"), 0n],
                          [sym("progn"), [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("j")]], [sym("break")]]
                        ],
                        [sym("set!"), sym("n"), [sym("+"), sym("n"), sym("consume")]]
                      ]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                [sym("sys-void"), sym("close"), sym("fd")],
                [
                  sym("if"),
                  [sym("or"), [sym("!="), sym("failed"), 0n], [sym("=="), sym("got"), 0n]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("!="), sym("buf"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                      ]
                    ],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("src"), sym("i64"), [sym("if"), [sym("!="), sym("buf"), 0n], sym("buf"), sym("sbuf")]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym(">"), sym("n"), 0n],
                      [
                        sym("=="),
                        [
                          sym("zext"),
                          sym("i64"),
                          [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], [sym("-"), sym("n"), 1n]]
                        ],
                        13n
                      ]
                    ],
                    [sym("set!"), sym("n"), [sym("-"), sym("n"), 1n]]
                  ],
                  [
                    sym("let"),
                    [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("src"), sym("n")]]],
                    [
                      sym("if"),
                      [sym("!="), sym("buf"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                      ]
                    ],
                    [sym("ret"), sym("s")]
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
      "rt_b_unix_read_line",
      [[sym("h"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1s_ux_read_line_impl", sym("h"), 16777216n, -1n]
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
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
            [sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("mb"), 1n],
              [sym(">"), sym("mb"), 16777216n],
              [sym("<"), sym("tm"), 1n],
              [sym(">"), sym("tm"), 60000n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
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
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("sw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 0n]]],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [
            sym("let*"),
            [
              [sym("so"), sym("i64"), [sym("-"), sym("sw"), 2n]],
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
              [sym("p"), sym("i64"), [sym("+"), sym("so"), 16n]],
              [sym("rem"), sym("i64"), sym("slen")],
              [sym("ok"), sym("i64"), 1n]
            ],
            [
              sym("while"),
              [sym(">"), sym("rem"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("rc"),
                    sym("i64"),
                    [sym("sys"), sym("sendto"), sym("fd"), sym("p"), sym("rem"), 16384n, 0n, 0n]
                  ]
                ],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [
                  sym("if"),
                  [sym("<="), sym("rc"), 0n],
                  [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("rc")]],
                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
              ]
            ],
            [sym("sys-void"), sym("close"), sym("fd")],
            [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], [sym("true")], [null]]]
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
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("sw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("tm"), sym("i64"), [sym("sar"), sym("tw"), 3n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("tm"), 1n], [sym(">"), sym("tm"), 60000n]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 0n]]],
            [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [
                sym("if"),
                [sym("<"), sym("now"), 0n],
                [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [[sym("deadline"), sym("i64"), 0n]],
                [
                  sym("let-mv"),
                  [[sym("dl"), sym("i64")], [sym("ovf"), sym("b1")]],
                  [sym("add-ovf"), sym("now"), [sym("*"), sym("tm"), 1000000n]],
                  [
                    sym("if"),
                    sym("ovf"),
                    [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                  ],
                  [sym("set!"), sym("deadline"), sym("dl")]
                ],
                [
                  sym("let*"),
                  [
                    [sym("so"), sym("i64"), [sym("-"), sym("sw"), 2n]],
                    [sym("rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
                    [sym("p"), sym("i64"), [sym("+"), sym("so"), 16n]],
                    [sym("ok"), sym("i64"), 1n]
                  ],
                  [
                    sym("while"),
                    [sym(">"), sym("rem"), 0n],
                    [
                      sym("let"),
                      [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                      [
                        sym("if"),
                        [sym("<="), sym("left"), 0n],
                        [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("rc"),
                          sym("i64"),
                          [sym("sys"), sym("sendto"), sym("fd"), sym("p"), sym("rem"), 16448n, 0n, 0n]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                      [
                        sym("if"),
                        [sym("=="), sym("rc"), -11n],
                        [
                          sym("let"),
                          [[sym("left"), sym("i64"), [sym("-"), sym("deadline"), [sym("call"), "rt_w1s_now_ns"]]]],
                          [
                            sym("if"),
                            [sym("<="), sym("left"), 0n],
                            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                          ],
                          [
                            sym("let"),
                            [[sym("prc"), sym("i64"), [sym("call"), "rt_w1s_ppoll_fd", sym("fd"), 4n, sym("left")]]],
                            [
                              sym("if"),
                              [sym("or"), [sym("=="), sym("prc"), -4n], [sym(">"), sym("prc"), 0n]],
                              [sym("continue")]
                            ],
                            [sym("set!"), sym("ok"), 0n],
                            [sym("break")]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("<="), sym("rc"), 0n],
                        [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                      ],
                      [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("rc")]],
                      [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
                    ]
                  ],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], [sym("true")], [null]]]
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
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("fd"), sym("i64"), [sym("call"), "rt_w1s_ux_fd_get", [sym("sar"), sym("hw"), 3n], 1n]]],
          [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
          [sym("sys-void"), sym("close"), sym("fd")],
          [sym("ret"), [sym("true")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_sb_chk",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("call-void"), "rt_sb_cap_err"]]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_unmap",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")], [sym("fd1"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("and"), [sym(">"), sym("base"), 0n], [sym(">"), sym("sz"), 0n]],
        [sym("sys-void"), sym("munmap"), sym("base"), sym("sz")]
      ],
      [sym("if"), [sym(">"), sym("fd1"), 0n], [sym("sys-void"), sym("close"), [sym("-"), sym("fd1"), 1n]]]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_peer_dead",
      [[sym("fd1"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("fd1"), 0n], [sym("ret"), 0n]],
      [
        sym("impl"),
        [sym("apple"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("flock"), [sym("-"), sym("fd1"), 1n], 5n]]],
            [
              sym("if"),
              [sym("=="), sym("rc"), 0n],
              [sym("progn"), [sym("sys-void"), sym("flock"), [sym("-"), sym("fd1"), 1n], 8n], [sym("ret"), 1n]]
            ],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_release",
      [[sym("idx"), sym("i64")], [sym("poison"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_w1s_ux_lock"],
      [
        sym("let*"),
        [
          [
            sym("sp"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_shm_tab"], [sym("shl"), sym("idx"), 6n]]]
          ],
          [sym("st"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("st"), 1n], 0n],
          [
            sym("let"),
            [
              [sym("base"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
              [sym("sz"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
              [sym("fd1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 48n]]
            ],
            [sym("memset"), sym("sp"), 0n, 64n],
            [sym("call-void"), "rt_w1s_ux_unlock"],
            [sym("call-void"), "rt_w1s_shm_unmap", sym("base"), sym("sz"), sym("fd1")]
          ],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("sp"), 24n, [sym("if"), [sym("!="), sym("poison"), 0n], 4n, 0n]],
            [sym("call-void"), "rt_w1s_ux_unlock"]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_shm_ring_attach",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_shm_sb_chk"],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("path")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 2n]], 8n]
            ]
          ],
          [sym("if"), [sym("<"), sym("slen"), 1n], [sym("ret"), [null]]],
          [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
          [
            sym("impl"),
            [sym("apple"), [sym("ret"), [null]]],
            [
              sym("portable"),
              [
                sym("let"),
                [
                  [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 655362n, 557058n]],
                  [sym("p_cstr"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]],
                  [sym("fd"), sym("i64"), -4n]
                ],
                [
                  sym("while"),
                  [sym("=="), sym("fd"), -4n],
                  [sym("set!"), sym("fd"), [sym("sys"), sym("openat"), -100n, sym("p_cstr"), sym("oflags"), 0n]]
                ],
                [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [null]]],
                [
                  sym("let*"),
                  [
                    [sym("stb"), sym("ptr"), [sym("alloca"), 48n]],
                    [sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("stb")]]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("src"), 0n],
                    [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("mode"), sym("i64"), [sym("load"), sym("i64"), sym("stb"), 0n]],
                      [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("stb"), 8n]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n],
                        [sym("<"), sym("fsize"), 65536n],
                        [sym(">"), sym("fsize"), 268435456n]
                      ],
                      [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                    ],
                    [
                      sym("let"),
                      [[sym("base"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("fsize"), 3n, 1n, sym("fd"), 0n]]],
                      [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("base"), 0n], [sym("u>"), sym("base"), -4096n]],
                        [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), [null]]]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("base")]],
                          [sym("m_lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0n]]],
                          [sym("m_hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 4n]]],
                          [sym("ver"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 8n]]],
                          [
                            sym("hflags"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 12n]]
                          ],
                          [sym("req_off"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 16n]]],
                          [sym("req_cap"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 20n]]],
                          [sym("resp_off"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 24n]]],
                          [sym("resp_cap"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 28n]]],
                          [
                            sym("rq_seq"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 32n]]
                          ],
                          [
                            sym("rs_seq"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]]
                          ],
                          [sym("req_end"), sym("i64"), [sym("+"), sym("req_off"), sym("req_cap")]],
                          [sym("resp_end"), sym("i64"), [sym("+"), sym("resp_off"), sym("resp_cap")]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("!="), sym("m_lo"), 1313620312n],
                            [sym("!="), sym("m_hi"), 827148371n],
                            [sym("!="), sym("ver"), 2n],
                            [sym("!="), [sym("and"), sym("hflags"), 1n], 0n],
                            [sym("!="), sym("rs_seq"), sym("rq_seq")],
                            [sym("u>"), sym("rq_seq"), 2147483647n],
                            [sym("<"), sym("req_off"), 64n],
                            [sym("!="), [sym("and"), sym("req_off"), 63n], 0n],
                            [sym("<"), sym("req_cap"), 4096n],
                            [sym(">"), sym("req_end"), sym("fsize")],
                            [sym("<"), sym("resp_off"), 64n],
                            [sym("!="), [sym("and"), sym("resp_off"), 63n], 0n],
                            [sym("<"), sym("resp_cap"), 4096n],
                            [sym(">"), sym("resp_end"), sym("fsize")],
                            [
                              sym("and"),
                              [sym(">"), sym("req_end"), sym("resp_off")],
                              [sym(">"), sym("resp_end"), sym("req_off")]
                            ]
                          ],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("base"), sym("fsize")],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [
                          sym("let"),
                          [[sym("fd1"), sym("i64"), 0n]],
                          [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hflags"), 2n], 0n],
                            [sym("set!"), sym("fd1"), [sym("+"), sym("fd"), 1n]],
                            [sym("sys-void"), sym("close"), sym("fd")]
                          ],
                          [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1s_shm_peer_dead", sym("fd1")], 0n],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_w1s_shm_unmap", sym("base"), sym("fsize"), sym("fd1")],
                              [sym("ret"), [null]]
                            ]
                          ],
                          [sym("call-void"), "rt_w1s_ux_lock"],
                          [
                            sym("let"),
                            [
                              [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_shm_tab"]],
                              [sym("idx"), sym("i64"), -1n],
                              [sym("i"), sym("i64"), 0n]
                            ],
                            [
                              sym("while"),
                              [sym("<"), sym("i"), 32n],
                              [
                                sym("let"),
                                [[sym("ep"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 6n]]]]],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("ep"), 0n], 0n],
                                    [sym("=="), [sym("load"), sym("i64"), sym("ep"), 24n], 0n]
                                  ],
                                  [sym("progn"), [sym("set!"), sym("idx"), sym("i")], [sym("break")]]
                                ]
                              ],
                              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                            ],
                            [
                              sym("if"),
                              [sym("<"), sym("idx"), 0n],
                              [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_ux_unlock"],
                                [sym("call-void"), "rt_w1s_shm_unmap", sym("base"), sym("fsize"), sym("fd1")],
                                [sym("ret"), [null]]
                              ]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("gp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_shm_generation"]]],
                                [sym("gen"), sym("i64"), [sym("load"), sym("i64"), sym("gp"), 0n]]
                              ],
                              [
                                sym("if"),
                                [sym("u>="), sym("gen"), 18014398509481983n],
                                [
                                  sym("progn"),
                                  [sym("call-void"), "rt_w1s_ux_unlock"],
                                  [sym("call-void"), "rt_w1s_shm_unmap", sym("base"), sym("fsize"), sym("fd1")],
                                  [sym("ret"), [null]]
                                ]
                              ],
                              [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1n]],
                              [sym("store"), sym("i64"), sym("gp"), 0n, sym("gen")],
                              [
                                sym("let"),
                                [
                                  [sym("handle"), sym("i64"), [sym("or"), [sym("shl"), sym("gen"), 5n], sym("idx")]],
                                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("idx"), 6n]]]]
                                ],
                                [sym("store"), sym("i64"), sym("sp"), 0n, sym("handle")],
                                [sym("store"), sym("i64"), sym("sp"), 8n, sym("base")],
                                [sym("store"), sym("i64"), sym("sp"), 16n, sym("fsize")],
                                [sym("store"), sym("i64"), sym("sp"), 24n, 0n],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  sym("sp"),
                                  32n,
                                  [sym("or"), sym("req_off"), [sym("shl"), sym("req_cap"), 32n]]
                                ],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  sym("sp"),
                                  40n,
                                  [sym("or"), sym("resp_off"), [sym("shl"), sym("resp_cap"), 32n]]
                                ],
                                [sym("store"), sym("i64"), sym("sp"), 48n, sym("fd1")],
                                [sym("store"), sym("i64"), sym("sp"), 56n, 0n],
                                [sym("call-void"), "rt_w1s_ux_unlock"],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("handle"), 3n]]]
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
      sym("routine"),
      "rt_w1s_shm_classify",
      [[sym("bp"), sym("ptr")], [sym("want"), sym("i64")], [sym("rs"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), [sym("and"), sym("rs"), 2147483647n], sym("want")], [sym("ret"), 1n]],
      [sym("if"), [sym("!="), [sym("and"), sym("rs"), 2147483648n], 0n], [sym("ret"), 2n]],
      [
        sym("if"),
        [
          sym("!="),
          [sym("and"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 12n]], 1n],
          0n
        ],
        [
          sym("if"),
          [
            sym("=="),
            [sym("and"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]], 2147483647n],
            sym("want")
          ],
          [sym("ret"), 1n],
          [sym("ret"), 2n]
        ]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_deadline",
      [[sym("tmo"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("tmo"), 0n], [sym("ret"), -1n]],
      [
        sym("let"),
        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
        [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), -1n]],
        [sym("ret"), [sym("+"), sym("now"), [sym("*"), sym("tmo"), 1000000n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_call_begin",
      [[sym("h"), sym("val")], [sym("req"), sym("val")], [sym("timeout_ms"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("call-void"), "rt_w1s_shm_sb_chk"],
      [
        sym("let"),
        [
          [sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]],
          [sym("rw"), sym("i64"), [sym("val->i64"), sym("req")]],
          [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
            [sym("!="), [sym("and"), sym("tw"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), -1n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("rw"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), -1n]]
        ],
        [
          sym("let"),
          [
            [sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3n]],
            [sym("tmo"), sym("i64"), [sym("sar"), sym("tw"), 3n]],
            [sym("ro"), sym("i64"), [sym("-"), sym("rw"), 2n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("hi"), 32n],
              [sym("<"), sym("tmo"), 0n],
              [sym(">"), sym("tmo"), 3600000n]
            ],
            [sym("ret"), -1n]
          ],
          [
            sym("let"),
            [
              [sym("idx"), sym("i64"), [sym("and"), sym("hi"), 31n]],
              [sym("rlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ro")], 8n]],
              [sym("base"), sym("i64"), 0n],
              [sym("reqw"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_w1s_ux_lock"],
            [
              sym("let"),
              [
                [
                  sym("sp"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_shm_tab"], [sym("shl"), sym("idx"), 6n]]]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("hi")],
                  [sym("!="), [sym("load"), sym("i64"), sym("sp"), 24n], 0n]
                ],
                [sym("progn"), [sym("call-void"), "rt_w1s_ux_unlock"], [sym("ret"), -1n]]
              ],
              [sym("set!"), sym("reqw"), [sym("load"), sym("i64"), sym("sp"), 32n]],
              [
                sym("if"),
                [sym("u>"), sym("rlen"), [sym("shr"), sym("reqw"), 32n]],
                [sym("progn"), [sym("call-void"), "rt_w1s_ux_unlock"], [sym("ret"), -1n]]
              ],
              [sym("store"), sym("i64"), sym("sp"), 24n, 2n],
              [sym("set!"), sym("base"), [sym("load"), sym("i64"), sym("sp"), 8n]],
              [sym("call-void"), "rt_w1s_ux_unlock"],
              [
                sym("let*"),
                [
                  [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("base")]],
                  [
                    sym("cur_req"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 32n]]
                  ],
                  [sym("rs"), sym("i64"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("!="),
                      [sym("and"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 12n]], 1n],
                      0n
                    ],
                    [sym("u>"), sym("cur_req"), 2147483647n],
                    [sym("!="), sym("rs"), sym("cur_req")]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_w1s_shm_release", sym("idx"), 1n], [sym("ret"), -1n]]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("rlen"), 0n],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("base"), [sym("and"), sym("reqw"), 4294967295n]]],
                    [sym("i64->ptr"), [sym("+"), sym("ro"), 16n]],
                    sym("rlen")
                  ]
                ],
                [sym("store-rel"), sym("i32"), sym("bp"), 36n, [sym("trunc"), sym("i32"), sym("rlen")]],
                [
                  sym("let"),
                  [[sym("new_req"), sym("i64"), [sym("and"), [sym("+"), sym("cur_req"), 1n], 2147483647n]]],
                  [sym("store"), sym("i64"), sym("sp"), 56n, sym("new_req")],
                  [sym("store-rel"), sym("i32"), sym("bp"), 32n, [sym("trunc"), sym("i32"), sym("new_req")]],
                  [sym("fence")],
                  [
                    sym("if"),
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 40n]], 0n],
                    [sym("sys-void"), sym("futex"), [sym("+"), sym("base"), 32n], 1n, 1n, 0n, 0n, 0n]
                  ],
                  [sym("ret"), sym("idx")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_call_wait",
      [[sym("idx"), sym("i64")], [sym("spin_iters"), sym("i64")], [sym("deadline_ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("sp"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_shm_tab"], [sym("shl"), sym("idx"), 6n]]]
          ],
          [sym("base"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
          [sym("fd1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 48n]],
          [sym("want"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 56n]],
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("base")]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("spin"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("spin"), sym("spin_iters")],
          [
            sym("let"),
            [
              [
                sym("s0"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_w1s_shm_classify",
                  sym("bp"),
                  sym("want"),
                  [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]]
                ]
              ]
            ],
            [sym("if"), [sym("!="), sym("s0"), 0n], [sym("ret"), sym("s0")]]
          ],
          [sym("spin-hint")],
          [sym("set!"), sym("spin"), [sym("+"), sym("spin"), 1n]]
        ],
        [
          sym("let"),
          [
            [
              sym("s1"),
              sym("i64"),
              [
                sym("call"),
                "rt_w1s_shm_classify",
                sym("bp"),
                sym("want"),
                [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("!="), sym("s1"), 0n], [sym("<"), sym("deadline_ns"), 0n]],
            [sym("ret"), sym("s1")]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("store-rel"), sym("i32"), sym("bp"), 52n, [sym("trunc"), sym("i32"), 1n]],
          [sym("fence")],
          [
            sym("let*"),
            [
              [sym("rs"), sym("i64"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]]],
              [sym("s2"), sym("i64"), [sym("call"), "rt_w1s_shm_classify", sym("bp"), sym("want"), sym("rs")]]
            ],
            [
              sym("if"),
              [sym("!="), sym("s2"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i32"), sym("bp"), 52n, [sym("trunc"), sym("i32"), 0n]],
                [sym("ret"), sym("s2")]
              ]
            ],
            [
              sym("let"),
              [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("deadline_ns")]],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i32"), sym("bp"), 52n, [sym("trunc"), sym("i32"), 0n]],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("let"),
                [[sym("slice"), sym("i64"), [sym("-"), sym("deadline_ns"), sym("now")]]],
                [sym("if"), [sym(">"), sym("slice"), 100000000n], [sym("set!"), sym("slice"), 100000000n]],
                [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("slice"), 1000000000n]],
                [sym("store"), sym("i64"), sym("ts"), 8n, [sym("srem"), sym("slice"), 1000000000n]],
                [
                  sym("sys-void"),
                  sym("futex"),
                  [sym("+"), sym("base"), 44n],
                  0n,
                  sym("rs"),
                  [sym("ptr->i64"), sym("ts")],
                  0n,
                  0n
                ],
                [sym("store-rel"), sym("i32"), sym("bp"), 52n, [sym("trunc"), sym("i32"), 0n]],
                [
                  sym("let"),
                  [
                    [
                      sym("s3"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_w1s_shm_classify",
                        sym("bp"),
                        sym("want"),
                        [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("s3"), 0n], [sym("ret"), sym("s3")]]
                ],
                [sym("if"), [sym("!="), [sym("call"), "rt_w1s_shm_peer_dead", sym("fd1")], 0n], [sym("ret"), 3n]]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_shm_call_finish",
      [[sym("hi"), sym("i64")], [sym("idx"), sym("i64")], [sym("st"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), sym("st"), 1n],
        [sym("progn"), [sym("call-void"), "rt_w1s_shm_release", sym("idx"), 1n], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("ent"), sym("i64"), [sym("+"), [sym("sym-addr"), "rt_shm_tab"], [sym("shl"), sym("idx"), 6n]]],
          [sym("base"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8n]],
          [sym("want"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 56n]],
          [sym("respw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 40n]],
          [
            sym("rlen"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("base")], 48n]]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("rlen"), [sym("shr"), sym("respw"), 32n]],
          [sym("progn"), [sym("call-void"), "rt_w1s_shm_release", sym("idx"), 1n], [sym("ret"), [null]]]
        ],
        [sym("call-void"), "rt_w1s_shm_release", sym("idx"), 0n],
        [sym("if"), [sym("=="), sym("rlen"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
        [
          sym("let*"),
          [
            [
              sym("out"),
              sym("val"),
              [
                sym("if"),
                [sym("u>"), sym("rlen"), 67108864n],
                [sym("call"), "rt_w1s_str_alloc_large", sym("rlen"), 0n],
                [sym("call"), "rt_str_alloc", sym("rlen")]
              ]
            ],
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("ent")]],
            [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("base")]]
          ],
          [sym("call-void"), "rt_w1s_ux_lock"],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("hi")],
              [sym("!="), [sym("load"), sym("i64"), sym("sp"), 24n], 0n]
            ],
            [sym("progn"), [sym("call-void"), "rt_w1s_ux_unlock"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 32n]], sym("want")],
              [
                sym("!="),
                [sym("and"), [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), sym("bp"), 44n]], 2147483647n],
                sym("want")
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_w1s_ux_unlock"], [sym("ret"), [null]]]
          ],
          [sym("store"), sym("i64"), sym("sp"), 24n, 2n],
          [sym("call-void"), "rt_w1s_ux_unlock"],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
            [sym("i64->ptr"), [sym("+"), sym("base"), [sym("and"), sym("respw"), 4294967295n]]],
            sym("rlen")
          ],
          [sym("call-void"), "rt_w1s_shm_release", sym("idx"), 0n],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_shm_ring_call",
      [[sym("h"), sym("val")], [sym("req"), sym("val")], [sym("timeout_ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("idx"),
            sym("i64"),
            [sym("call"), "rt_w1s_shm_call_begin", sym("h"), sym("req"), sym("timeout_ms")]
          ]
        ],
        [sym("if"), [sym("<"), sym("idx"), 0n], [sym("ret"), [null]]],
        [
          sym("let*"),
          [
            [
              sym("dl"),
              sym("i64"),
              [sym("call"), "rt_w1s_shm_deadline", [sym("sar"), [sym("val->i64"), sym("timeout_ms")], 3n]]
            ],
            [sym("st"), sym("i64"), [sym("call"), "rt_w1s_shm_call_wait", sym("idx"), 4000n, sym("dl")]]
          ],
          [
            sym("tailcall"),
            "rt_w1s_shm_call_finish",
            [sym("sar"), [sym("val->i64"), sym("h")], 3n],
            sym("idx"),
            sym("st")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_shm_ring_close",
      [[sym("h"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_shm_sb_chk"],
      [
        sym("let"),
        [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3n]]],
          [sym("if"), [sym("<"), sym("hi"), 32n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("idx"), sym("i64"), [sym("and"), sym("hi"), 31n]]],
            [sym("call-void"), "rt_w1s_ux_lock"],
            [
              sym("let*"),
              [
                [
                  sym("sp"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_shm_tab"], [sym("shl"), sym("idx"), 6n]]]
                ],
                [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0n]],
                [sym("st"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("!="), sym("cur"), sym("hi")], [sym("!="), [sym("and"), sym("st"), 1n], 0n]],
                [sym("progn"), [sym("call-void"), "rt_w1s_ux_unlock"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("st"), 2n], 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("sp"), 0n, 0n],
                  [sym("store"), sym("i64"), sym("sp"), 24n, [sym("or"), sym("st"), 1n]],
                  [sym("call-void"), "rt_w1s_ux_unlock"],
                  [sym("ret"), [sym("true")]]
                ],
                [
                  sym("let"),
                  [
                    [sym("base"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
                    [sym("sz"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                    [sym("fd1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 48n]]
                  ],
                  [sym("memset"), sym("sp"), 0n, 64n],
                  [sym("call-void"), "rt_w1s_ux_unlock"],
                  [sym("call-void"), "rt_w1s_shm_unmap", sym("base"), sym("sz"), sym("fd1")],
                  [sym("ret"), [sym("true")]]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 1 System native parse-lisp reader (|...| symbols, dotted pairs, #(...) vectors)
 * and 88-column format-program S-expression pretty-printer routines.
 */
export function xaAirRtW1sLispIoRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1s_str_join_rev",
      [[sym("rchunks"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("val->i64"), sym("rchunks")], 7n],
        [sym("ret"), [sym("data"), "rt_d_empty"]]
      ],
      [
        sym("let"),
        [
          [sym("tot"), sym("i64"), 0n],
          [sym("cnt"), sym("i64"), 0n],
          [sym("cur"), sym("val"), sym("rchunks")]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [
            sym("let"),
            [
              [
                sym("s"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
              ]
            ],
            [
              sym("set!"),
              sym("tot"),
              [
                sym("+"),
                sym("tot"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 2n]], 8n]
              ]
            ],
            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("cnt"), 1n],
          [
            sym("ret"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rchunks")], 1n]], 8n]
          ]
        ],
        [sym("if"), [sym("<="), sym("tot"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
        [
          sym("let"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
            [sym("wp"), sym("i64"), sym("tot")],
            [sym("c2"), sym("val"), sym("rchunks")]
          ],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("c2")], 7n], 1n],
            [
              sym("let*"),
              [
                [
                  sym("s"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 8n]
                ],
                [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]]
              ],
              [sym("set!"), sym("wp"), [sym("-"), sym("wp"), sym("slen")]],
              [
                sym("if"),
                [sym(">"), sym("slen"), 0n],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n, sym("wp")]],
                  [sym("i64->ptr"), [sym("+"), sym("so"), 16n]],
                  sym("slen")
                ]
              ],
              [
                sym("set!"),
                sym("c2"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 16n]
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
          [sym("si"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2n], 16n]],
          [sym("di"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
          [sym("i"), sym("i64"), sym("beg")],
          [sym("wp"), sym("i64"), 0n]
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
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
            [
              sym("if"),
              [sym("and"), [sym("=="), sym("c"), 92n], [sym("<"), sym("i"), sym("end_i")]],
              [
                sym("let"),
                [
                  [
                    sym("ec"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("si")], sym("i")]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [
                  sym("if"),
                  [sym("=="), sym("ec"), 110n],
                  [sym("set!"), sym("c"), 10n],
                  [
                    sym("if"),
                    [sym("=="), sym("ec"), 116n],
                    [sym("set!"), sym("c"), 9n],
                    [
                      sym("if"),
                      [sym("=="), sym("ec"), 114n],
                      [sym("set!"), sym("c"), 13n],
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
            [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]]
          ]
        ],
        [
          sym("let"),
          [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8n, sym("wp")],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
            sym("wp"),
            [sym("trunc"), sym("i8"), 0n]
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
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), 0n]],
      [
        sym("let"),
        [
          [sym("i"), sym("i64"), 0n],
          [
            sym("c0"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], 0n]]
          ],
          [sym("has_dot_exp"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("c0"), 45n], [sym("=="), sym("c0"), 43n]],
          [sym("set!"), sym("i"), 1n]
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
                    48n
                  ]
                ]
              ],
              [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("if"), [sym("=="), sym("i"), sym("d0")], [sym("ret"), 0n]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]],
                46n
              ]
            ],
            [
              sym("progn"),
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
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
                          48n
                        ]
                      ]
                    ],
                    [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("if"), [sym("=="), sym("i"), sym("d1")], [sym("ret"), 0n]],
                [sym("set!"), sym("has_dot_exp"), 1n]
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
                  32n
                ],
                101n
              ]
            ],
            [
              sym("progn"),
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
              [sym("if"), [sym(">="), sym("i"), sym("n")], [sym("ret"), 0n]],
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
                  [sym("or"), [sym("=="), sym("ec"), 45n], [sym("=="), sym("ec"), 43n]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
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
                          48n
                        ]
                      ]
                    ],
                    [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ],
                [sym("if"), [sym("=="), sym("i"), sym("d2")], [sym("ret"), 0n]],
                [sym("set!"), sym("has_dot_exp"), 1n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("i"), sym("n")], [sym("!="), sym("has_dot_exp"), 0n]],
            [sym("ret"), 1n],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_pl_cache_syms",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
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
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752n]], 0n, sym("s0")],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760n]], 0n, sym("s1")],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768n]], 0n, sym("s2")],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776n]], 0n, sym("s3")],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784n]], 0n, sym("s4")],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792n]], 0n, sym("s5")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_pl_err",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("av"), sym("ptr"), [sym("alloca"), 8n]]],
        [sym("store"), sym("val"), sym("av"), 0n, sym("msg")],
        [sym("call-void"), "rt_b_error", 1n, sym("av")],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_pl_err_suffix",
      [
        [sym("src"), sym("val")],
        [sym("idx_in"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("msg"), sym("val")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [
          [sym("idx"), sym("i64"), sym("idx_in")],
          [sym("delim_p"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1s_pl_delim"]]],
          [sym("is_sb"), sym("b1"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("idx"), sym("slen")],
          [sym("if"), sym("is_sb"), [sym("call-void"), "rt_w1s_sb_tick"]],
          [
            sym("let*"),
            [
              [sym("base_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2n], 16n]],
              [
                sym("c"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("idx")]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("c"), 59n],
              [
                sym("let"),
                [
                  [
                    sym("nl"),
                    sym("i64"),
                    [
                      sym("sar"),
                      [
                        sym("val->i64"),
                        [
                          sym("call"),
                          "rt_w1d_find_byte_short",
                          [sym("i64->ptr"), sym("base_p")],
                          [sym("+"), sym("idx"), 1n],
                          sym("slen"),
                          10n
                        ]
                      ],
                      3n
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("idx"),
                  [sym("if"), [sym("<"), sym("nl"), 0n], sym("slen"), [sym("+"), sym("nl"), 1n]]
                ],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("c"), 34n], [sym("=="), sym("c"), 124n]],
              [
                sym("let"),
                [[sym("term"), sym("i64"), sym("c")], [sym("j"), sym("i64"), [sym("+"), sym("idx"), 1n]]],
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
                      [sym("=="), sym("ch"), 92n],
                      [sym("set!"), sym("j"), [sym("+"), sym("j"), 2n]],
                      [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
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
                      [sym("=="), sym("term"), 34n],
                      [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_ustr"]],
                      [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_ubar"]]
                    ],
                    [sym("ret")]
                  ]
                ],
                [sym("set!"), sym("idx"), [sym("+"), sym("j"), 1n]],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("c"), 44n],
                [sym("<"), [sym("+"), sym("idx"), 1n], sym("slen")],
                [
                  sym("=="),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], [sym("+"), sym("idx"), 1n]]
                  ],
                  64n
                ]
              ],
              [sym("progn"), [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 2n]], [sym("continue")]]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("delim_p")], sym("c")]],
                0n
              ],
              [sym("progn"), [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]], [sym("continue")]]
            ],
            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
            [
              sym("while"),
              [sym("<"), sym("idx"), sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("ch"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("idx")]]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("delim_p")], sym("ch")]],
                    0n
                  ],
                  [sym("break")]
                ],
                [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_w1s_pl_err", sym("msg")],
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
        [sym("!="), [sym("and"), [sym("val->i64"), sym("src")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [
          [
            sym("slen"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("src")], 2n]], 8n]
          ],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("is_sb"), sym("b1"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]]
        ],
        [
          sym("if"),
          sym("is_sb"),
          [
            sym("let"),
            [
              [
                sym("slim"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("slim"), 0n], [sym("u<="), [sym("fp-get")], sym("slim")]],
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
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n],
                    [sym("+"), sym("slen"), 1n]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n, sym("f")],
              [sym("if"), [sym("<"), sym("f"), 0n], [sym("call-void"), "rt_sandbox_fuel_err"]]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752n]], 0n], 0n],
            [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n]
          ],
          [sym("call-void"), "rt_w1s_pl_cache_syms", sym("tc")]
        ],
        [
          sym("let*"),
          [
            [
              sym("has_cache"),
              sym("b1"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752n]], 0n], 0n]
            ],
            [
              sym("sym_q"),
              sym("val"),
              [
                sym("if"),
                sym("has_cache"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752n]], 0n],
                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_quote"]]
              ]
            ],
            [
              sym("sym_qq"),
              sym("val"),
              [
                sym("if"),
                sym("has_cache"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760n]], 0n],
                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_qq"]]
              ]
            ],
            [
              sym("sym_unq"),
              sym("val"),
              [
                sym("if"),
                sym("has_cache"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768n]], 0n],
                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_unq"]]
              ]
            ],
            [
              sym("sym_unqs"),
              sym("val"),
              [
                sym("if"),
                sym("has_cache"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776n]], 0n],
                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_unqs"]]
              ]
            ],
            [
              sym("sym_dot"),
              sym("val"),
              [
                sym("if"),
                sym("has_cache"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784n]], 0n],
                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_dot"]]
              ]
            ],
            [
              sym("sym_veclit"),
              sym("val"),
              [
                sym("if"),
                sym("has_cache"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792n]], 0n],
                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w1s_veclit"]]
              ]
            ],
            [sym("delim_p"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1s_pl_delim"]]],
            [sym("kbuf_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
            [sym("kstk_ovf"), sym("val"), [null]],
            [sym("depth"), sym("i64"), 0n],
            [sym("cur_k"), sym("i64"), 0n],
            [sym("stk"), sym("val"), [null]],
            [sym("cur_items"), sym("val"), [null]],
            [sym("qstk"), sym("val"), [null]],
            [sym("cur_q"), sym("val"), [null]],
            [sym("idx"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym(">="), sym("slen"), 2n],
            [
              sym("let"),
              [[sym("sb_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2n], 16n]]],
              [
                sym("if"),
                [
                  sym("and"),
                  [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb_p")], 0n]],
                    35n
                  ],
                  [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb_p")], 1n]],
                    33n
                  ]
                ],
                [
                  sym("progn"),
                  [sym("set!"), sym("idx"), 2n],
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
                      [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
                      [sym("if"), [sym("=="), sym("ch"), 10n], [sym("break")]]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("idx"), sym("slen")],
            [sym("if"), sym("is_sb"), [sym("call-void"), "rt_w1s_sb_tick"]],
            [
              sym("let"),
              [[sym("base_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("src")], 2n], 16n]]],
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
                      2n
                    ],
                    [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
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
                  [sym("=="), sym("c"), 59n],
                  [
                    sym("let"),
                    [
                      [
                        sym("nl"),
                        sym("i64"),
                        [
                          sym("sar"),
                          [
                            sym("val->i64"),
                            [
                              sym("call"),
                              "rt_w1d_find_byte_short",
                              [sym("i64->ptr"), sym("base_p")],
                              [sym("+"), sym("idx"), 1n],
                              sym("slen"),
                              10n
                            ]
                          ],
                          3n
                        ]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("idx"),
                      [sym("if"), [sym("<"), sym("nl"), 0n], sym("slen"), [sym("+"), sym("nl"), 1n]]
                    ],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("c"), 39n], [sym("=="), sym("c"), 96n], [sym("=="), sym("c"), 44n]],
                  [
                    sym("let"),
                    [
                      [
                        sym("qsym"),
                        sym("val"),
                        [
                          sym("if"),
                          [sym("=="), sym("c"), 39n],
                          sym("sym_q"),
                          [sym("if"), [sym("=="), sym("c"), 96n], sym("sym_qq"), sym("sym_unq")]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("c"), 44n],
                        [sym("<"), sym("idx"), sym("slen")],
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("idx")]],
                          64n
                        ]
                      ],
                      [
                        sym("progn"),
                        [sym("set!"), sym("qsym"), sym("sym_unqs")],
                        [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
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
                        [sym("=="), sym("c"), 35n],
                        [sym("<"), [sym("+"), sym("idx"), 1n], sym("slen")],
                        [
                          sym("=="),
                          [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], [sym("+"), sym("idx"), 1n]]
                          ],
                          40n
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("c"), 40n], sym("is_vec_open")],
                    [
                      sym("progn"),
                      [sym("set!"), sym("idx"), [sym("+"), sym("idx"), [sym("if"), sym("is_vec_open"), 2n, 1n]]],
                      [sym("set!"), sym("stk"), [sym("call"), "rt_b_cons", sym("cur_items"), sym("stk")]],
                      [sym("set!"), sym("cur_items"), [null]],
                      [
                        sym("if"),
                        [sym("<"), sym("depth"), 512n],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("kbuf_i")], sym("depth"), 8n, 0n, sym("cur_k")],
                        [
                          sym("set!"),
                          sym("kstk_ovf"),
                          [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("cur_k"), 3n]], sym("kstk_ovf")]
                        ]
                      ],
                      [sym("set!"), sym("depth"), [sym("+"), sym("depth"), 1n]],
                      [sym("set!"), sym("cur_k"), [sym("if"), sym("is_vec_open"), 2n, 1n]],
                      [sym("set!"), sym("qstk"), [sym("call"), "rt_b_cons", sym("cur_q"), sym("qstk")]],
                      [sym("set!"), sym("cur_q"), [null]],
                      [sym("continue")]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("item"), sym("val"), [null]],
                    [sym("is_dot"), sym("i64"), 0n],
                    [sym("have_item"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("c"), 41n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
                      [
                        sym("if"),
                        [sym("=="), sym("depth"), 0n],
                        [
                          sym("progn"),
                          [
                            sym("call-void"),
                            "rt_w1s_pl_err_suffix",
                            sym("src"),
                            sym("idx"),
                            sym("slen"),
                            [sym("data"), "rt_d_w1s_pl_unexp"]
                          ],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("val->i64"), sym("cur_q")], 7n],
                        [
                          sym("progn"),
                          [
                            sym("call-void"),
                            "rt_w1s_pl_err_suffix",
                            sym("src"),
                            sym("idx"),
                            sym("slen"),
                            [sym("data"), "rt_d_w1s_pl_dang"]
                          ],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [
                        sym("let*"),
                        [
                          [sym("fl"), sym("i64"), sym("cur_k")],
                          [sym("fkind"), sym("i64"), [sym("and"), sym("fl"), 3n]],
                          [sym("dot_penult"), sym("b1"), [sym("!="), [sym("and"), sym("fl"), 8n], 0n]],
                          [sym("ritems"), sym("val"), sym("cur_items")]
                        ],
                        [sym("set!"), sym("cur_items"), [sym("call"), "rt_b_car", sym("stk")]],
                        [sym("set!"), sym("stk"), [sym("call"), "rt_b_cdr", sym("stk")]],
                        [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1n]],
                        [
                          sym("if"),
                          [sym("<"), sym("depth"), 512n],
                          [
                            sym("set!"),
                            sym("cur_k"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("kbuf_i")], sym("depth"), 8n, 0n]
                          ],
                          [
                            sym("progn"),
                            [
                              sym("set!"),
                              sym("cur_k"),
                              [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_car", sym("kstk_ovf")]], 3n]
                            ],
                            [sym("set!"), sym("kstk_ovf"), [sym("call"), "rt_b_cdr", sym("kstk_ovf")]]
                          ]
                        ],
                        [sym("set!"), sym("cur_q"), [sym("call"), "rt_b_car", sym("qstk")]],
                        [sym("set!"), sym("qstk"), [sym("call"), "rt_b_cdr", sym("qstk")]],
                        [
                          sym("if"),
                          [sym("=="), sym("fkind"), 2n],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              sym("dot_penult"),
                              [
                                sym("progn"),
                                [
                                  sym("call-void"),
                                  "rt_w1s_pl_err_suffix",
                                  sym("src"),
                                  sym("idx"),
                                  sym("slen"),
                                  [sym("data"), "rt_d_w1s_pl_vdot"]
                                ],
                                [sym("ret"), [null]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("as_val"), 0n],
                              [
                                sym("let"),
                                [[sym("rev"), sym("val"), [sym("call"), "rt_fbip_reverse", sym("ritems")]]],
                                [sym("set!"), sym("item"), [sym("call"), "rt_b_cons", sym("sym_veclit"), sym("rev")]]
                              ],
                              [
                                sym("let"),
                                [[sym("vcnt"), sym("i64"), 0n], [sym("vc"), sym("val"), sym("ritems")]],
                                [
                                  sym("while"),
                                  [sym("=="), [sym("and"), [sym("val->i64"), sym("vc")], 7n], 1n],
                                  [sym("set!"), sym("vcnt"), [sym("+"), sym("vcnt"), 1n]],
                                  [
                                    sym("set!"),
                                    sym("vc"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vc")], 1n]], 16n]
                                  ]
                                ],
                                [
                                  sym("let*"),
                                  [
                                    [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("vcnt"), 8n]]],
                                    [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                    [sym("vi"), sym("i64"), [sym("-"), sym("vcnt"), 1n]],
                                    [sym("vr"), sym("val"), sym("ritems")]
                                  ],
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("vp")],
                                    0n,
                                    [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("vp")], 8n, sym("vcnt")],
                                  [
                                    sym("while"),
                                    [sym(">="), sym("vi"), 0n],
                                    [
                                      sym("storex"),
                                      sym("val"),
                                      [sym("i64->ptr"), [sym("+"), sym("vp"), 16n]],
                                      sym("vi"),
                                      8n,
                                      0n,
                                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vr")], 1n]], 8n]
                                    ],
                                    [
                                      sym("set!"),
                                      sym("vr"),
                                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vr")], 1n]], 16n]
                                    ],
                                    [sym("set!"), sym("vi"), [sym("-"), sym("vi"), 1n]]
                                  ],
                                  [sym("set!"), sym("item"), [sym("i64->val"), [sym("or"), sym("vp"), 5n]]]
                                ]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              sym("dot_penult"),
                              [sym("=="), [sym("and"), [sym("val->i64"), sym("ritems")], 7n], 1n],
                              [sym("=="), [sym("and"), [sym("val->i64"), [sym("call"), "rt_b_cdr", sym("ritems")]], 7n], 1n],
                              [sym("=="), [sym("and"), [sym("val->i64"), [sym("call"), "rt_b_cddr", sym("ritems")]], 7n], 1n],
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
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("rc")], 7n], 1n],
                                [
                                  sym("set!"),
                                  sym("acc"),
                                  [sym("call"), "rt_b_cons", [sym("call"), "rt_b_car", sym("rc")], sym("acc")]
                                ],
                                [sym("set!"), sym("rc"), [sym("call"), "rt_b_cdr", sym("rc")]]
                              ],
                              [sym("set!"), sym("item"), sym("acc")]
                            ],
                            [sym("set!"), sym("item"), [sym("call"), "rt_fbip_reverse", sym("ritems")]]
                          ]
                        ],
                        [sym("set!"), sym("have_item"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), sym("have_item"), 0n],
                      [sym("or"), [sym("=="), sym("c"), 34n], [sym("=="), sym("c"), 124n]]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("term"), sym("i64"), sym("c")],
                        [sym("has_esc"), sym("i64"), 0n],
                        [sym("beg"), sym("i64"), [sym("+"), sym("idx"), 1n]],
                        [sym("j"), sym("i64"), [sym("+"), sym("idx"), 1n]]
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
                            [sym("=="), sym("ch"), 92n],
                            [sym("progn"), [sym("set!"), sym("has_esc"), 1n], [sym("set!"), sym("j"), [sym("+"), sym("j"), 2n]]],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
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
                            [sym("=="), sym("term"), 34n],
                            [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_ustr"]],
                            [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_ubar"]]
                          ],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("set!"), sym("idx"), [sym("+"), sym("j"), 1n]],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym("=="), sym("term"), 124n],
                          [sym("=="), sym("has_esc"), 0n],
                          [sym("<="), [sym("-"), sym("j"), sym("beg")], 512n]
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
                                [sym("=="), sym("has_esc"), 0n],
                                [
                                  sym("call"),
                                  "rt_b_substring",
                                  sym("src"),
                                  [sym("fix-word"), [sym("shl"), sym("beg"), 3n]],
                                  [sym("fix-word"), [sym("shl"), sym("j"), 3n]]
                                ],
                                [sym("call"), "rt_w1s_pl_unesc", sym("src"), sym("beg"), sym("j")]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("term"), 34n],
                            [sym("set!"), sym("item"), sym("sv")],
                            [sym("set!"), sym("item"), [sym("call"), "rt_b_string_to_symbol", sym("sv")]]
                          ]
                        ]
                      ],
                      [sym("set!"), sym("have_item"), 1n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("have_item"), 0n],
                    [
                      sym("let"),
                      [[sym("beg"), sym("i64"), sym("idx")], [sym("j"), sym("i64"), [sym("+"), sym("idx"), 1n]]],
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
                              0n
                            ],
                            [sym("break")]
                          ],
                          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                        ]
                      ],
                      [sym("set!"), sym("idx"), sym("j")],
                      [
                        sym("let*"),
                        [
                          [sym("alen"), sym("i64"), [sym("-"), sym("j"), sym("beg")]],
                          [sym("ap"), sym("i64"), [sym("+"), sym("base_p"), sym("beg")]],
                          [sym("c0"), sym("i64"), sym("c")]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("=="), sym("alen"), 1n], [sym("=="), [sym("or"), sym("c0"), 32n], 116n]],
                          [sym("progn"), [sym("set!"), sym("item"), [sym("true")]], [sym("set!"), sym("have_item"), 1n]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), sym("have_item"), 0n],
                            [sym("=="), sym("alen"), 3n],
                            [sym("=="), [sym("or"), sym("c0"), 32n], 110n],
                            [
                              sym("=="),
                              [
                                sym("or"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ap")], 1n]],
                                32n
                              ],
                              105n
                            ],
                            [
                              sym("=="),
                              [
                                sym("or"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ap")], 2n]],
                                32n
                              ],
                              108n
                            ]
                          ],
                          [sym("progn"), [sym("set!"), sym("item"), [null]], [sym("set!"), sym("have_item"), 1n]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), sym("have_item"), 0n],
                            [sym("=="), sym("alen"), 1n],
                            [sym("=="), sym("c0"), 46n]
                          ],
                          [
                            sym("progn"),
                            [sym("set!"), sym("item"), sym("sym_dot")],
                            [sym("set!"), sym("is_dot"), 1n],
                            [sym("set!"), sym("have_item"), 1n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("have_item"), 0n],
                          [
                            sym("let"),
                            [[sym("ni"), sym("i64"), 0n], [sym("neg"), sym("i64"), 0n], [sym("is_int"), sym("i64"), 1n]],
                            [
                              sym("if"),
                              [sym("=="), sym("c0"), 45n],
                              [
                                sym("if"),
                                [sym("<="), sym("alen"), 1n],
                                [sym("set!"), sym("is_int"), 0n],
                                [sym("progn"), [sym("set!"), sym("neg"), 1n], [sym("set!"), sym("ni"), 1n]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("is_int"), 0n],
                              [
                                sym("let"),
                                [[sym("acc"), sym("i64"), 0n]],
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
                                          48n
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]],
                                      [sym("progn"), [sym("set!"), sym("is_int"), 0n], [sym("break")]]
                                    ],
                                    [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], sym("d")]],
                                    [sym("set!"), sym("ni"), [sym("+"), sym("ni"), 1n]]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), sym("is_int"), 0n],
                                  [
                                    sym("if"),
                                    [sym("<="), sym("alen"), 18n],
                                    [
                                      sym("progn"),
                                      [sym("if"), [sym("!="), sym("neg"), 0n], [sym("set!"), sym("acc"), [sym("-"), 0n, sym("acc")]]],
                                      [sym("set!"), sym("item"), [sym("fix-word"), [sym("shl"), sym("acc"), 3n]]],
                                      [sym("set!"), sym("have_item"), 1n]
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
                                            [sym("fix-word"), [sym("shl"), sym("beg"), 3n]],
                                            [sym("fix-word"), [sym("shl"), sym("j"), 3n]]
                                          ]
                                        ]
                                      ],
                                      [sym("set!"), sym("item"), [sym("call"), "rt_b_string_to_number", sym("sub")]],
                                      [sym("set!"), sym("have_item"), 1n]
                                    ]
                                  ]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("=="), sym("have_item"), 0n],
                                [
                                  sym("or"),
                                  [sym("u<="), [sym("-"), sym("c0"), 48n], 9n],
                                  [sym("=="), sym("c0"), 45n],
                                  [sym("=="), sym("c0"), 43n],
                                  [sym("=="), sym("c0"), 46n]
                                ],
                                [sym("!="), [sym("call"), "rt_w1s_pl_is_fl", sym("ap"), sym("alen")], 0n]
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
                                      [sym("fix-word"), [sym("shl"), sym("beg"), 3n]],
                                      [sym("fix-word"), [sym("shl"), sym("j"), 3n]]
                                    ]
                                  ]
                                ],
                                [sym("set!"), sym("item"), [sym("call-rt"), "rt_b_f64", sym("sub")]],
                                [sym("set!"), sym("have_item"), 1n]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("have_item"), 0n],
                              [
                                sym("progn"),
                                [
                                  sym("if"),
                                  [sym("<="), sym("alen"), 512n],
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
                                          [sym("fix-word"), [sym("shl"), sym("beg"), 3n]],
                                          [sym("fix-word"), [sym("shl"), sym("j"), 3n]]
                                        ]
                                      ]
                                    ],
                                    [sym("set!"), sym("item"), [sym("call"), "rt_b_string_to_symbol", sym("sub")]]
                                  ]
                                ],
                                [sym("set!"), sym("have_item"), 1n]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("val->i64"), sym("cur_q")], 7n],
                    [
                      sym("let"),
                      [[sym("qc"), sym("val"), sym("cur_q")]],
                      [sym("set!"), sym("is_dot"), 0n],
                      [
                        sym("while"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("qc")], 7n], 1n],
                        [
                          sym("let"),
                          [
                            [sym("qhead"), sym("val"), [sym("call"), "rt_b_car", sym("qc")]],
                            [sym("wrap"), sym("val"), [sym("call"), "rt_b_cons", sym("item"), [null]]]
                          ],
                          [sym("set!"), sym("item"), [sym("call"), "rt_b_cons", sym("qhead"), sym("wrap")]],
                          [sym("set!"), sym("qc"), [sym("call"), "rt_b_cdr", sym("qc")]]
                        ]
                      ],
                      [sym("set!"), sym("cur_q"), [null]]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("b8"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("cur_k"), 4n], 0n], 8n, 0n]],
                      [
                        sym("b4"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("is_dot"), 0n], [sym("!="), [sym("and"), sym("cur_k"), 64n], 0n]],
                          4n,
                          0n
                        ]
                      ]
                    ],
                    [sym("set!"), sym("cur_k"), [sym("or"), [sym("and"), sym("cur_k"), 67n], sym("b8"), sym("b4"), 64n]]
                  ],
                  [sym("set!"), sym("cur_items"), [sym("call"), "rt_b_cons", sym("item"), sym("cur_items")]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("!="), sym("depth"), 0n], [sym("!="), [sym("val->i64"), sym("cur_q")], 7n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_pl_err", [sym("data"), "rt_d_w1s_pl_uncl"]],
              [sym("ret"), [null]]
            ]
          ],
          [sym("tailcall"), "rt_fbip_reverse", sym("cur_items")]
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
      [sym("tailcall"), "rt_w1s_parse_lisp_core", sym("s"), 1n]
    ],
    [
      sym("routine"),
      "rt_parse_lisp",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1s_parse_lisp_core", sym("s"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_spaces",
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("let"),
        [[sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]]],
        [
          sym("memset"),
          [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]],
          32n,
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
        [[sym("cur"), sym("i64"), [sym("val->i64"), sym("v")]], [sym("n"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
          [
            sym("set!"),
            sym("cur"),
            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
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
          [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
          [
            sym("set!"),
            sym("cur"),
            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
          ]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("cur"), 7n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_cli_args_list",
      [[sym("forms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("=="), [sym("val->i64"), sym("forms")], 7n], [sym("ret"), [null]]],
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
            [sym("!="), [sym("val->i64"), sym("rest")], 7n],
            [sym("=="), [sym("call"), "rt_w1s_proper_list_p", sym("args")], 0n]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_cli_args"]],
            [sym("ret"), [null]]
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
          [sym("=="), [sym("and"), [sym("val->i64"), sym("r")], 7n], 1n],
          [
            sym("let*"),
            [
              [sym("itm"), sym("val"), [sym("call"), "rt_b_car", sym("r")]],
              [
                sym("job_val"),
                sym("val"),
                [sym("call"), "rt_b_cons", sym("itm"), [sym("fix-word"), [sym("shl"), sym("ind"), 3n]]]
              ],
              [sym("job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 8n], sym("job_val")]],
              [sym("sep_val"), sym("val"), [sym("call"), "rt_b_cons", sym("sep"), [sym("i64->val"), 0n]]],
              [sym("sep_job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 0n], sym("sep_val")]]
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
        [[sym("acc"), sym("val"), [null]], [sym("cur"), sym("val"), sym("xs")]],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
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
              [sym("=="), [sym("and"), [sym("val->i64"), sym("nxt")], 7n], 1n],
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
          [sym("init_pair"), sym("val"), [sym("call"), "rt_b_cons", sym("form"), [sym("i64->val"), 0n]]],
          [sym("init_job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 8n], sym("init_pair")]],
          [sym("stk"), sym("val"), [sym("call"), "rt_b_cons", sym("init_job"), [null]]],
          [sym("out"), sym("val"), [null]]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("stk")], 7n], 1n],
          [sym("call-void"), "rt_w1s_sb_tick"],
          [
            sym("let*"),
            [
              [sym("top"), sym("val"), [sym("call"), "rt_b_car", sym("stk")]],
              [sym("rem"), sym("val"), [sym("call"), "rt_b_cdr", sym("stk")]],
              [sym("tag"), sym("i64"), [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_car", sym("top")]], 3n]],
              [sym("payload"), sym("val"), [sym("call"), "rt_b_cdr", sym("top")]],
              [sym("v"), sym("val"), [sym("call"), "rt_b_car", sym("payload")]],
              [
                sym("ind"),
                sym("i64"),
                [sym("sar"), [sym("val->i64"), [sym("call"), "rt_b_cdr", sym("payload")]], 3n]
              ]
            ],
            [sym("set!"), sym("stk"), sym("rem")],
            [
              sym("if"),
              [sym("=="), sym("tag"), 0n],
              [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("v"), sym("out")]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7n], 1n],
                  [sym("=="), [sym("call"), "rt_w1s_proper_list_p", sym("v")], 0n]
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
                    [sym("handled"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_defun")]],
                      [sym(">="), sym("n"), 4n]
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
                            [sym("=="), [sym("val->i64"), sym("ps")], 7n],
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
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("flat")], 2n]], 8n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("flen"), sym("ind")], 88n],
                        [sym("set!"), sym("out"), [sym("call"), "rt_b_cons", sym("flat"), sym("out")]],
                        [
                          sym("let*"),
                          [
                            [sym("nind"), sym("i64"), [sym("+"), sym("ind"), 2n]],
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
                                [sym("i64->val"), 0n],
                                [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], [sym("i64->val"), 0n]]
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
                      [sym("set!"), sym("handled"), 1n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("handled"), 0n],
                    [
                      sym("let*"),
                      [
                        [sym("flat"), sym("val"), [sym("call-rt"), "rt_b_format_sexp", sym("v")]],
                        [
                          sym("flen"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("flat")], 2n]], 8n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("flen"), sym("ind")], 88n],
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
                                [sym("i64->val"), 0n],
                                [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], [sym("i64->val"), 0n]]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_let")]],
                              [sym(">="), sym("n"), 3n],
                              [sym("=="), [sym("and"), [sym("val->i64"), [sym("call"), "rt_b_cadr", sym("v")]], 7n], 1n]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("bnds"), sym("val"), [sym("call"), "rt_b_cadr", sym("v")]],
                                [sym("body"), sym("val"), [sym("call"), "rt_b_cddr", sym("v")]],
                                [sym("bindind"), sym("i64"), [sym("+"), sym("ind"), 6n]],
                                [sym("bodyind"), sym("i64"), [sym("+"), sym("ind"), 2n]],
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
                                    [sym("fix-word"), [sym("shl"), sym("bindind"), 3n]]
                                  ]
                                ],
                                [sym("b0_job"), sym("val"), [sym("call"), "rt_b_cons", [sym("i64->val"), 8n], sym("b0")]]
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
                              [sym("set!"), sym("handled"), 1n]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), sym("handled"), 0n],
                              [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_if")]],
                              [sym("or"), [sym("=="), sym("n"), 3n], [sym("=="), sym("n"), 4n]]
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
                                    [sym("call"), "rt_w1s_spaces", [sym("+"), sym("ind"), 2n]]
                                  ]
                                ],
                                [sym("s1"), sym("val"), [sym("call"), "rt_b_cons", sym("rp_job"), sym("stk")]],
                                [sym("s2"), sym("val"), sym("s1")]
                              ],
                              [
                                sym("if"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("r3")], 7n], 1n],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("alt_job"),
                                      sym("val"),
                                      [
                                        sym("call"),
                                        "rt_b_cons",
                                        [sym("i64->val"), 8n],
                                        [
                                          sym("call"),
                                          "rt_b_cons",
                                          [sym("call"), "rt_b_car", sym("r3")],
                                          [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 2n], 3n]]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("pad_job"),
                                      sym("val"),
                                      [
                                        sym("call"),
                                        "rt_b_cons",
                                        [sym("i64->val"), 0n],
                                        [sym("call"), "rt_b_cons", sym("pad"), [sym("i64->val"), 0n]]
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
                                      [sym("i64->val"), 8n],
                                      [
                                        sym("call"),
                                        "rt_b_cons",
                                        sym("thn"),
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 2n], 3n]]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("pad_job"),
                                    sym("val"),
                                    [
                                      sym("call"),
                                      "rt_b_cons",
                                      [sym("i64->val"), 0n],
                                      [sym("call"), "rt_b_cons", sym("pad"), [sym("i64->val"), 0n]]
                                    ]
                                  ],
                                  [
                                    sym("tst_job"),
                                    sym("val"),
                                    [
                                      sym("call"),
                                      "rt_b_cons",
                                      [sym("i64->val"), 8n],
                                      [
                                        sym("call"),
                                        "rt_b_cons",
                                        sym("tst"),
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 4n], 3n]]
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
                                [sym("set!"), sym("handled"), 1n]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), sym("handled"), 0n],
                              [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_while")]],
                              [sym(">="), sym("n"), 3n]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("wcond"), sym("val"), [sym("call"), "rt_b_cadr", sym("v")]],
                                [sym("body"), sym("val"), [sym("call"), "rt_b_cddr", sym("v")]],
                                [sym("nind"), sym("i64"), [sym("+"), sym("ind"), 2n]],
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
                                    [sym("i64->val"), 8n],
                                    [
                                      sym("call"),
                                      "rt_b_cons",
                                      sym("wcond"),
                                      [sym("fix-word"), [sym("shl"), [sym("+"), sym("ind"), 7n], 3n]]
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
                              [sym("set!"), sym("handled"), 1n]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("handled"), 0n],
                            [
                              sym("let"),
                              [[sym("is_blk"), sym("i64"), 0n]],
                              [
                                sym("if"),
                                [
                                  sym("or"),
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_list")]],
                                    [sym(">="), sym("n"), 4n]
                                  ],
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_catch")]],
                                    [sym(">="), sym("n"), 2n]
                                  ],
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_progn")]],
                                    [sym(">="), sym("n"), 2n]
                                  ],
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_and")]],
                                    [sym(">="), sym("n"), 3n]
                                  ],
                                  [
                                    sym("and"),
                                    [sym("=="), [sym("val->i64"), sym("hd")], [sym("val->i64"), sym("k_or")]],
                                    [sym(">="), sym("n"), 3n]
                                  ]
                                ],
                                [sym("set!"), sym("is_blk"), 1n]
                              ],
                              [
                                sym("if"),
                                [sym("!="), sym("is_blk"), 0n],
                                [
                                  sym("let*"),
                                  [
                                    [sym("nind"), sym("i64"), [sym("+"), sym("ind"), 2n]],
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
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("let"),
          [[sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("slim"), 0n], [sym("u<="), [sym("fp-get")], sym("slim")]],
            [sym("call-void"), "rt_sb_stack_err"]
          ]
        ]
      ],
      [sym("call-void"), "rt_w1s_sb_tick"],
      [
        sym("if"),
        [sym("=="), [sym("val->i64"), sym("forms")], 7n],
        [sym("ret"), [sym("data"), "rt_d_empty"]]
      ],
      [
        sym("let"),
        [[sym("cur"), sym("val"), sym("forms")], [sym("acc"), sym("val"), [null]]],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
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
              [sym("=="), [sym("and"), [sym("val->i64"), sym("nxt")], 7n], 1n],
              [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_w1s_fp_nl2"], sym("acc")]]
            ],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("val->i64"), sym("cur")], 7n],
          [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
        ],
        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_w1s_fp_nl"], sym("acc")]],
        [sym("tailcall"), "rt_w1s_str_join_rev", sym("acc")]
      ]
    ]
  ];
}

/**
 * Returns Wave 1 System CLI entry helpers for loading file/source arguments and emitting
 * formatted S-exp, raw string, binary ELF, or hex-decoded ELF outputs.
 */
export function xaAirRtW1sCliRoutines(): unknown {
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
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("content")], 2n]], 8n]
          ],
          [sym("pos"), sym("i64"), 0n],
          [sym("acc"), sym("val"), [null]]
        ],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("slen")],
          [
            sym("let*"),
            [
              [sym("base"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("content")], 2n], 16n]],
              [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("base")]],
              [sym("eol"), sym("i64"), sym("pos")]
            ],
            [
              sym("while"),
              [
                sym("and"),
                [sym("<"), sym("eol"), sym("slen")],
                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), sym("eol")]], 10n]
              ],
              [sym("set!"), sym("eol"), [sym("+"), sym("eol"), 1n]]
            ],
            [
              sym("let"),
              [[sym("ls"), sym("i64"), sym("pos")], [sym("le"), sym("i64"), sym("eol")]],
              [
                sym("set!"),
                sym("pos"),
                [sym("if"), [sym("<"), sym("eol"), sym("slen")], [sym("+"), sym("eol"), 1n], sym("eol")]
              ],
              [
                sym("while"),
                [sym("<"), sym("ls"), sym("le")],
                [
                  sym("let"),
                  [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), sym("ls")]]]],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("c"), 32n], [sym("=="), sym("c"), 9n], [sym("=="), sym("c"), 13n]],
                    [sym("set!"), sym("ls"), [sym("+"), sym("ls"), 1n]],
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
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), [sym("-"), sym("le"), 1n]]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("c"), 32n], [sym("=="), sym("c"), 9n], [sym("=="), sym("c"), 13n]],
                    [sym("set!"), sym("le"), [sym("-"), sym("le"), 1n]],
                    [sym("break")]
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("<"), sym("ls"), sym("le")],
                  [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), sym("ls")]], 35n]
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
                        [sym("fix-word"), [sym("shl"), sym("ls"), 3n]],
                        [sym("fix-word"), [sym("shl"), sym("le"), 3n]]
                      ]
                    ],
                    [sym("fsrc"), sym("val"), [sym("call"), "rt_b_read_file", sym("fname")]],
                    [sym("forms"), sym("val"), [sym("call"), "rt_parse_lisp", sym("fsrc")]]
                  ],
                  [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("forms")], 7n], 1n],
                    [
                      sym("let*"),
                      [
                        [sym("pobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("forms")], 1n]],
                        [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pobj")], 8n]],
                        [sym("tl"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("pobj")], 16n]]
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
      [sym("if"), [sym("=="), sym("cstr"), 0n], [sym("ret"), 0n]],
      [
        sym("let*"),
        [
          [sym("sobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sobj")], 8n]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sobj"), 16n]]],
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cstr")]],
          [sym("i"), sym("i64"), 0n]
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
              [sym("ret"), 0n]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("cp"), sym("slen")]], 0n],
          [sym("ret"), 1n],
          [sym("ret"), 0n]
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
      [sym("if"), [sym("=="), sym("val_cstr"), 0n], [sym("ret"), 0n]],
      [
        sym("let"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("val_cstr")]],
          [sym("acc"), sym("i64"), 0n],
          [sym("n"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("n")]]]],
            [sym("if"), [sym("=="), sym("c"), 0n], [sym("break")]],
            [sym("if"), [sym("or"), [sym("<"), sym("c"), 48n], [sym(">"), sym("c"), 57n]], [sym("ret"), 0n]],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
            [sym("if"), [sym(">"), sym("n"), 18n], [sym("ret"), 0n]],
            [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], [sym("-"), sym("c"), 48n]]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("n"), 0n], [sym("u>"), sym("acc"), sym("max_v")]],
          [sym("ret"), 0n],
          [sym("ret"), 1n]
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
      [sym("if"), [sym("=="), sym("val_cstr"), 0n], [sym("ret"), 0n]],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("val_cstr")]], [sym("i"), sym("i64"), 0n]],
        [
          sym("let"),
          [[sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]]]],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("c0"), 45n], [sym("=="), sym("c0"), 43n]],
            [sym("set!"), sym("i"), 1n]
          ]
        ],
        [
          sym("let"),
          [[sym("start"), sym("i64"), sym("i")]],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let"),
              [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), sym("i")]]]],
              [sym("if"), [sym("=="), sym("c"), 0n], [sym("break")]],
              [sym("if"), [sym("or"), [sym("<"), sym("c"), 48n], [sym(">"), sym("c"), 57n]], [sym("ret"), 0n]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("if"), [sym(">"), sym("i"), sym("start")], [sym("ret"), 1n], [sym("ret"), 0n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_cli_vcf_die_missing",
      [[sym("flag_cstr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_err"]],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_miss"]],
      [sym("call-void"), "rt_prof_write_cstr_raw", 2n, sym("flag_cstr")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_miss2"]],
      [sym("sys-void"), sym("exit_group"), 2n],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_cli_vcf_die_invalid",
      [[sym("flag_cstr"), sym("i64")], [sym("val_cstr"), sym("i64")], [sym("detail"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_err"]],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_inv"]],
      [sym("call-void"), "rt_prof_write_cstr_raw", 2n, sym("val_cstr")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_inv2"]],
      [sym("call-void"), "rt_prof_write_cstr_raw", 2n, sym("flag_cstr")],
      [sym("call-void"), "rt_write_cstr", 2n, sym("detail")],
      [sym("sys-void"), sym("exit_group"), 2n],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_cli_vcf_die_unknown",
      [[sym("flag_cstr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_err"]],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_unk"]],
      [sym("call-void"), "rt_prof_write_cstr_raw", 2n, sym("flag_cstr")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_vcf_unk2"]],
      [sym("sys-void"), sym("exit_group"), 2n],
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
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_call"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_arg"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_args"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_filearg"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_filearg2"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_alnfile"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_alnman"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_out"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_outelf"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_outhex"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_jitaln"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_rinit"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_rstep"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_rreply"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_tsep"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_sfile"]], 0n],
        [sym("ret"), 1n]
      ],
      [sym("ret"), 0n]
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
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_raw"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_fmtp"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_gcst"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_prof"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_profj"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_sbw"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_compd"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_notc"]], 0n],
        [sym("ret"), 1n]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_strict"]],
          0n
        ],
        [sym("ret"), 1n]
      ],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_cli_validate_flags",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("argc"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0n]
          ],
          [
            sym("argv"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0n]
          ],
          [sym("i"), sym("i64"), 1n]
        ],
        [sym("if"), [sym("=="), sym("argv"), 0n], [sym("ret")]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("let"),
            [
              [
                sym("arg"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8n, 0n]
              ]
            ],
            [sym("if"), [sym("=="), sym("arg"), 0n], [sym("break")]],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_dd"]], 0n],
              [sym("ret")]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_gcsz"]], 0n],
                [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_gcth"]], 0n]
              ],
              [
                sym("progn"),
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [
                  sym("if"),
                  [sym(">="), sym("i"), sym("argc")],
                  [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                ],
                [
                  sym("let"),
                  [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8n, 0n]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_cli_validate_u64", sym("v"), 4294967296n], 0n],
                    [
                      sym("call-void"),
                      "rt_cli_vcf_die_invalid",
                      sym("arg"),
                      sym("v"),
                      [sym("data"), "rt_d_w1s_vcf_invgc"]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_s"]], 0n],
              [
                sym("progn"),
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [
                  sym("if"),
                  [sym(">="), sym("i"), sym("argc")],
                  [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                ],
                [
                  sym("let"),
                  [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8n, 0n]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_cli_validate_u64", sym("v"), 1099511627776n], 0n],
                    [
                      sym("call-void"),
                      "rt_cli_vcf_die_invalid",
                      sym("arg"),
                      sym("v"),
                      [sym("data"), "rt_d_w1s_vcf_invs"]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_bench"]], 0n],
              [
                sym("progn"),
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [
                  sym("if"),
                  [sym(">="), sym("i"), sym("argc")],
                  [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                ],
                [
                  sym("let"),
                  [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8n, 0n]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_cli_validate_u64", sym("v"), 4294967295n], 0n],
                    [
                      sym("call-void"),
                      "rt_cli_vcf_die_invalid",
                      sym("arg"),
                      sym("v"),
                      [sym("data"), "rt_d_w1s_vcf_invb"]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("call"), "rt_cli_cstr_eq_str", sym("arg"), [sym("data"), "rt_d_w1s_fl_intarg"]],
                0n
              ],
              [
                sym("progn"),
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [
                  sym("if"),
                  [sym(">="), sym("i"), sym("argc")],
                  [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                ],
                [
                  sym("let"),
                  [[sym("v"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("argv")], sym("i"), 8n, 0n]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_cli_validate_int", sym("v")], 0n],
                    [
                      sym("call-void"),
                      "rt_cli_vcf_die_invalid",
                      sym("arg"),
                      sym("v"),
                      [sym("data"), "rt_d_w1s_vcf_invint"]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_cli_is_val_flag", sym("arg")], 0n],
              [
                sym("progn"),
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [
                  sym("if"),
                  [sym(">="), sym("i"), sym("argc")],
                  [sym("call-void"), "rt_cli_vcf_die_missing", sym("arg")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_cli_is_bool_flag", sym("arg")], 0n],
              [sym("progn"), [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]], [sym("continue")]]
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
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [sym("ca"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pa"), sym("i")]]],
              [sym("cb"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pb"), sym("i")]]]
            ],
            [sym("if"), [sym("!="), sym("ca"), sym("cb")], [sym("ret"), 0n]],
            [sym("if"), [sym("=="), sym("ca"), 0n], [sym("ret"), 1n]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), 0n]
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
          [sym("n"), sym("i64"), 0n],
          [sym("got"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [sym("pos"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0n]],
              [sym("end_i"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
              [sym("ch"), sym("i64"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), sym("pos"), sym("end_i")],
              [
                sym("progn"),
                [sym("set!"), sym("ch"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ip"), sym("pos")]]],
                [sym("store"), sym("i64"), sym("sp"), 0n, [sym("+"), sym("pos"), 1n]]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("in_buf"), 65536n]]],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [sym("if"), [sym("<="), sym("rc"), 0n], [sym("break")]],
                  [sym("store"), sym("i64"), sym("sp"), 8n, sym("rc")],
                  [sym("set!"), sym("ch"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ip"), 0n]]],
                  [sym("store"), sym("i64"), sym("sp"), 0n, 1n],
                  [sym("break")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("ch"), 0n],
              [sym("if"), [sym("=="), sym("got"), 0n], [sym("ret"), -1n], [sym("break")]]
            ],
            [sym("set!"), sym("got"), 1n],
            [sym("if"), [sym("=="), sym("ch"), 10n], [sym("break")]],
            [
              sym("if"),
              [sym("<"), sym("n"), 65534n],
              [
                sym("progn"),
                [sym("store"), sym("i8"), sym("lp"), sym("n"), [sym("trunc"), sym("i8"), sym("ch")]],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">"), sym("n"), 0n],
            [
              sym("=="),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), [sym("-"), sym("n"), 1n]]],
              13n
            ]
          ],
          [sym("set!"), sym("n"), [sym("-"), sym("n"), 1n]]
        ],
        [sym("store"), sym("i8"), sym("lp"), sym("n"), [sym("trunc"), sym("i8"), 0n]],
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
      null,
      [
        sym("let"),
        [[sym("etab"), sym("i64"), [sym("sym-addr"), "xa_exports_table"]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("init_cstr"), 0n], [sym("=="), sym("step_cstr"), 0n]],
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
                [sym("!="), sym("reply_cstr"), 0n],
                [sym("call"), "rt_find_export", sym("etab"), sym("reply_cstr")],
                [null]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("val->i64"), sym("init_clo")], 0n],
              [sym("=="), [sym("val->i64"), sym("step_clo")], 0n],
              [
                sym("and"),
                [sym("!="), sym("reply_cstr"), 0n],
                [sym("=="), [sym("val->i64"), sym("reply_clo")], 0n]
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_bad_call"]], [sym("ret")]]
          ],
          [
            sym("let*"),
            [
              [sym("state"), sym("val"), [sym("call"), "rt_apply_list", sym("init_clo"), [null]]],
              [sym("fd"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("!="), sym("sfile_cstr"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("fd"), [sym("sys"), sym("openat"), -100n, sym("sfile_cstr"), 0n, 0n]],
                [
                  sym("if"),
                  [sym("<"), sym("fd"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret")]]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("line_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]],
                [sym("turn_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 1048576n, 0n]],
                [sym("in_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]],
                [sym("rb_st_addr"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                [sym("turn_num"), sym("i64"), 0n],
                [sym("eof_flag"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("<="), sym("line_buf"), 0n],
                  [sym("<="), sym("turn_buf"), 0n],
                  [sym("<="), sym("in_buf"), 0n]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym(">"), sym("line_buf"), 0n],
                    [sym("sys-void"), sym("munmap"), sym("line_buf"), 65536n]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("turn_buf"), 0n],
                    [sym("sys-void"), sym("munmap"), sym("turn_buf"), 1048576n]
                  ],
                  [sym("if"), [sym(">"), sym("in_buf"), 0n], [sym("sys-void"), sym("munmap"), sym("in_buf"), 65536n]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sfile_cstr"), 0n], [sym(">="), sym("fd"), 0n]],
                    [sym("sys-void"), sym("close"), sym("fd")]
                  ],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret")]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rb_st_addr")], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rb_st_addr")], 8n, 0n],
              [
                sym("while"),
                [sym("=="), sym("eof_flag"), 0n],
                [
                  sym("let"),
                  [[sym("tlen"), sym("i64"), 0n]],
                  [
                    sym("if"),
                    [sym("!="), sym("tsep_cstr"), 0n],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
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
                          [sym("<"), sym("rlen"), 0n],
                          [sym("progn"), [sym("set!"), sym("eof_flag"), 1n], [sym("break")]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("call"), "rt_cli_repl_cstr_eq", sym("line_buf"), sym("tsep_cstr")], 0n],
                          [sym("break")]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("tlen"), 0n],
                          [
                            sym("if"),
                            [sym("<"), sym("tlen"), 1048570n],
                            [
                              sym("progn"),
                              [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), sym("turn_buf")],
                                sym("tlen"),
                                [sym("trunc"), sym("i8"), 10n]
                              ],
                              [sym("set!"), sym("tlen"), [sym("+"), sym("tlen"), 1n]]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym(">"), sym("rlen"), 0n],
                            [sym("<"), [sym("+"), sym("tlen"), sym("rlen")], 1048570n]
                          ],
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
                      [sym("if"), [sym("<"), sym("rlen"), 0n], [sym("break")]],
                      [
                        sym("if"),
                        [sym(">"), sym("rlen"), 0n],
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
                    [sym("and"), [sym("!="), sym("eof_flag"), 0n], [sym("=="), sym("tlen"), 0n]],
                    [sym("break")]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("turn_buf")]],
                      [sym("s"), sym("i64"), 0n],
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
                            [sym("=="), sym("c"), 32n],
                            [sym("=="), sym("c"), 9n],
                            [sym("=="), sym("c"), 10n],
                            [sym("=="), sym("c"), 13n]
                          ],
                          [sym("set!"), sym("s"), [sym("+"), sym("s"), 1n]],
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
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("-"), sym("e"), 1n]]]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), sym("c"), 32n],
                            [sym("=="), sym("c"), 9n],
                            [sym("=="), sym("c"), 10n],
                            [sym("=="), sym("c"), 13n]
                          ],
                          [sym("set!"), sym("e"), [sym("-"), sym("e"), 1n]],
                          [sym("break")]
                        ]
                      ]
                    ],
                    [sym("if"), [sym(">="), sym("s"), sym("e")], [sym("continue")]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("tsep_cstr"), 0n],
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), sym("s")]], 35n]
                      ],
                      [sym("continue")]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("-"), sym("e"), sym("s")], 4n],
                      [
                        sym("let"),
                        [
                          [
                            sym("c0"),
                            sym("i64"),
                            [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), sym("s")]], 32n]
                          ],
                          [
                            sym("c1"),
                            sym("i64"),
                            [
                              sym("or"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("+"), sym("s"), 1n]]],
                              32n
                            ]
                          ],
                          [
                            sym("c2"),
                            sym("i64"),
                            [
                              sym("or"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("+"), sym("s"), 2n]]],
                              32n
                            ]
                          ],
                          [
                            sym("c3"),
                            sym("i64"),
                            [
                              sym("or"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("tp"), [sym("+"), sym("s"), 3n]]],
                              32n
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("=="), sym("c2"), 105n],
                            [sym("=="), sym("c3"), 116n],
                            [
                              sym("or"),
                              [sym("and"), [sym("=="), sym("c0"), 113n], [sym("=="), sym("c1"), 117n]],
                              [sym("and"), [sym("=="), sym("c0"), 101n], [sym("=="), sym("c1"), 120n]]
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
                        [sym("a1"), sym("val"), [sym("call"), "rt_b_cons", sym("state"), [null]]],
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
                              [sym("!="), sym("reply_cstr"), 0n],
                              [sym("call"), "rt_apply_list", sym("reply_clo"), [sym("call"), "rt_b_cons", sym("state"), [null]]],
                              sym("state")
                            ]
                          ],
                          [
                            sym("outs"),
                            sym("val"),
                            [
                              sym("if"),
                              [sym("=="), [sym("and"), [sym("val->i64"), sym("outv")], 7n], 2n],
                              sym("outv"),
                              [sym("call"), "rt_b_format_sexp", sym("outv")]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("turn_num"), [sym("+"), sym("turn_num"), 1n]],
                        [
                          sym("if"),
                          [sym("!="), sym("raw_flag"), 0n],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_write_cstr", 1n, sym("outs")],
                            [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_nl"]]
                          ],
                          [
                            sym("progn"),
                            [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_w1s_turn_h1"]],
                            [sym("call-void"), "rt_prof_write_u64", 1n, sym("turn_num")],
                            [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_w1s_turn_h2"]],
                            [sym("call-void"), "rt_write_cstr", 1n, sym("outs")],
                            [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_w1s_turn_e1"]],
                            [sym("call-void"), "rt_prof_write_u64", 1n, sym("turn_num")],
                            [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_w1s_turn_h2"]]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("sys-void"), sym("munmap"), sym("line_buf"), 65536n],
              [sym("sys-void"), sym("munmap"), sym("turn_buf"), 1048576n],
              [sym("sys-void"), sym("munmap"), sym("in_buf"), 65536n],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("sfile_cstr"), 0n], [sym(">="), sym("fd"), 0n]],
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
      null,
      sym("->"),
      null,
      [
        sym("let*"),
        [
          [sym("etab"), sym("i64"), [sym("sym-addr"), "xa_exports_table"]],
          [
            sym("pfx_clo"),
            sym("val"),
            [
              sym("call"),
              "rt_find_export",
              sym("etab"),
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w1s_dmn_pfx"]], 2n], 16n]
            ]
          ],
          [
            sym("comp_clo"),
            sym("val"),
            [
              sym("call"),
              "rt_find_export",
              sym("etab"),
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w1s_dmn_comp"]], 2n], 16n]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("val->i64"), sym("pfx_clo")], 0n],
            [sym("=="), [sym("val->i64"), sym("comp_clo")], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_bad_call"]], [sym("ret")]]
        ],
        [
          sym("let"),
          [[sym("pfx"), sym("val"), [sym("call"), "rt_apply_list", sym("pfx_clo"), [null]]]],
          [sym("call-void"), "rt_w1s_helper_reap", 100n],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let"),
              [[sym("line"), sym("val"), [sym("call"), "rt_b_read_line"]]],
              [sym("call-void"), "rt_w1s_helper_reap", 0n],
              [sym("if"), [sym("=="), [sym("val->i64"), sym("line")], 7n], [sym("break")]],
              [
                sym("let*"),
                [
                  [sym("lobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("line")], 2n]],
                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lobj")], 8n]]
                ],
                [sym("if"), [sym("<="), sym("slen"), 0n], [sym("continue")]],
                [
                  sym("let*"),
                  [
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("lobj"), 16n]]],
                    [sym("b0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), 0n]]]
                  ],
                  [sym("if"), [sym("=="), sym("b0"), 113n], [sym("break")]],
                  [
                    sym("let"),
                    [
                      [sym("is_man"), sym("i64"), [sym("if"), [sym("=="), sym("b0"), 109n], 1n, 0n]],
                      [sym("p1"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("p1"), sym("slen")],
                      [
                        sym("let"),
                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), sym("p1")]]]],
                        [sym("if"), [sym("or"), [sym("=="), sym("c"), 9n], [sym("=="), sym("c"), 32n]], [sym("break")]],
                        [sym("set!"), sym("p1"), [sym("+"), sym("p1"), 1n]]
                      ]
                    ],
                    [sym("if"), [sym(">="), sym("p1"), sym("slen")], [sym("continue")]],
                    [
                      sym("let"),
                      [[sym("p2"), sym("i64"), [sym("+"), sym("p1"), 1n]]],
                      [
                        sym("while"),
                        [sym("<"), sym("p2"), sym("slen")],
                        [
                          sym("let"),
                          [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("lp"), sym("p2")]]]],
                          [sym("if"), [sym("or"), [sym("=="), sym("c"), 9n], [sym("=="), sym("c"), 32n]], [sym("break")]],
                          [sym("set!"), sym("p2"), [sym("+"), sym("p2"), 1n]]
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
                              [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), 1n], 3n]],
                              [sym("fix-word"), [sym("shl"), sym("p2"), 3n]]
                            ]
                          ],
                          [
                            sym("out_path"),
                            sym("val"),
                            [
                              sym("call"),
                              "rt_b_substring",
                              sym("line"),
                              [sym("fix-word"), [sym("shl"), [sym("+"), sym("p2"), 1n], 3n]],
                              [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]
                            ]
                          ],
                          [
                            sym("forms"),
                            sym("val"),
                            [
                              sym("if"),
                              [sym("!="), sym("is_man"), 0n],
                              [sym("call"), "rt_cli_aln_manifest_val", sym("src_path")],
                              [sym("call"), "rt_parse_lisp", [sym("call"), "rt_b_read_file", sym("src_path")]]
                            ]
                          ],
                          [sym("a1"), sym("val"), [sym("call"), "rt_b_cons", sym("pfx"), [null]]],
                          [sym("a2"), sym("val"), [sym("call"), "rt_b_cons", sym("forms"), sym("a1")]],
                          [sym("packed"), sym("val"), [sym("call"), "rt_apply_list", sym("comp_clo"), sym("a2")]],
                          [sym("_w"), sym("val"), [sym("call"), "rt_b_write_elf_raw", sym("out_path"), sym("packed")]]
                        ],
                        [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_w1s_ok_pfx"]],
                        [sym("call-void"), "rt_write_cstr", 1n, sym("out_path")],
                        [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_nl"]]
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
      null,
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("hex_str")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret")]]
      ],
      [
        sym("let*"),
        [
          [sym("ho0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hex_str")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho0")], 8n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("slen"), 1n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret")]]
        ],
        [
          sym("let*"),
          [
            [sym("nbytes"), sym("i64"), [sym("shr"), sym("slen"), 1n]],
            [sym("raw"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("nbytes"), 0n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("nbytes"), 0n],
            [
              sym("let"),
              [
                [
                  sym("hp"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("hex_str")], 2n], 16n]]
                ],
                [
                  sym("dp"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("raw")], 2n], 16n]]
                ],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nbytes")],
                [
                  sym("let*"),
                  [
                    [sym("j"), sym("i64"), [sym("shl"), sym("i"), 1n]],
                    [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), sym("j")]]],
                    [
                      sym("c1"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("hp"), [sym("+"), sym("j"), 1n]]]
                    ],
                    [sym("l0"), sym("i64"), [sym("or"), sym("c0"), 32n]],
                    [sym("l1"), sym("i64"), [sym("or"), sym("c1"), 32n]],
                    [
                      sym("h0"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("and"), [sym(">="), sym("c0"), 48n], [sym("<="), sym("c0"), 57n]],
                        [sym("-"), sym("c0"), 48n],
                        [
                          sym("if"),
                          [sym("and"), [sym(">="), sym("l0"), 97n], [sym("<="), sym("l0"), 102n]],
                          [sym("-"), sym("l0"), 87n],
                          -1n
                        ]
                      ]
                    ],
                    [
                      sym("h1"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("and"), [sym(">="), sym("c1"), 48n], [sym("<="), sym("c1"), 57n]],
                        [sym("-"), sym("c1"), 48n],
                        [
                          sym("if"),
                          [sym("and"), [sym(">="), sym("l1"), 97n], [sym("<="), sym("l1"), 102n]],
                          [sym("-"), sym("l1"), 87n],
                          -1n
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("h0"), 0n], [sym("<"), sym("h1"), 0n]],
                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret")]]
                  ],
                  [
                    sym("store"),
                    sym("i8"),
                    sym("dp"),
                    sym("i"),
                    [sym("trunc"), sym("i8"), [sym("or"), [sym("shl"), sym("h0"), 4n], sym("h1")]]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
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
                  [sym("fix-word"), [sym("shl"), 493n, 3n]]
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
      "rt_w1s_env_flag1",
      [[sym("pfx"), sym("val")], [sym("plen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("envp"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
          ],
          [sym("idx"), sym("i64"), 0n]
        ],
        [sym("if"), [sym("=="), sym("envp"), 0n], [sym("ret"), 0n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [
                sym("ent"),
                sym("i64"),
                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("envp")], sym("idx"), 8n, 0n]
              ]
            ],
            [sym("if"), [sym("=="), sym("ent"), 0n], [sym("break")]],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_cli_env_prefix_eq1", sym("ent"), sym("pfx"), sym("plen")], 0n],
              [sym("ret"), 1n]
            ],
            [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_helper_spawn",
      [[sym("kind"), sym("i64")], [sym("start"), sym("i64")], [sym("end"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("kind"), 1n], [sym("u>="), sym("start"), sym("end")]],
            [sym("ret"), -1n]
          ],
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 131072n, 3n, 34n, -1n, 0n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [sym("ret"), -1n]
            ],
            [
              sym("let*"),
              [
                [sym("stk"), sym("i64"), [sym("and"), [sym("+"), sym("m"), 65535n], -65536n]],
                [sym("tail"), sym("i64"), [sym("-"), [sym("+"), sym("m"), 131072n], [sym("+"), sym("stk"), 65536n]]],
                [sym("sp"), sym("i64"), [sym("+"), sym("stk"), 65464n]]
              ],
              [
                sym("if"),
                [sym("u>"), sym("stk"), sym("m")],
                [sym("sys-void"), sym("munmap"), sym("m"), [sym("-"), sym("stk"), sym("m")]]
              ],
              [
                sym("if"),
                [sym(">"), sym("tail"), 0n],
                [sym("sys-void"), sym("munmap"), [sym("+"), sym("stk"), 65536n], sym("tail")]
              ],
              [sym("impl"), [sym("aarch64"), [sym("set!"), sym("sp"), [sym("+"), sym("stk"), 65472n]]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n, [sym("sys"), sym("getpid")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n, sym("kind")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16n, sym("start")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n, sym("end")],
              [
                sym("let"),
                [[sym("pid"), sym("i64"), [sym("call"), "rt_w1s_helper_fork", sym("sp")]]],
                [sym("if"), [sym("<"), sym("pid"), 0n], [sym("sys-void"), sym("munmap"), sym("stk"), 65536n]],
                [sym("ret"), sym("pid")]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), -1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_helper_fork",
      [[sym("sp"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let"),
            [[sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 256n, sym("sp"), 0n, 0n, 0n]]],
            [sym("if"), [sym("=="), sym("pid"), 0n], [sym("tailcall"), "rt_w1s_helper_main"]],
            [sym("ret"), sym("pid")]
          ]
        ],
        [sym("portable"), [sym("ret"), -1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_helper_reap",
      [[sym("wait_ms"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let"),
            [
              [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
              [sym("n"), sym("i64"), 0n],
              [sym("waited"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
            [sym("store"), sym("i64"), sym("ts"), 8n, 1000000n],
            [
              sym("while"),
              [sym("<"), sym("n"), 64n],
              [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("sys"), sym("wait4"), -1n, 0n, 2147483649n, 0n]]],
                [
                  sym("if"),
                  [sym(">"), sym("rc"), 0n],
                  [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("or"), [sym("!="), sym("rc"), 0n], [sym(">="), sym("waited"), sym("wait_ms")]],
                      [sym("break")]
                    ],
                    [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n],
                    [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1n]]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_helper_exit",
      [[sym("stk"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("impl"),
        [
          sym("static"),
          [sym("sys-void"), sym("munmap"), sym("stk"), 65536n],
          [sym("sys-void"), sym("exit"), 0n],
          [sym("ret"), 0n]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_helper_fault",
      [[sym("sig"), sym("i64")], [sym("info"), sym("i64")], [sym("uc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let"),
            [[sym("pad"), sym("ptr"), [sym("alloca"), 16n]]],
            [sym("store"), sym("i64"), sym("pad"), 0n, sym("sig")],
            [sym("tailcall"), "rt_w1s_helper_exit", [sym("and"), [sym("fp-get")], -65536n]]
          ]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_helper_main",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let"),
            [
              [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
              [sym("sa"), sym("ptr"), [sym("alloca"), 32n]],
              [sym("mb"), sym("i64"), [sym("+"), [sym("fp-get")], 8n]],
              [sym("sig"), sym("i64"), 1n]
            ],
            [sym("impl"), [sym("aarch64"), [sym("set!"), sym("mb"), [sym("+"), [sym("fp-get")], 16n]]]],
            [
              sym("if"),
              [sym("<"), [sym("sys"), sym("close_range"), 0n, 4294967295n, 0n], 0n],
              [
                sym("let"),
                [[sym("fd"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<="), sym("fd"), 1024n],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("set!"), sym("fd"), [sym("+"), sym("fd"), 1n]]
                ]
              ]
            ],
            [sym("store"), sym("i64"), sym("sa"), 0n, 1n],
            [sym("store"), sym("i64"), sym("sa"), 8n, 0n],
            [sym("store"), sym("i64"), sym("sa"), 16n, 0n],
            [sym("store"), sym("i64"), sym("sa"), 24n, 0n],
            [
              sym("while"),
              [sym("<="), sym("sig"), 31n],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("sig"), 7n],
                  [sym("!="), sym("sig"), 9n],
                  [sym("!="), sym("sig"), 11n],
                  [sym("!="), sym("sig"), 19n]
                ],
                [sym("sys-void"), sym("rt_sigaction"), sym("sig"), [sym("ptr->i64"), sym("sa")], 0n, 8n]
              ],
              [sym("set!"), sym("sig"), [sym("+"), sym("sig"), 1n]]
            ],
            [sym("store"), sym("i64"), sym("sa"), 0n, [sym("sym-addr"), "rt_w1s_helper_fault"]],
            [sym("store"), sym("i64"), sym("sa"), 8n, 67108864n],
            [sym("store"), sym("i64"), sym("sa"), 16n, [sym("sym-addr"), "rt_w1s_helper_fault"]],
            [sym("sys-void"), sym("rt_sigaction"), 11n, [sym("ptr->i64"), sym("sa")], 0n, 8n],
            [sym("sys-void"), sym("rt_sigaction"), 7n, [sym("ptr->i64"), sym("sa")], 0n, 8n],
            [
              sym("let"),
              [
                [sym("ppid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mb")], 0n]],
                [sym("kind"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mb")], 8n]],
                [sym("p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mb")], 16n]],
                [sym("end"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mb")], 24n]],
                [sym("n"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("=="), sym("kind"), 1n],
                [
                  sym("while"),
                  [sym("u<"), sym("p"), sym("end")],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n],
                      0n
                    ],
                    [sym("break")]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), [sym("and"), sym("p"), 1048575n], 0n],
                      [sym("!="), [sym("sys"), sym("getppid")], sym("ppid")]
                    ],
                    [sym("break")]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, 0n, 0n],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                  ],
                  [sym("set!"), sym("p"), [sym("+"), sym("p"), 4096n]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("kind"), 2n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
                  [sym("store"), sym("i64"), sym("ts"), 8n, 100000n],
                  [
                    sym("while"),
                    [sym("and"), [sym("<"), sym("n"), 20000n], [sym("=="), [sym("sys"), sym("getppid")], sym("ppid")]],
                    [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                  ],
                  [sym("store"), sym("i64"), sym("ts"), 8n, 2000000n],
                  [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n]
                ]
              ],
              [sym("tailcall"), "rt_w1s_helper_exit", [sym("and"), sym("mb"), -65536n]]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_init_code_span",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("span"),
            sym("i64"),
            [sym("-"), [sym("sym-addr"), "rt_static_roots_start"], [sym("sym-addr"), "xa_init_program"]]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("and"), [sym("u>="), sym("span"), 2097152n], [sym("u<"), sym("span"), 268435456n]],
            sym("span"),
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_prefault_init",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("span"), sym("i64"), [sym("call"), "rt_w1s_init_code_span"]],
          [
            sym("re"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("span"), 0n],
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0n],
              sym("base")
            ],
            [
              sym("!="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
              0n
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_w1s_env_flag1", [sym("data"), "rt_d_w1s_env_noprefault"], 18n], 0n],
          [sym("ret")]
        ],
        [
          sym("let*"),
          [
            [sym("start"), sym("i64"), [sym("+"), sym("base"), 524288n]],
            [
              sym("end0"),
              sym("i64"),
              [
                sym("+"),
                sym("base"),
                [sym("+"), [sym("+"), sym("span"), [sym("shr"), sym("span"), 1n]], sym("sz")]
              ]
            ],
            [sym("end1"), sym("i64"), [sym("if"), [sym("u<"), sym("end0"), sym("re")], sym("end0"), sym("re")]],
            [
              sym("end"),
              sym("i64"),
              [
                sym("if"),
                [sym("u<"), [sym("+"), sym("start"), 67108864n], sym("end1")],
                [sym("+"), sym("start"), 67108864n],
                sym("end1")
              ]
            ]
          ],
          [sym("if"), [sym("u>="), sym("start"), sym("end")], [sym("ret")]],
          [
            sym("let"),
            [[sym("_pid"), sym("i64"), [sym("call"), "rt_w1s_helper_spawn", 1n, sym("start"), sym("end")]]],
            [sym("ret")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_prefault_nursery",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("u<"), [sym("tc-load"), sym("gc-bytes-alloc")], 4194304n],
          [sym("!="), [sym("call"), "rt_w1s_init_code_span"], 0n],
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
            0n
          ],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("!="), [sym("tc-load"), sym("non-main")], 0n]
        ],
        [sym("ret")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_w1s_env_flag1", [sym("data"), "rt_d_w1s_env_noprefault"], 18n], 0n],
        [sym("ret")]
      ],
      [
        sym("let*"),
        [
          [sym("start"), sym("i64"), [sym("+"), [sym("tc-load"), sym("nursery-start")], 262144n]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [
            sym("end"),
            sym("i64"),
            [
              sym("if"),
              [sym("u<"), [sym("+"), sym("start"), 67108864n], sym("ne")],
              [sym("+"), sym("start"), 67108864n],
              sym("ne")
            ]
          ],
          [sym("_pid"), sym("i64"), [sym("call"), "rt_w1s_helper_spawn", 1n, sym("start"), sym("end")]]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_exit_detach",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
            0n
          ],
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("!="), [sym("tc-load"), sym("non-main")], 0n]
        ],
        [sym("ret")]
      ],
      [
        sym("let*"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("cur"), sym("i64"), [sym("hp-get")]],
          [
            sym("used"),
            sym("i64"),
            [
              sym("+"),
              [sym("tc-load"), sym("gc-bytes-alloc")],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("cur"), sym("ns")]],
                [sym("-"), sym("cur"), sym("ns")],
                0n
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("u<"), sym("used"), 4194304n],
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
              0n
            ]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_w1s_env_flag1", [sym("data"), "rt_d_w1s_env_syncexit"], 16n], 0n],
        [sym("ret")]
      ],
      [
        sym("let"),
        [[sym("_pid"), sym("i64"), [sym("call"), "rt_w1s_helper_spawn", 2n, 0n, 0n]]],
        [sym("ret")]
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
      null,
      [
        sym("if"),
        [sym("!="), sym("outelf_cstr"), 0n],
        [
          sym("let*"),
          [
            [sym("path"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("outelf_cstr")]],
            [sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("res")], 7n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 1n],
            [
              sym("let"),
              [[sym("_w"), sym("val"), [sym("call"), "rt_b_write_elf_raw", sym("path"), sym("res")]]],
              [sym("call-void"), "rt_w1s_exit_detach"],
              [sym("ret")]
            ],
            [
              sym("if"),
              [sym("=="), sym("tg"), 2n],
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
                      [sym("fix-word"), [sym("shl"), 493n, 3n]]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_w1s_exit_detach"],
                [sym("ret")]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret")]]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("!="), sym("outelfhex_cstr"), 0n],
        [
          sym("let"),
          [[sym("path"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("outelfhex_cstr")]]],
          [sym("call-void"), "rt_cli_write_elf_hex", sym("path"), sym("res")],
          [sym("call-void"), "rt_w1s_exit_detach"],
          [sym("ret")]
        ]
      ],
      [
        sym("if"),
        [sym("!="), sym("out_cstr"), 0n],
        [
          sym("let*"),
          [
            [sym("path"), sym("val"), [sym("call"), "rt_w1s_str_from_cstr", sym("out_cstr")]],
            [
              sym("s"),
              sym("val"),
              [
                sym("if"),
                [sym("=="), sym("raw_flag"), 2n],
                [sym("call"), "rt_b_format_program", sym("res")],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("raw_flag"), 0n],
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("res")], 7n], 2n]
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
                [sym("fix-word"), [sym("shl"), 420n, 3n]]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("if"),
        [sym("=="), sym("raw_flag"), 2n],
        [
          sym("let"),
          [[sym("s"), sym("val"), [sym("call"), "rt_b_format_program", sym("res")]]],
          [sym("call-void"), "rt_write_cstr", 1n, sym("s")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("raw_flag"), 0n],
            [sym("=="), [sym("and"), [sym("val->i64"), sym("res")], 7n], 2n]
          ],
          [sym("call-void"), "rt_write_cstr", 1n, sym("res")],
          [
            sym("let"),
            [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("res")]]],
            [sym("call-void"), "rt_write_cstr", 1n, sym("s")],
            [sym("call-void"), "rt_write_cstr", 1n, [sym("data"), "rt_d_nl"]]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 1 System streaming subprocess pipe builtins (proc-spawn/write/read-line/wait)
 * backed by a 64-slot generation-pinned process table and the shared dynamic line reader.
 */
export function xaAirRtW1sProcRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1s_proc_lock",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_proc_lock"]]]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let-mv"),
            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
            [sym("cas"), sym("i64"), sym("lp"), 0n, 0n, 1n],
            [sym("if"), sym("ok"), [sym("break")]]
          ],
          [sym("spin-hint")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1s_proc_unlock",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_proc_lock"]], 0n, 0n]
    ],
    [
      sym("routine"),
      "rt_b_proc_spawn",
      [[sym("argv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 16n],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("argv")], 7n], 1n],
        [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [
          [sym("av_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2064n]]],
          [sym("cur"), sym("val"), sym("argv")],
          [sym("argc"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [
            sym("if"),
            [sym(">="), sym("argc"), 256n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("elem"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
              ]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
            [
              sym("storex"),
              sym("i64"),
              [sym("i64->ptr"), sym("av_buf")],
              sym("argc"),
              8n,
              0n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("elem")], 2n], 16n]
            ],
            [sym("set!"), sym("argc"), [sym("+"), sym("argc"), 1n]],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("val->i64"), sym("cur")], 7n],
          [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
        ],
        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], sym("argc"), 8n, 0n, 0n],
        [
          sym("let"),
          [
            [sym("slot_idx"), sym("i64"), -1n],
            [sym("handle_i"), sym("i64"), 0n],
            [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_proc_tab"]]
          ],
          [sym("call-void"), "rt_w1s_proc_lock"],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 64n],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 5n]]], 0n],
                  0n
                ],
                [sym("progn"), [sym("set!"), sym("slot_idx"), sym("i")], [sym("break")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("slot_idx"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_proc_unlock"],
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_full"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("gp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_proc_generation"]]],
              [sym("gen"), sym("i64"), [sym("load"), sym("i64"), sym("gp"), 0n]]
            ],
            [
              sym("if"),
              [sym("u>="), sym("gen"), 281474976710655n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_full"]],
                [sym("ret"), [null]]
              ]
            ],
            [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1n]],
            [sym("store"), sym("i64"), sym("gp"), 0n, sym("gen")],
            [sym("set!"), sym("handle_i"), [sym("or"), [sym("shl"), sym("gen"), 6n], sym("slot_idx")]],
            [
              sym("let"),
              [
                [
                  sym("sp"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5n]]]
                ]
              ],
              [sym("store"), sym("i64"), sym("sp"), 0n, -1n],
              [sym("store"), sym("i64"), sym("sp"), 8n, 0n],
              [sym("store"), sym("i64"), sym("sp"), 16n, -1n],
              [sym("store"), sym("i64"), sym("sp"), 24n, -1n]
            ]
          ],
          [sym("call-void"), "rt_w1s_proc_unlock"],
          [
            sym("let*"),
            [
              [sym("p_in"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("p_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("r1"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p_in"), 524288n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("r1"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_lock"],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5n]]],
                  0n,
                  0n
                ],
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("r2"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p_out"), 524288n]]],
              [
                sym("if"),
                [sym("<"), sym("r2"), 0n],
                [
                  sym("progn"),
                  [
                    sym("sys-void"),
                    sym("close"),
                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 0n]]
                  ],
                  [
                    sym("sys-void"),
                    sym("close"),
                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 4n]]
                  ],
                  [sym("call-void"), "rt_w1s_proc_lock"],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5n]]],
                    0n,
                    0n
                  ],
                  [sym("call-void"), "rt_w1s_proc_unlock"],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("in_rd"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 0n]]
                ],
                [
                  sym("in_wr"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 4n]]
                ],
                [
                  sym("out_rd"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_out")], 0n]]
                ],
                [
                  sym("out_wr"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_out")], 4n]]
                ],
                [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17n, 0n, 0n, 0n, 0n]]
              ],
              [
                sym("impl"),
                [
                  sym("darwin"),
                  [
                    sym("set!"),
                    sym("pid"),
                    [
                      sym("call"),
                      "rt_pal_spawn_exec_search",
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0n],
                      sym("av_buf"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n],
                      sym("in_rd"),
                      sym("out_wr"),
                      -1n
                    ]
                  ]
                ],
                [sym("portable")]
              ],
              [
                sym("if"),
                [sym("<"), sym("pid"), 0n],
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
                    [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5n]]],
                    0n,
                    0n
                  ],
                  [sym("call-void"), "rt_w1s_proc_unlock"],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("pid"), 0n],
                [
                  sym("let"),
                  [
                    [sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0n]],
                    [
                      sym("envp"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
                    ],
                    [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]]
                  ],
                  [sym("call-void"), "rt_w1s_sig_dfl_child"],
                  [
                    sym("if"),
                    [sym("=="), sym("in_rd"), 0n],
                    [sym("sys-void"), sym("fcntl"), 0n, 2n, 0n],
                    [sym("sys-void"), sym("dup3"), sym("in_rd"), 0n, 0n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("out_wr"), 1n],
                    [sym("sys-void"), sym("fcntl"), 1n, 2n, 0n],
                    [sym("sys-void"), sym("dup3"), sym("out_wr"), 1n, 0n]
                  ],
                  [sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                  [sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                  [sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                  [sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                  [
                    sym("let"),
                    [[sym("has_slash"), sym("i64"), 0n], [sym("clen"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [
                        sym("and"),
                        [sym("<"), sym("clen"), 480n],
                        [
                          sym("!="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                          0n
                        ]
                      ],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                          47n
                        ],
                        [sym("set!"), sym("has_slash"), 1n]
                      ],
                      [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("has_slash"), 0n],
                      [sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                      [
                        sym("if"),
                        [sym(">"), sym("clen"), 0n],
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
                    [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_pspawn_pre"]],
                    [sym("call-void"), "rt_write_all", 2n, sym("cmd0"), sym("clen")],
                    [
                      sym("if"),
                      [sym("!="), sym("has_slash"), 0n],
                      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_sexec_post2"]],
                      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_w1s_sexec_post"]]
                    ],
                    [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
                    [sym("sys-void"), sym("exit_group"), 127n]
                  ]
                ]
              ],
              [sym("sys-void"), sym("close"), sym("in_rd")],
              [sym("sys-void"), sym("close"), sym("out_wr")],
              [sym("call-void"), "rt_w1s_proc_lock"],
              [
                sym("let"),
                [
                  [
                    sym("sp"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5n]]]
                  ]
                ],
                [sym("store"), sym("i64"), sym("sp"), 8n, sym("pid")],
                [sym("store"), sym("i64"), sym("sp"), 16n, sym("in_wr")],
                [sym("store"), sym("i64"), sym("sp"), 24n, sym("out_rd")],
                [sym("store"), sym("i64"), sym("sp"), 0n, sym("handle_i")]
              ],
              [sym("call-void"), "rt_w1s_proc_unlock"],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("handle_i"), 3n]]]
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
      [sym("call-void"), "rt_w1s_chk_cap", 16n],
      [
        sym("let"),
        [
          [sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]],
          [sym("dw"), sym("i64"), [sym("val->i64"), sym("data")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3n]]],
          [
            sym("if"),
            [sym("<"), sym("hi"), 64n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
              [sym("ret"), [null]]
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
                  [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("hi"), 63n], 5n]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("dw"), 7n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_lock"],
                [
                  sym("if"),
                  [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("hi")],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w1s_proc_unlock"],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("old_fd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]]],
                  [sym("store"), sym("i64"), sym("sp"), 16n, -1n],
                  [sym("call-void"), "rt_w1s_proc_unlock"],
                  [sym("if"), [sym(">="), sym("old_fd"), 0n], [sym("sys-void"), sym("close"), sym("old_fd")]],
                  [sym("ret"), [sym("true")]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("dw"), 7n], 2n],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ],
            [sym("call-void"), "rt_w1s_proc_lock"],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("hi")],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]]],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1s_proc_unlock"],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030n, 0n]]],
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [
                  sym("if"),
                  [sym("<"), sym("dupfd"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ],
                [
                  sym("let*"),
                  [
                    [sym("so"), sym("i64"), [sym("-"), sym("dw"), 2n]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
                    [
                      sym("rc"),
                      sym("i64"),
                      [sym("call"), "rt_w1s_write_all_chk", sym("dupfd"), [sym("+"), sym("so"), 16n], sym("slen")]
                    ]
                  ],
                  [sym("sys-void"), sym("close"), sym("dupfd")],
                  [
                    sym("if"),
                    [sym("<"), sym("rc"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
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
      [sym("call-void"), "rt_w1s_chk_cap", 16n],
      [
        sym("let"),
        [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3n]]],
          [
            sym("if"),
            [sym("<"), sym("hi"), 64n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
              [sym("ret"), [null]]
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
                  [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("hi"), 63n], 5n]]
                ]
              ]
            ],
            [sym("call-void"), "rt_w1s_proc_lock"],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("hi")],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]]],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1s_proc_unlock"],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("shr"), sym("fd"), 32n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1s_proc_unlock"],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_rl_toolarge"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030n, 0n]]],
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [
                  sym("if"),
                  [sym("<"), sym("dupfd"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ],
                [
                  sym("let"),
                  [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]],
                    0n,
                    [sym("+"), sym("dupfd"), 1n]
                  ],
                  [
                    sym("let"),
                    [[sym("line"), sym("val"), [sym("call"), "rt_w1s_fd_read_line", sym("dupfd"), sym("hi")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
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
      [sym("call-void"), "rt_w1s_chk_cap", 16n],
      [
        sym("let"),
        [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 7n], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3n]]],
          [
            sym("if"),
            [sym("<"), sym("hi"), 64n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
              [sym("ret"), [null]]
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
                  [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("hi"), 63n], 5n]]
                ]
              ]
            ],
            [sym("call-void"), "rt_w1s_proc_lock"],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("hi")],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1s_proc_handle"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("pid"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
                [sym("in_w"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                [sym("out_raw"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]],
                [
                  sym("out_r"),
                  sym("i64"),
                  [sym("if"), [sym("<"), sym("out_raw"), 0n], -1n, [sym("and"), sym("out_raw"), 2147483647n]]
                ]
              ],
              [sym("store"), sym("i64"), sym("sp"), 0n, -1n],
              [sym("store"), sym("i64"), sym("sp"), 8n, 0n],
              [sym("store"), sym("i64"), sym("sp"), 16n, -1n],
              [sym("store"), sym("i64"), sym("sp"), 24n, -1n],
              [sym("call-void"), "rt_w1s_proc_unlock"],
              [sym("if"), [sym(">="), sym("in_w"), 0n], [sym("sys-void"), sym("close"), sym("in_w")]],
              [
                sym("let"),
                [
                  [sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                  [sym("wrc"), sym("i64"), 0n],
                  [sym("reaped"), sym("i64"), 0n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0n, 0n],
                [
                  sym("if"),
                  [sym(">="), sym("out_r"), 0n],
                  [
                    sym("let"),
                    [
                      [sym("dbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2048n]]],
                      [sym("pfd"), sym("ptr"), [sym("alloca"), 8n]],
                      [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
                      [sym("poll_ms"), sym("i64"), 5n]
                    ],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [sym("set!"), sym("wrc"), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 1n, 0n]],
                      [sym("if"), [sym("=="), sym("wrc"), -4n], [sym("continue")]],
                      [
                        sym("if"),
                        [sym("!="), sym("wrc"), 0n],
                        [sym("progn"), [sym("set!"), sym("reaped"), 1n], [sym("break")]]
                      ],
                      [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("out_r")]],
                      [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 1n]],
                      [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
                      [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
                      [sym("store"), sym("i64"), sym("ts"), 8n, [sym("*"), sym("poll_ms"), 1000000n]],
                      [
                        sym("let"),
                        [
                          [
                            sym("prc"),
                            sym("i64"),
                            [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
                          ]
                        ],
                        [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
                        [sym("if"), [sym("<"), sym("prc"), 0n], [sym("break")]],
                        [
                          sym("if"),
                          [sym("=="), sym("prc"), 0n],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym("<"), sym("poll_ms"), 50n],
                              [
                                sym("progn"),
                                [sym("set!"), sym("poll_ms"), [sym("+"), sym("poll_ms"), sym("poll_ms")]],
                                [sym("if"), [sym(">"), sym("poll_ms"), 50n], [sym("set!"), sym("poll_ms"), 50n]]
                              ]
                            ],
                            [sym("continue")]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("rev"),
                              sym("i64"),
                              [sym("and"), [sym("sext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6n]], 65535n]
                            ]
                          ],
                          [sym("if"), [sym("=="), [sym("and"), sym("rev"), 1n], 0n], [sym("break")]],
                          [sym("set!"), sym("poll_ms"), 5n],
                          [
                            sym("let"),
                            [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("out_r"), sym("dbuf"), 2048n]]],
                            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("break")]]
                          ]
                        ]
                      ]
                    ],
                    [sym("sys-void"), sym("close"), sym("out_r")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("reaped"), 0n],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [sym("set!"), sym("wrc"), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0n, 0n]],
                    [sym("if"), [sym("!="), sym("wrc"), -4n], [sym("break")]]
                  ]
                ],
                [sym("call-void"), "rt_w1s_proc_lock"],
                [sym("store"), sym("i64"), sym("sp"), 0n, 0n],
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [
                  sym("if"),
                  [sym("<"), sym("wrc"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("status"),
                      sym("i64"),
                      [
                        sym("and"),
                        [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0n]],
                        65535n
                      ]
                    ],
                    [sym("sig"), sym("i64"), [sym("and"), sym("status"), 127n]],
                    [
                      sym("code"),
                      sym("i64"),
                      [
                        sym("if"),
                        [sym("=="), sym("sig"), 0n],
                        [sym("and"), [sym("shr"), sym("status"), 8n], 255n],
                        [sym("+"), 128n, sym("sig")]
                      ]
                    ]
                  ],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("code"), 3n]]]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Public export concatenating all Wave 1 System Alien-S v2 routine groups for AIR runtime assembly. */
export function xaAirRtW1sRoutines(): unknown {
  return append(
    xaAirRtW1sHofRoutines(),
    xaAirRtW1sGcArenaRoutines(),
    xaAirRtW1sOsIoRoutines(),
    xaAirRtW1sUnixRoutines(),
    xaAirRtW1sProcRoutines(),
    xaAirRtW1sLispIoRoutines(),
    xaAirRtW1sCliRoutines()
  );
}

