// [Alien pure view (ts) | 11 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Stage-0 tail-recursive reverse-prepend helper for assembling Wave 2 Sandbox routine lists. */
export function xaAirRtW2sRevPrepend(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirRtW2sRevPrepend(tail(xs), cons(head(xs), acc));
  }
}

/** Tail-recursively flattens reversed routine-group lists while preserving routine order. */
export function xaAirRtW2sConcatRev(revLists: unknown, acc: unknown): unknown {
  if ((revLists === null)) {
    return acc;
  } else {
    return xaAirRtW2sConcatRev(tail(revLists), xaAirRtW2sRevPrepend(reverse(head(revLists)), acc));
  }
}

/**
 * Public export returning Wave 2 Sandbox static (data ...) forms: fuel/mem/stack/capability traps,
 * isolated-sandbox diagnostics, worker exec flags, and ok/err result tags.
 */
export function xaAirRtW2sData(): unknown {
  return [
    [sym("data"), "rt_d_w2s_ok", "string", "ok"],
    [sym("data"), "rt_d_w2s_err", "string", "err"],
    [sym("data"), "rt_d_w2s_jit_comp", "string", "xa-jit-compile"],
    [sym("data"), "rt_d_w2s_jit_dem", "string", "xa-jit-compile-demand"],
    [sym("data"), "rt_d_w2s_jit_sb", "string", "xa-jit-compile-sandbox"],
    [sym("data"), "rt_d_w2s_msg_sb_fuel", "string", "Sandbox fuel limit exceeded"],
    [sym("data"), "rt_d_w2s_msg_sb_mem", "string", "Sandbox memory limit exceeded"],
    [sym("data"), "rt_d_w2s_msg_sb_stack", "string", "Sandbox stack limit exceeded"],
    [sym("data"), "rt_d_w2s_msg_sb_cap", "string", "Capability violation"],
    [sym("data"), "rt_d_w2s_msg_sb_lim", "string", "Sandbox invalid limits"],
    [sym("data"), "rt_d_w2s_msg_sb_arity", "string", "xa-jit-sandbox expects 6 arguments"],
    [sym("data"), "rt_d_w2s_msg_sb_err", "string", "Sandbox runtime error"],
    [sym("data"), "rt_d_w2s_msg_sb_jitcall", "string", "xa-jit-call is not allowed inside a sandbox"],
    [
      sym("data"),
      "rt_d_w2s_msg_sb_nested",
      "string",
      "xa-jit-sandbox cannot be nested inside a sandbox or xa-try"
    ],
    [sym("data"), "rt_d_w2s_msg_sb_try", "string", "xa-try is not available inside a sandbox"],
    [sym("data"), "rt_d_w2s_msg_jit_oom", "string", "JIT compilation or mmap failed"],
    [sym("data"), "rt_d_w2s_msg_notfound", "string", "Function not found"],
    [
      sym("data"),
      "rt_d_w2s_msg_nojit",
      "string",
      "JIT compiler is not available in this binary (JIT needs the embedded compiler)"
    ],
    [sym("data"), "rt_d_w2s_msg_clo_jit", "string", "JIT function cannot return closure"],
    [sym("data"), "rt_d_w2s_msg_depth", "string", "Maximum recursion depth exceeded\n"],
    [sym("data"), "rt_d_w2s_iso_self_exe", "string", "/proc/self/exe"],
    [sym("data"), "rt_d_w2s_iso_worker_flag", "string", "--sandbox-worker"],
    [sym("data"), "rt_d_w2s_iso_notc_flag", "string", "--no-typecheck"],
    [sym("data"), "rt_d_w2s_iso_strict_flag", "string", "--strict-types"],
    [sym("data"), "rt_d_w2s_iso_dashdash", "string", "--"],
    [sym("data"), "rt_d_w2s_iso_f_call", "string", "--call"],
    [sym("data"), "rt_d_w2s_iso_f_args", "string", "--args"],
    [sym("data"), "rt_d_w2s_iso_f_arg", "string", "--arg"],
    [sym("data"), "rt_d_w2s_iso_f_intarg", "string", "--int-arg"],
    [sym("data"), "rt_d_w2s_iso_f_farg", "string", "--file-arg"],
    [sym("data"), "rt_d_w2s_iso_f_farg2", "string", "--file-arg2"],
    [sym("data"), "rt_d_w2s_iso_f_larg", "string", "--aln-file-arg"],
    [sym("data"), "rt_d_w2s_iso_f_lman", "string", "--aln-manifest"],
    [sym("data"), "rt_d_w2s_iso_f_out", "string", "--out"],
    [sym("data"), "rt_d_w2s_iso_f_oelf", "string", "--out-elf"],
    [sym("data"), "rt_d_w2s_iso_f_ohex", "string", "--out-elf-hex"],
    [sym("data"), "rt_d_w2s_iso_f_jit", "string", "--jit-aln"],
    [sym("data"), "rt_d_w2s_iso_f_gcsz", "string", "--gc-size"],
    [sym("data"), "rt_d_w2s_iso_f_gcth", "string", "--gc-thresh"],
    [sym("data"), "rt_d_w2s_iso_f_bench", "string", "--bench"],
    [sym("data"), "rt_d_w2s_iso_f_rinit", "string", "--repl-init"],
    [sym("data"), "rt_d_w2s_iso_f_rstep", "string", "--repl-step"],
    [sym("data"), "rt_d_w2s_iso_f_rrep", "string", "--repl-reply"],
    [sym("data"), "rt_d_w2s_iso_f_tsep", "string", "--turn-sep"],
    [sym("data"), "rt_d_w2s_iso_f_sfile", "string", "--script-file"],
    [sym("data"), "rt_d_w2s_iso_f_s", "string", "-s"],
    [sym("data"), "rt_d_w2s_iso_none", "string", "none"],
    [sym("data"), "rt_d_w2s_iso_arity", "string", "xa-jit-sandbox-isolated expects 6 or 7 arguments"],
    [sym("data"), "rt_d_w2s_iso_fn", "string", "Isolated sandbox invalid fn-name"],
    [sym("data"), "rt_d_w2s_iso_args", "string", "Isolated sandbox invalid args"],
    [sym("data"), "rt_d_w2s_iso_caps", "string", "Isolated sandbox requires caps=none"],
    [sym("data"), "rt_d_w2s_iso_limits", "string", "Isolated sandbox invalid limits"],
    [sym("data"), "rt_d_w2s_iso_enc", "string", "Isolated sandbox request encode failed"],
    [sym("data"), "rt_d_w2s_iso_pipe", "string", "Isolated sandbox pipe failed"],
    [sym("data"), "rt_d_w2s_iso_fork", "string", "Isolated sandbox fork failed"],
    [sym("data"), "rt_d_w2s_iso_timeout", "string", "Isolated sandbox timeout"],
    [sym("data"), "rt_d_w2s_iso_seccomp", "string", "Isolated sandbox seccomp violation"],
    [sym("data"), "rt_d_w2s_iso_xcpu", "string", "Isolated sandbox CPU limit exceeded"],
    [sym("data"), "rt_d_w2s_iso_segv", "string", "Isolated sandbox memory/stack fault"],
    [sym("data"), "rt_d_w2s_iso_term", "string", "Isolated sandbox terminated"],
    [sym("data"), "rt_d_w2s_iso_inv_rep", "string", "Isolated sandbox invalid reply"],
    [sym("data"), "rt_d_w2s_iso_mal_rep", "string", "Isolated sandbox malformed reply"],
    [sym("data"), "rt_d_w2s_iso_rep_big", "string", "Isolated sandbox reply too large"],
    [sym("data"), "rt_d_w2s_iso_forms", "string", "Isolated sandbox invalid forms"],
    [
      sym("data"),
      "rt_d_w2s_jit_cache",
      "bytes",
      [
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n
      ]
    ]
  ];
}

/**
 * Returns Wave 2 Sandbox abort/unwind guards (lock cleanup, rt_fatal_str, rt_b_error),
 * fuel/stack/memory-budget traps, capability checks, and sandbox-aware rt_alloc_slow.
 */
export function xaAirRtW2sGuardRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_sb_unlock_locks",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("locks"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("locks"), 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("locks"), 1n], 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_lock"]], 0n, 0n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("locks"), 2n], 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_lock"]], 0n, 0n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("locks"), 4n], 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_lock"]], 0n, 0n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("locks"), 8n], 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_lock"]], 0n, 0n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("locks"), 16n], 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_lock"]], 0n, 0n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("locks"), 32n], 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_lock"]], 0n, 0n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("locks"), 64n], 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_peer_lock"]], 0n, 0n]
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 440n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 456n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 464n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 496n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63400n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528n]], 0n, 0n],
        [
          sym("let"),
          [
            [
              sym("jht"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n]
            ],
            [
              sym("jhsz"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736n]], 0n]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736n]], 0n, 0n],
          [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]], 0n, [null]],
          [sym("if"), [sym("!="), sym("jht"), 0n], [sym("sys-void"), sym("munmap"), sym("jht"), sym("jhsz")]]
        ],
        [sym("tc-store"), sym("is-major"), 0n],
        [sym("tc-store"), sym("mv-count"), 0n],
        [
          sym("let"),
          [[sym("mv"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 232n]]]],
          [sym("store"), sym("val"), sym("mv"), 0n, [null]],
          [sym("store"), sym("val"), sym("mv"), 8n, [null]],
          [sym("store"), sym("val"), sym("mv"), 16n, [null]],
          [sym("store"), sym("val"), sym("mv"), 24n, [null]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 3n],
          [
            sym("let"),
            [
              [
                sym("stop_node"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63408n]], 0n]
              ]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [
                  [
                    sym("node"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("node"), 0n], [sym("=="), sym("node"), sym("stop_node")]],
                  [sym("break")]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352n]], 0n],
                    1n
                  ],
                  [sym("break")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554360n]], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554368n]], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376n]], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554384n]], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554392n]], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]],
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554400n]], 0n]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("nxt"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("nxt")],
                  [sym("sys-void"), sym("munmap"), sym("node"), 33554432n]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("maddr"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n]
            ],
            [
              sym("msz"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("maddr"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
              [sym("sys-void"), sym("munmap"), sym("maddr"), sym("msz")]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("ebuf"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n]
            ],
            [
              sym("esz"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]], 0n]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]], 0n, 0n],
          [sym("if"), [sym("!="), sym("ebuf"), 0n], [sym("sys-void"), sym("munmap"), sym("ebuf"), sym("esz")]]
        ],
        [
          sym("let"),
          [
            [
              sym("fdp1"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("fdp1"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
              [sym("sys-void"), sym("close"), [sym("-"), sym("fdp1"), 1n]]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("pjob"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69656n]], 0n]
            ],
            [
              sym("pmbytes"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69664n]], 0n]
            ],
            [
              sym("pout"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69672n]], 0n]
            ],
            [
              sym("pcnt"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69680n]], 0n]
            ],
            [
              sym("pidx"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69688n]], 0n]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69656n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69664n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69672n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69680n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69688n]], 0n, 0n],
          [
            sym("if"),
            [sym("!="), sym("pout"), 0n],
            [
              sym("let"),
              [[sym("i"), sym("i64"), sym("pidx")]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("pcnt")],
                [
                  sym("let"),
                  [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pout")], sym("i"), 8n, 0n]]],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), [sym("and"), sym("e"), 7n], 1n],
                      [sym("=="), [sym("and"), sym("e"), 7n], 3n]
                    ],
                    [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("e"), -8n]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("pjob"), 0n], [sym("!="), sym("pmbytes"), 0n]],
            [sym("sys-void"), sym("munmap"), sym("pjob"), sym("pmbytes")]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("fblk"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696n]], 0n]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696n]], 0n, 0n],
          [
            sym("while"),
            [sym("!="), sym("fblk"), 0n],
            [
              sym("let"),
              [
                [sym("nxt_fblk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 72n]],
                [sym("fenv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 32n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 72n, 0n],
              [
                sym("if"),
                [sym("!="), sym("fenv"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 32n, 0n],
                  [sym("call-void"), "rt_w2p_msg_free", sym("fenv")]
                ]
              ],
              [
                sym("let-mv"),
                [[sym("fenc"), sym("i64")], [sym("fok"), sym("i64")]],
                [sym("call"), "rt_w2p_pool_try_enc", sym("msg"), 1n],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 40n, sym("fenc")]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 0n, 3n],
              [sym("sys-void"), sym("futex"), sym("fblk"), 129n, 2147483647n, 0n, 0n, 0n],
              [sym("call-void"), "rt_w2p_fut_release_blk", sym("fblk")],
              [sym("set!"), sym("fblk"), sym("nxt_fblk")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_unwind_try_jit",
      [[sym("msg_in"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_w2s_jev_memo_end"],
      [
        sym("let"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("stop_node"),
            sym("i64"),
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 3n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 63408n]], 0n],
              0n
            ]
          ],
          [sym("msg"), sym("val"), sym("msg_in")]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [
                sym("node"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("node"), 0n], [sym("=="), sym("node"), sym("stop_node")]],
              [sym("break")]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352n]], 0n],
                1n
              ],
              [sym("break")]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554360n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554368n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554384n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554392n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554400n]], 0n]
            ],
            [
              sym("let"),
              [
                [
                  sym("nxt"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("nxt")]
            ],
            [
              sym("let"),
              [
                [
                  sym("maddr"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n]
                ],
                [
                  sym("msz"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("maddr"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                  [sym("sys-void"), sym("munmap"), sym("maddr"), sym("msz")]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("ebuf"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n]
                ],
                [
                  sym("esz"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("ebuf"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504n]], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512n]], 0n, 0n],
                  [sym("sys-void"), sym("munmap"), sym("ebuf"), sym("esz")]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("fdp1"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("fdp1"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520n]], 0n, 0n],
                  [sym("sys-void"), sym("close"), [sym("-"), sym("fdp1"), 1n]]
                ]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("node")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 33554432n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528n]], 0n, 0n],
            [
              sym("let"),
              [[sym("stash0"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
              [sym("tc-store"), sym("root-stash"), [null]],
              [
                sym("if"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("msg")], 7n], 4n],
                [sym("set!"), sym("msg"), [sym("data"), "rt_d_w2s_msg_clo_jit"]]
              ],
              [
                sym("set!"),
                sym("msg"),
                [sym("call"), "rt_jit_evacuate_val", sym("msg"), sym("node"), [sym("+"), sym("node"), 33554432n]]
              ],
              [
                sym("let"),
                [[sym("sw"), sym("i64"), [sym("val->i64"), sym("stash0")]]],
                [
                  sym("if"),
                  [sym("!="), sym("sw"), 7n],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("sw"), 7n], 0n],
                    [sym("tc-store"), sym("root-stash"), sym("stash0")],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("sw"), 7n], 4n],
                      [
                        sym("tc-store"),
                        sym("root-stash"),
                        [sym("call"), "rt_jit_evacuate_val", sym("stash0"), sym("node"), [sym("+"), sym("node"), 33554432n]]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
            [sym("sys-void"), sym("munmap"), sym("node"), 33554432n]
          ]
        ],
        [sym("ret"), sym("msg")]
      ]
    ],
    [
      sym("routine"),
      "rt_fatal_str",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
        [
          sym("if"),
          [sym("!="), sym("sb"), 0n],
          [
            sym("let"),
            [[sym("tc"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]]],
            [sym("tc-store"), sym("stack-limit"), 0n],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), sym("tc"), 416n, [sym("hp-get")]],
                [
                  sym("let"),
                  [[sym("orig_hl"), sym("i64"), [sym("load"), sym("i64"), sym("tc"), 368n]]],
                  [sym("if"), [sym("!="), sym("orig_hl"), 0n], [sym("hl-set"), sym("orig_hl")]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 3n],
              [
                sym("let"),
                [[sym("node"), sym("i64"), [sym("val->i64"), [sym("tc-load"), sym("jit-chain")]]]],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("node"), 0n],
                    [sym("!="), sym("node"), [sym("load"), sym("i64"), sym("tc"), 63408n]]
                  ],
                  [sym("set!"), sym("msg"), [sym("call"), "rt_w2s_unwind_try_jit", sym("msg")]]
                ]
              ]
            ],
            [sym("call-void"), "rt_sb_unlock_locks", sym("msg")],
            [sym("call-void"), "rt_sb_longjmp", sym("msg")],
            [sym("ret")]
          ]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("act_catch"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]], 63392n]
          ]
        ],
        [sym("call-void"), "rt_w2s_jev_memo_end"],
        [
          sym("if"),
          [sym("!="), sym("act_catch"), 0n],
          [
            sym("let"),
            [[sym("av"), sym("ptr"), [sym("alloca"), 8n]]],
            [sym("store"), sym("val"), sym("av"), 0n, sym("msg")],
            [
              sym("let"),
              [
                [
                  sym("_ign"),
                  sym("val"),
                  [
                    sym("call-rt"),
                    "rt_jit_invoke_tramp",
                    sym("act_catch"),
                    1n,
                    [sym("ptr->i64"), sym("av")],
                    0n,
                    0n,
                    0n,
                    0n
                  ]
                ]
              ],
              [sym("sys-void"), sym("exit_group"), 1n],
              [sym("ret")]
            ]
          ]
        ]
      ],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
      [sym("call-void"), "rt_write_cstr", 2n, sym("msg")],
      [sym("call-void"), "rt_fatal_nl", sym("msg")],
      [sym("call-void"), "rt_print_backtrace"],
      [sym("sys-void"), sym("exit_group"), 1n],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_b_error",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
        [
          sym("if"),
          [sym("=="), sym("sb"), 0n],
          [sym("tailcall"), "rt_w2s_error_uncaught", sym("argc"), sym("argv")]
        ],
        [
          sym("if"),
          [sym("<="), sym("argc"), 0n],
          [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_error"]]
        ],
        [
          sym("if"),
          [sym(">"), sym("argc"), 1n],
          [sym("tailcall"), "rt_w2s_error_join_fatal", sym("argc"), sym("argv")]
        ],
        [
          sym("let*"),
          [
            [sym("msg"), sym("val"), [sym("load"), sym("val"), sym("argv"), 0n]],
            [sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("msg")], 7n]]
          ],
          [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_fatal_str", sym("msg")]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("sb"), 2n],
              [sym("!="), sym("tg"), 0n],
              [sym("!="), sym("tg"), 3n],
              [sym("!="), sym("tg"), 7n]
            ],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_err"]]
          ],
          [sym("tailcall"), "rt_w2s_error_format", sym("msg")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_error_format",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("msg")]]],
        [sym("tailcall"), "rt_fatal_str", sym("s")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_error_join_fatal",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("s"), sym("val"), [sym("call"), "rt_w2s_error_join", sym("argc"), sym("argv")]]],
        [sym("tailcall"), "rt_fatal_str", sym("s")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_error_join",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("<="), sym("argc"), 0n], [sym("ret"), [sym("data"), "rt_d_msg_error"]]],
      [
        sym("let"),
        [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("argc")],
            [
              sym("let"),
              [
                [
                  sym("tg"),
                  sym("i64"),
                  [
                    sym("and"),
                    [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8n, 0n]],
                    7n
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("tg"), 0n],
                  [sym("!="), sym("tg"), 2n],
                  [sym("!="), sym("tg"), 3n],
                  [sym("!="), sym("tg"), 7n]
                ],
                [sym("ret"), [sym("data"), "rt_d_w2s_msg_sb_err"]]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("acc"),
              sym("val"),
              [sym("call"), "rt_w2s_error_part", [sym("load"), sym("val"), [sym("i64->ptr"), sym("av")], 0n]]
            ],
            [sym("j"), sym("i64"), 1n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("argc")],
            [
              sym("let*"),
              [
                [sym("sp"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]],
                [
                  sym("part"),
                  sym("val"),
                  [
                    sym("call"),
                    "rt_w2s_error_part",
                    [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("j"), 8n, 0n]
                  ]
                ]
              ],
              [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("sp"), sym("part")]]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ],
          [sym("ret"), sym("acc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_error_part",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7n], 2n], [sym("ret"), sym("x")]],
      [sym("tailcall"), "rt_b_format_sexp", sym("x")]
    ],
    [
      sym("routine"),
      "rt_w2s_error_uncaught",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [
          [
            sym("act_catch"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]], 63392n]
          ]
        ],
        [sym("call-void"), "rt_w2s_jev_memo_end"],
        [
          sym("if"),
          [sym("!="), sym("act_catch"), 0n],
          [
            sym("let"),
            [[sym("msg"), sym("val"), [sym("call"), "rt_w2s_error_join", sym("argc"), sym("argv")]]],
            [
              sym("let"),
              [[sym("av"), sym("ptr"), [sym("alloca"), 8n]]],
              [sym("store"), sym("val"), sym("av"), 0n, sym("msg")],
              [
                sym("let"),
                [
                  [
                    sym("_ign"),
                    sym("val"),
                    [
                      sym("call-rt"),
                      "rt_jit_invoke_tramp",
                      sym("act_catch"),
                      1n,
                      [sym("ptr->i64"), sym("av")],
                      0n,
                      0n,
                      0n,
                      0n
                    ]
                  ]
                ],
                [sym("sys-void"), sym("exit_group"), 1n],
                [sym("ret")]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("av_i"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0n]],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
        [
          sym("if"),
          [sym("<="), sym("argc"), 0n],
          [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_msg_error"]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("if"),
            [sym(">"), sym("i"), 0n],
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_sp"]]
          ],
          [
            sym("let"),
            [
              [
                sym("arg"),
                sym("val"),
                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av_i")], sym("i"), 8n, 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7n], 2n],
              [sym("call-void"), "rt_write_cstr", 2n, sym("arg")],
              [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                [sym("call-void"), "rt_write_cstr", 2n, sym("s")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
        [sym("call-void"), "rt_print_backtrace"],
        [sym("sys-void"), sym("exit_group"), 1n],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_sb_stack_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_stack"]]
      ],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_stk_ovf"]]
    ],
    [
      sym("routine"),
      "rt_sandbox_stack_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_stack"]]
    ],
    [
      sym("routine"),
      "rt_sandbox_fuel_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_fuel"]]
    ],
    [
      sym("routine"),
      "rt_sandbox_mem_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424n]], 0n, 1n]
      ],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_mem"]]
    ],
    [
      sym("routine"),
      "rt_sandbox_tick",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("let*"),
          [
            [sym("tc"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]],
            [sym("f"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("tc"), 328n], 1n]]
          ],
          [sym("store"), sym("i64"), sym("tc"), 328n, sym("f")],
          [sym("if"), [sym("<"), sym("f"), 0n], [sym("tailcall"), "rt_sandbox_fuel_err"]]
        ]
      ],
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
    [
      sym("routine"),
      "rt_sb_chk_cap",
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
      "rt_alloc_slow",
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
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("let*"),
            [
              [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
              [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
              [sym("sbhp"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 408n]],
              [sym("used"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
              [sym("mlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336n]]
            ],
            [
              sym("if"),
              [sym("u>"), sym("used"), sym("mlft")],
              [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0n]]
            ],
            [
              sym("let"),
              [[sym("rem"), sym("i64"), [sym("-"), sym("mlft"), sym("used")]]],
              [
                sym("if"),
                [sym("u>"), sym("sz"), sym("rem")],
                [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0n]]
              ],
              [
                sym("let*"),
                [
                  [sym("nrem"), sym("i64"), [sym("-"), sym("rem"), sym("sz")]],
                  [sym("orig_hl"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 368n]],
                  [sym("avail"), sym("i64"), [sym("-"), sym("orig_hl"), sym("cur_hp")]]
                ],
                [sym("store"), sym("i64"), sym("tc_p"), 336n, sym("nrem")],
                [
                  sym("if"),
                  [sym("u<="), sym("sz"), sym("avail")],
                  [
                    sym("let"),
                    [[sym("nhp"), sym("i64"), [sym("+"), sym("cur_hp"), sym("sz")]]],
                    [sym("hp-set"), sym("nhp")],
                    [sym("store"), sym("i64"), sym("tc_p"), 408n, sym("nhp")],
                    [sym("store"), sym("i64"), sym("tc_p"), 416n, sym("nhp")],
                    [
                      sym("hl-set"),
                      [
                        sym("if"),
                        [sym("u<"), sym("nrem"), [sym("-"), sym("avail"), sym("sz")]],
                        [sym("+"), sym("nhp"), sym("nrem")],
                        sym("orig_hl")
                      ]
                    ],
                    [sym("ret"), sym("cur_hp")]
                  ]
                ],
                [sym("hl-set"), sym("orig_hl")]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("c0"), sym("i64"), [sym("hp-get")]],
            [sym("l0"), sym("i64"), [sym("hl-get")]],
            [sym("n0"), sym("i64"), [sym("+"), sym("c0"), sym("sz")]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("not"), [sym("and"), [sym("u>="), sym("n0"), sym("c0")], [sym("u<="), sym("n0"), sym("l0")]]],
              [
                sym("or"),
                [sym("u<"), sym("n0"), sym("c0")],
                [sym("=="), [sym("call"), "rt_w1s_arena_grow", sym("n0")], 0n]
              ]
            ],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_w2s_large_old_p", sym("sz")], 0n],
                [
                  sym("let"),
                  [[sym("sbm"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                  [
                    sym("if"),
                    [sym("=="), sym("sbm"), 2n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 408n, [sym("hp-get")]]
                  ],
                  [
                    sym("let"),
                    [[sym("lp"), sym("i64"), [sym("call"), "rt_w2s_alloc_old_large", sym("sz")]]],
                    [
                      sym("if"),
                      [sym("=="), sym("sbm"), 2n],
                      [
                        sym("let*"),
                        [
                          [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                          [sym("lhp"), sym("i64"), [sym("hp-get")]],
                          [sym("lhl0"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 368n]],
                          [sym("lhl"), sym("i64"), [sym("if"), [sym("=="), sym("lhl0"), 0n], [sym("hl-get")], sym("lhl0")]],
                          [sym("lmlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336n]],
                          [
                            sym("lavail"),
                            sym("i64"),
                            [sym("if"), [sym("u>="), sym("lhl"), sym("lhp")], [sym("-"), sym("lhl"), sym("lhp")], 0n]
                          ]
                        ],
                        [sym("store"), sym("i64"), sym("tc_p"), 368n, sym("lhl")],
                        [sym("store"), sym("i64"), sym("tc_p"), 408n, sym("lhp")],
                        [sym("store"), sym("i64"), sym("tc_p"), 416n, sym("lhp")],
                        [
                          sym("hl-set"),
                          [
                            sym("if"),
                            [sym("u<"), sym("lmlft"), sym("lavail")],
                            [sym("+"), sym("lhp"), sym("lmlft")],
                            sym("lhl")
                          ]
                        ]
                      ]
                    ],
                    [sym("ret"), sym("lp")]
                  ]
                ]
              ],
              [sym("call-void"), "rt_gc_entry"],
              [
                sym("let*"),
                [
                  [sym("c1"), sym("i64"), [sym("hp-get")]],
                  [sym("l1"), sym("i64"), [sym("hl-get")]],
                  [sym("n1"), sym("i64"), [sym("+"), sym("c1"), sym("sz")]]
                ],
                [
                  sym("if"),
                  [sym("not"), [sym("and"), [sym("u>="), sym("n1"), sym("c1")], [sym("u<="), sym("n1"), sym("l1")]]],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_gc_grow_for", sym("sz")],
                    [
                      sym("let*"),
                      [
                        [sym("c2"), sym("i64"), [sym("hp-get")]],
                        [sym("l2"), sym("i64"), [sym("hl-get")]],
                        [sym("n2"), sym("i64"), [sym("+"), sym("c2"), sym("sz")]]
                      ],
                      [
                        sym("if"),
                        [sym("not"), [sym("and"), [sym("u>="), sym("n2"), sym("c2")], [sym("u<="), sym("n2"), sym("l2")]]],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [[sym("p"), sym("i64"), [sym("hp-get")]], [sym("np"), sym("i64"), [sym("+"), sym("p"), sym("sz")]]],
          [sym("hp-set"), sym("np")],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("let*"),
              [
                [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                [sym("nhl"), sym("i64"), [sym("hl-get")]],
                [sym("mlft2"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336n]],
                [sym("avail2"), sym("i64"), [sym("-"), sym("nhl"), sym("np")]]
              ],
              [sym("store"), sym("i64"), sym("tc_p"), 368n, sym("nhl")],
              [sym("store"), sym("i64"), sym("tc_p"), 408n, sym("np")],
              [sym("store"), sym("i64"), sym("tc_p"), 416n, sym("np")],
              [
                sym("if"),
                [sym("u<"), sym("mlft2"), sym("avail2")],
                [sym("hl-set"), [sym("+"), sym("np"), sym("mlft2")]]
              ]
            ]
          ],
          [sym("ret"), sym("p")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_large_old_p",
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
            [sym("=="), sym("nsz"), 0n],
            [sym("=="), [sym("tc-load"), sym("nursery-start")], 0n],
            [sym("u<="), sym("sz"), [sym("shr"), sym("nsz"), 1n]]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("or"), [sym("u<"), sym("nsz"), 4194304n], [sym("u>"), sym("sz"), [sym("shl"), sym("nsz"), 2n]]],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_alloc_old_large",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("p"), sym("i64"), [sym("call"), "rt_old_alloc", sym("sz")]]],
        [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret"), 0n]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("non-main")], 2n],
          [sym("memset"), [sym("i64->ptr"), sym("p")], [sym("trunc"), sym("i8"), 0n], sym("sz")]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("p")],
          0n,
          [sym("or"), [sym("shl"), sym("sz"), 8n], 16n]
        ],
        [sym("call-void"), "rt_w2s_rem_push_obj", sym("p")],
        [
          sym("let"),
          [[sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
          [
            sym("if"),
            [sym(">"), sym("ad"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("ent"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("tc-load"), sym("base")], 63424n],
                    [sym("shl"), [sym("-"), sym("ad"), 1n], 5n]
                  ]
                ],
                [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n, [sym("or"), sym("fl"), 2n]]
            ]
          ]
        ],
        [sym("ret"), sym("p")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_rem_push_obj",
      [[sym("obj"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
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
          [
            sym("let*"),
            [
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
            [sym("set!"), sym("buf"), sym("m")],
            [sym("tc-store"), sym("remset-buf"), sym("m")],
            [sym("tc-store"), sym("remset-cap"), sym("ncap")]
          ]
        ],
        [
          sym("storex"),
          sym("i64"),
          [sym("i64->ptr"), sym("buf")],
          sym("cnt"),
          8n,
          0n,
          [sym("or"), sym("obj"), 1n]
        ],
        [sym("tc-store"), sym("remset-count"), [sym("+"), sym("cnt"), 1n]]
      ]
    ]
  ];
}

/**
 * Returns Wave 2 Sandbox JIT export/symbol-table lookup, NUL-safe string builders,
 * code-chunk unpacking, W^X mmap helpers, and monotonic timestamp utilities.
 */
export function xaAirRtW2sJitHelpers(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2s_cstr_len",
      [[sym("p"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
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
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_cstr_eq",
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [
                sym("ca"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("a")], sym("i")]]
              ],
              [
                sym("cb"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("b")], sym("i")]]
              ]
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
      "rt_w2s_str_has_nul",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
          [sym("i"), sym("i64"), 0n]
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
                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("obj"), 16n]], sym("i")]
              ],
              0n
            ],
            [sym("ret"), 1n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_check_no_nul",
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
          sym("if"),
          [sym("!="), [sym("call"), "rt_w2s_str_has_nul", sym("s")], 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_str_from_buf",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("let"),
        [[sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]]],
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
      "rt_w2s_str_from_cstr",
      [[sym("p"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("call"), "rt_w2s_cstr_len", sym("p")]]],
        [sym("tailcall"), "rt_w2s_str_from_buf", sym("p"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_find_export",
      [[sym("tbl"), sym("i64")], [sym("name_cstr"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cur"), sym("ptr"), [sym("i64->ptr"), sym("tbl")]],
          [sym("name_p"), sym("ptr"), [sym("i64->ptr"), sym("name_cstr")]]
        ],
        [sym("if"), [sym("=="), sym("tbl"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), sym("cur"), 0n], 0n],
          [sym("ret"), [sym("i64->val"), 0n]]
        ],
        [
          sym("let"),
          [[sym("first"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("name_p"), 0n]]]],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let"),
              [[sym("nm"), sym("i64"), [sym("load"), sym("i64"), sym("cur"), 0n]]],
              [sym("if"), [sym("=="), sym("nm"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
              [
                sym("let"),
                [[sym("nm_p"), sym("ptr"), [sym("i64->ptr"), sym("nm")]]],
                [
                  sym("if"),
                  [sym("=="), sym("first"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("nm_p"), 0n]]],
                  [
                    sym("let"),
                    [[sym("i"), sym("i64"), 1n]],
                    [
                      sym("if"),
                      [sym("=="), sym("first"), 0n],
                      [sym("ret"), [sym("i64->val"), [sym("+"), [sym("load"), sym("i64"), sym("cur"), 8n], 4n]]]
                    ],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [
                        sym("let"),
                        [[sym("ch"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("nm_p"), sym("i")]]]],
                        [
                          sym("if"),
                          [sym("!="), sym("ch"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("name_p"), sym("i")]]],
                          [sym("break")]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("ch"), 0n],
                          [sym("ret"), [sym("i64->val"), [sym("+"), [sym("load"), sym("i64"), sym("cur"), 8n], 4n]]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur"), [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("cur")], 24n]]]
            ]
          ]
        ],
        [sym("ret"), [sym("i64->val"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jit_cache_cells",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_cache"]], 2n], 16n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_host_export_cached",
      [[sym("cell"), sym("i64")], [sym("name_cstr"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("slot"), sym("i64"), [sym("+"), [sym("call"), "rt_w2s_jit_cache_cells"], sym("cell")]],
          [sym("c"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]
        ],
        [sym("if"), [sym("!="), sym("c"), 0n], [sym("ret"), [sym("i64->val"), sym("c")]]],
        [
          sym("let"),
          [
            [
              sym("clo"),
              sym("val"),
              [sym("call"), "rt_find_export", [sym("sym-addr"), "xa_exports_table"], sym("name_cstr")]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("val->i64"), sym("clo")], 0n],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, [sym("val->i64"), sym("clo")]]
          ],
          [sym("ret"), sym("clo")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_jit_lookup_sym",
      [[sym("symtab"), sym("i64")], [sym("name_cstr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), sym("symtab")]],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [[sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
            [sym("if"), [sym("=="), sym("nm"), 0n], [sym("ret"), 0n]],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w2s_cstr_eq", sym("nm"), sym("name_cstr")], 0n],
              [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
            ],
            [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_build_jit_symalist",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let*"),
            [
              [sym("slot"), sym("i64"), [sym("call"), "rt_w2s_jit_cache_cells"]],
              [sym("c"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]
            ],
            [sym("if"), [sym("!="), sym("c"), 0n], [sym("ret"), [sym("i64->val"), sym("c")]]],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("tailcall"), "rt_w2s_symalist_heap"]
            ],
            [
              sym("let"),
              [[sym("p"), sym("i64"), [sym("call"), "rt_w2s_symalist_perm"]]],
              [sym("if"), [sym("=="), sym("p"), 0n], [sym("tailcall"), "rt_w2s_symalist_heap"]],
              [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, 0n, sym("p")],
                [sym("if"), sym("ok"), [sym("ret"), [sym("i64->val"), sym("p")]]],
                [sym("ret"), [sym("i64->val"), sym("old")]]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("tailcall"), "rt_w2s_symalist_heap"]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_symalist_perm",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), [sym("sym-addr"), "rt_jit_symtab"]], [sym("total"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], 0n],
          [
            sym("let"),
            [
              [
                sym("n"),
                sym("i64"),
                [sym("call"), "rt_w2s_cstr_len", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]
              ]
            ],
            [sym("if"), [sym("u>"), [sym("-"), sym("n"), 1n], 67108863n], [sym("ret"), 0n]],
            [
              sym("set!"),
              sym("total"),
              [sym("+"), sym("total"), [sym("+"), [sym("and"), [sym("+"), sym("n"), 24n], -8n], 48n]]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16n]]
        ],
        [sym("if"), [sym("=="), sym("total"), 0n], [sym("ret"), 7n]],
        [
          sym("let"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_perm_alloc_try", sym("total")]],
            [sym("acc"), sym("i64"), 7n]
          ],
          [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret"), 0n]],
          [sym("set!"), sym("cur"), [sym("sym-addr"), "rt_jit_symtab"]],
          [
            sym("while"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], 0n],
            [
              sym("let*"),
              [
                [sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                [sym("n"), sym("i64"), [sym("call"), "rt_w2s_cstr_len", sym("nm")]],
                [sym("sbytes"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 24n], -8n]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                [sym("pair"), sym("i64"), [sym("+"), sym("p"), sym("sbytes")]],
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pair")]]
              ],
              [sym("store"), sym("i64"), sym("sp"), 0n, [sym("or"), [sym("shl"), sym("sbytes"), 8n], 16n]],
              [sym("store"), sym("i64"), sym("sp"), 8n, sym("n")],
              [sym("store"), sym("i64"), sym("sp"), [sym("-"), sym("sbytes"), 8n], 0n],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
                [sym("i64->ptr"), sym("nm")],
                sym("n")
              ],
              [sym("store"), sym("i64"), sym("pp"), 0n, 6152n],
              [sym("store"), sym("i64"), sym("pp"), 8n, [sym("or"), sym("p"), 2n]],
              [
                sym("store"),
                sym("i64"),
                sym("pp"),
                16n,
                [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], 3n]
              ],
              [sym("store"), sym("i64"), sym("pp"), 24n, 6152n],
              [sym("store"), sym("i64"), sym("pp"), 32n, [sym("or"), sym("pair"), 1n]],
              [sym("store"), sym("i64"), sym("pp"), 40n, sym("acc")],
              [sym("set!"), sym("acc"), [sym("or"), [sym("+"), sym("pair"), 24n], 1n]],
              [sym("set!"), sym("p"), [sym("+"), sym("pair"), 48n]]
            ],
            [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16n]]
          ],
          [sym("ret"), sym("acc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_symalist_heap",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("acc"), sym("val"), [null]], [sym("cur"), sym("i64"), [sym("sym-addr"), "rt_jit_symtab"]]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
            [sym("if"), [sym("=="), sym("nm"), 0n], [sym("ret"), sym("acc")]],
            [
              sym("let*"),
              [
                [
                  sym("addr"),
                  sym("val"),
                  [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], 3n]]
                ],
                [sym("n"), sym("i64"), [sym("call"), "rt_w2s_cstr_len", sym("nm")]],
                [sym("sbytes"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 24n], -8n]],
                [sym("hp"), sym("i64"), [sym("hp-get")]],
                [sym("next"), sym("i64"), [sym("+"), [sym("+"), sym("hp"), sym("sbytes")], 48n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("u<="), [sym("-"), sym("n"), 1n], 67108863n],
                  [sym("u<="), sym("next"), [sym("hl-get")]]
                ],
                [
                  sym("let*"),
                  [
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
                    [sym("pair"), sym("i64"), [sym("+"), sym("hp"), sym("sbytes")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pair")]]
                  ],
                  [sym("hp-set"), sym("next")],
                  [sym("store"), sym("i64"), sym("sp"), 0n, [sym("or"), [sym("shl"), sym("sbytes"), 8n], 16n]],
                  [sym("store"), sym("i64"), sym("sp"), 8n, sym("n")],
                  [sym("store"), sym("i64"), sym("sp"), [sym("-"), sym("sbytes"), 8n], 0n],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("hp"), 16n]],
                    [sym("i64->ptr"), sym("nm")],
                    sym("n")
                  ],
                  [sym("store"), sym("i64"), sym("pp"), 0n, 6152n],
                  [sym("store"), sym("val"), sym("pp"), 8n, [sym("i64->val"), [sym("or"), sym("hp"), 2n]]],
                  [sym("store"), sym("val"), sym("pp"), 16n, sym("addr")],
                  [sym("store"), sym("i64"), sym("pp"), 24n, 6152n],
                  [sym("store"), sym("val"), sym("pp"), 32n, [sym("i64->val"), [sym("or"), sym("pair"), 1n]]],
                  [sym("store"), sym("val"), sym("pp"), 40n, sym("acc")],
                  [sym("set!"), sym("acc"), [sym("i64->val"), [sym("or"), [sym("+"), sym("pair"), 24n], 1n]]]
                ],
                [
                  sym("let*"),
                  [
                    [sym("s"), sym("val"), [sym("call"), "rt_w2s_str_from_buf", sym("nm"), sym("n")]],
                    [sym("entry"), sym("val"), [sym("call"), "rt_b_cons", sym("s"), sym("addr")]]
                  ],
                  [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("entry"), sym("acc")]]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16n]]
          ]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_apply_list",
      [[sym("clo"), sym("val")], [sym("args"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("clo")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [sym("tailcall"), "rt_w1s_apply", sym("clo"), sym("args"), 0n, 0n, 0n]
    ],
    [
      sym("routine"),
      "rt_w2s_unpack_chunks",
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
            [
              [
                sym("el"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 8n]
              ]
            ],
            [
              sym("set!"),
              sym("cur"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]
            ],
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
                      sym("let*"),
                      [
                        [sym("wide"), sym("i64"), [sym("and"), sym("cnt"), 4n]],
                        [sym("mid"), sym("i64"), [sym("and"), sym("cnt"), 2n]],
                        [sym("tail"), sym("i64"), [sym("+"), sym("wide"), sym("mid")]]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("wide"), 0n],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n, [sym("trunc"), sym("i32"), sym("v")]]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("mid"), 0n],
                        [
                          sym("store"),
                          sym("i16"),
                          [sym("i64->ptr"), [sym("+"), sym("p"), sym("wide")]],
                          0n,
                          [sym("trunc"), sym("i16"), [sym("shr"), sym("v"), [sym("shl"), sym("wide"), 3n]]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("cnt"), 1n], 0n],
                        [
                          sym("store"),
                          sym("i8"),
                          [sym("i64->ptr"), [sym("+"), sym("p"), sym("tail")]],
                          0n,
                          [sym("trunc"), sym("i8"), [sym("shr"), sym("v"), [sym("shl"), sym("tail"), 3n]]]
                        ]
                      ],
                      [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("cnt")]]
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
                [sym("ret"), -1n]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("!="), sym("cur"), 7n], [sym("!="), sym("p"), sym("dst_end")]],
          [sym("ret"), -1n]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_install_jit",
      [[sym("base"), sym("i64")], [sym("pkg"), sym("val")]],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cur"), sym("i64"), [sym("val->i64"), sym("pkg")]],
          [sym("fields"), sym("ptr"), [sym("alloca"), 48n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 6n],
          [sym("if"), [sym("!="), [sym("and"), sym("cur"), 7n], 1n], [sym("ret"), 0n, 0n, 0n, 0n]],
          [
            sym("let*"),
            [
              [sym("cell"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]]],
              [sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("cell"), 8n]]
            ],
            [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 0n], [sym("ret"), 0n, 0n, 0n, 0n]],
            [sym("storex"), sym("i64"), sym("fields"), sym("i"), 8n, 0n, [sym("sar"), sym("w"), 3n]],
            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), sym("cell"), 16n]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("cur"), 7n], 1n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n], 7n]
          ],
          [sym("ret"), 0n, 0n, 0n, 0n]
        ],
        [
          sym("let*"),
          [
            [sym("total"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 0n]],
            [sym("code"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 8n]],
            [sym("entry"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 16n]],
            [sym("exports"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 24n]],
            [sym("roots_lo"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 32n]],
            [sym("roots_hi"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 40n]],
            [sym("align_mask"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 65535n, 4095n]],
            [sym("data_lo"), sym("i64"), [sym("+"), sym("base"), sym("code")]],
            [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("total")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<="), sym("code"), 0n],
              [sym("u>"), sym("code"), 33488896n],
              [sym("u>"), sym("total"), 33554344n],
              [sym("u>"), sym("code"), sym("total")],
              [sym("!="), [sym("and"), sym("code"), sym("align_mask")], 0n],
              [sym("u>="), [sym("-"), sym("entry"), sym("base")], sym("code")],
              [sym("and"), [sym("=="), [sym("arch-id")], 1n], [sym("!="), [sym("and"), sym("entry"), 3n], 0n]],
              [
                sym("and"),
                [sym("!="), sym("exports"), 0n],
                [
                  sym("or"),
                  [sym("u<"), sym("exports"), sym("data_lo")],
                  [sym("u>"), sym("exports"), sym("end")],
                  [sym("u<"), [sym("-"), sym("end"), sym("exports")], 24n],
                  [sym("!="), [sym("and"), sym("exports"), 7n], 0n]
                ]
              ],
              [
                sym("and"),
                [sym("or"), [sym("!="), sym("roots_lo"), 0n], [sym("!="), sym("roots_hi"), 0n]],
                [
                  sym("or"),
                  [sym("u<"), sym("roots_lo"), sym("data_lo")],
                  [sym("u>"), sym("roots_lo"), sym("roots_hi")],
                  [sym("u>"), sym("roots_hi"), sym("end")],
                  [sym("!="), [sym("and"), [sym("or"), sym("roots_lo"), sym("roots_hi")], 7n], 0n]
                ]
              ]
            ],
            [sym("ret"), 0n, 0n, 0n, 0n]
          ],
          [
            sym("impl"),
            [
              sym("darwin"),
              [
                sym("let"),
                [
                  [sym("mj"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554344n]],
                  [
                    sym("chunks"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("mj"), 0n], [sym("u<"), sym("code"), 33488896n]],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [
                        sym("sys"),
                        sym("mmap"),
                        [sym("+"), sym("base"), sym("code")],
                        [sym("-"), 33488896n, sym("code")],
                        3n,
                        50n,
                        -1n,
                        0n
                      ],
                      [sym("+"), sym("base"), sym("code")]
                    ],
                    [sym("ret"), 0n, 0n, 0n, 0n]
                  ]
                ],
                [sym("call-void"), "rt_pal_jit_write_protect", 1n],
                [
                  sym("let"),
                  [
                    [
                      sym("urc"),
                      sym("i64"),
                      [sym("call"), "rt_w2s_unpack_chunks", sym("base"), sym("chunks"), sym("end")]
                    ]
                  ],
                  [sym("call-void"), "rt_pal_jit_write_protect", 0n],
                  [sym("if"), [sym("!="), sym("urc"), 0n], [sym("ret"), 0n, 0n, 0n, 0n]]
                ],
                [sym("call-void"), "rt_pal_jit_icache_invalidate", sym("base"), sym("code")],
                [
                  sym("if"),
                  [sym("=="), sym("mj"), 0n],
                  [
                    sym("if"),
                    [sym("<"), [sym("sys"), sym("mprotect"), sym("base"), sym("code"), 5n], 0n],
                    [sym("ret"), 0n, 0n, 0n, 0n]
                  ]
                ]
              ]
            ],
            [
              sym("portable"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554344n, sym("total")],
              [
                sym("let"),
                [
                  [
                    sym("chunks"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_w2s_unpack_chunks", sym("base"), sym("chunks"), sym("end")], 0n],
                  [sym("ret"), 0n, 0n, 0n, 0n]
                ]
              ],
              [sym("icache-flush"), sym("base"), sym("code")],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("mprotect"), sym("base"), sym("code"), 5n], 0n],
                [sym("ret"), 0n, 0n, 0n, 0n]
              ]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554408n, sym("roots_lo")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554416n, sym("roots_hi")],
          [sym("ret"), sym("entry"), sym("exports"), sym("roots_lo"), sym("roots_hi")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jit_mmap",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let"),
            [[sym("mj"), sym("i64"), [sym("call"), "rt_pal_jit_alloc", 33554432n]]],
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("mj"), 0n], [sym("u<="), sym("mj"), -4096n]],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("sys"), sym("mmap"), [sym("+"), sym("mj"), 33488896n], 65536n, 3n, 50n, -1n, 0n],
                    [sym("+"), sym("mj"), 33488896n]
                  ],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mj")], 33554344n, 1n],
                    [sym("ret"), sym("mj")]
                  ]
                ],
                [sym("sys-void"), sym("munmap"), sym("mj"), 33554432n]
              ]
            ]
          ]
        ],
        [sym("portable")]
      ],
      [
        sym("if"),
        [sym("=="), [sym("arch-id")], 0n],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 33554432n, 3n, 98n, -1n, 0n]]],
          [
            sym("if"),
            [sym("and"), [sym(">"), sym("m"), 0n], [sym("u<="), sym("m"), -4096n]],
            [sym("ret"), sym("m")]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("m2"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 33554432n, 3n, 34n, -1n, 0n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("m2"), 0n], [sym("u>"), sym("m2"), -4096n]],
          [sym("ret"), -1n]
        ],
        [sym("ret"), sym("m2")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_now_ns",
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
        [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 0n]],
            [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 8n]]
          ],
          [sym("ret"), [sym("+"), [sym("*"), sym("sec"), 1000000000n], sym("nsec")]]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 2 Sandbox GC-safe JIT result evacuation (cycle/sharing memoization, closure rejection)
 * and JIT mapping-chain cleanup routines so sandbox results survive code unmapping.
 */
export function xaAirRtW2sJevRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2s_jev_charge",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("left"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("left"), 0n],
          [
            sym("if"),
            [sym("u>="), sym("nbytes"), sym("left")],
            [sym("progn"), [sym("call-void"), "rt_w2s_jev_memo_end"], [sym("call-void"), "rt_sandbox_mem_err"]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 65528n]],
              0n,
              [sym("-"), sym("left"), sym("nbytes")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_depth_inc",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("d"),
            sym("i64"),
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n], 1n]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("d"), 256n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n, 0n],
            [sym("call-void"), "rt_w2s_jev_memo_end"],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_depth"]],
            [sym("ret")]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n, sym("d")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_depth_dec",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("d"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym(">"), sym("d"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]],
            0n,
            [sym("-"), sym("d"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_memo_end",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("ht"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n]
          ],
          [
            sym("hbytes"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736n]], 0n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736n]], 0n, 0n],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]], 0n, [null]],
        [sym("if"), [sym("!="), sym("ht"), 0n], [sym("sys-void"), sym("munmap"), sym("ht"), sym("hbytes")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_memo_sync",
      [[sym("ht"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("ep"),
            sym("i64"),
            [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("ep"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 32n]],
          [sym("ret")]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 0n]],
            [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 16n]],
            [sym("slots"), sym("i64"), [sym("+"), sym("ht"), 48n]],
            [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1n]],
            [
              sym("vv"),
              sym("val"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]], 0n]
            ],
            [sym("vv_p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("vv")], 5n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [sym("memset"), [sym("i64->ptr"), sym("slots")], 0n, [sym("shl"), sym("cap"), 4n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("vlen")],
            [
              sym("let*"),
              [
                [
                  sym("orig"),
                  sym("val"),
                  [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("vv_p")], [sym("shl"), sym("i"), 1n], 8n, 16n]
                ],
                [sym("ek"), sym("i64"), [sym("val->i64"), sym("orig")]],
                [sym("k"), sym("i64"), [sym("shr"), sym("ek"), 3n]],
                [
                  sym("j"),
                  sym("i64"),
                  [
                    sym("and"),
                    [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30n]], -7046029254386353131n],
                    sym("mask")
                  ]
                ]
              ],
              [
                sym("while"),
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], [sym("shl"), sym("j"), 4n]],
                  0n
                ],
                [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")]]
              ],
              [
                sym("let"),
                [[sym("off"), sym("i64"), [sym("shl"), sym("j"), 4n]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off"), sym("ek")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("slots")],
                  [sym("+"), sym("off"), 8n],
                  [sym("+"), sym("i"), 1n]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 32n, sym("ep")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_memo_get",
      [[sym("src_val"), sym("val")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("ht"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("ht"), 0n], [sym("ret"), [null], 0n]],
        [sym("call-void"), "rt_w2s_jev_memo_sync", sym("ht")],
        [
          sym("let*"),
          [
            [sym("key"), sym("i64"), [sym("val->i64"), sym("src_val")]],
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 0n]],
            [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1n]],
            [sym("k"), sym("i64"), [sym("shr"), sym("key"), 3n]],
            [
              sym("idx"),
              sym("i64"),
              [
                sym("and"),
                [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30n]], -7046029254386353131n],
                sym("mask")
              ]
            ],
            [sym("slots"), sym("i64"), [sym("+"), sym("ht"), 48n]]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let*"),
              [
                [sym("off"), sym("i64"), [sym("shl"), sym("idx"), 4n]],
                [sym("ek"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off")]]
              ],
              [sym("if"), [sym("=="), sym("ek"), 0n], [sym("ret"), [null], 0n]],
              [
                sym("if"),
                [sym("=="), sym("ek"), sym("key")],
                [
                  sym("let*"),
                  [
                    [
                      sym("sidx"),
                      sym("i64"),
                      [
                        sym("-"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], [sym("+"), sym("off"), 8n]],
                        1n
                      ]
                    ],
                    [
                      sym("vv"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]], 0n]
                    ]
                  ],
                  [
                    sym("ret"),
                    [
                      sym("loadx"),
                      sym("val"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vv")], 5n]],
                      [sym("+"), [sym("shl"), sym("sidx"), 1n], 1n],
                      8n,
                      16n
                    ],
                    1n
                  ]
                ]
              ],
              [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1n], sym("mask")]]
            ]
          ],
          [sym("ret"), [null], 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_memo_put",
      [[sym("src_val"), sym("val")], [sym("ev_val"), sym("val")]],
      sym("->"),
      null,
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("ht"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("ht"), 0n],
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4096n, 3n, 34n, -1n, 0n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n, 128n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n, 64n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("m")],
              32n,
              [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 40n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n, sym("m")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736n]], 0n, 4096n],
            [sym("set!"), sym("ht"), sym("m")],
            [
              sym("let*"),
              [
                [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", 1040n]],
                [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("i64"), sym("vpp"), 0n, [sym("or"), [sym("shl"), 1040n, 8n], 104n]],
              [sym("store"), sym("i64"), sym("vpp"), 8n, 128n],
              [
                sym("while"),
                [sym("<"), sym("i"), 128n],
                [sym("storex"), sym("val"), sym("vpp"), sym("i"), 8n, 16n, [null]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("store"),
                sym("val"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]],
                0n,
                [sym("i64->val"), [sym("or"), sym("vp"), 5n]]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 0n]],
            [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 8n]],
            [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 16n]],
            [sym("vcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 24n]]
          ],
          [
            sym("if"),
            [sym(">="), sym("vlen"), sym("vcap")],
            [
              sym("let*"),
              [
                [sym("nvcap"), sym("i64"), [sym("shl"), sym("vcap"), 1n]],
                [sym("nlen"), sym("i64"), [sym("shl"), sym("nvcap"), 1n]],
                [sym("ntot"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("nvcap"), 4n]]],
                [sym("nvp"), sym("i64"), [sym("call"), "rt_alloc", sym("ntot")]],
                [sym("nvpp"), sym("ptr"), [sym("i64->ptr"), sym("nvp")]],
                [
                  sym("old_vv"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]], 0n]
                ],
                [sym("old_p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("old_vv")], 5n]],
                [sym("copy_cnt"), sym("i64"), [sym("shl"), sym("vlen"), 1n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("i64"), sym("nvpp"), 0n, [sym("or"), [sym("shl"), sym("ntot"), 8n], 104n]],
              [sym("store"), sym("i64"), sym("nvpp"), 8n, sym("nlen")],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nlen")],
                [sym("storex"), sym("val"), sym("nvpp"), sym("i"), 8n, 16n, [null]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("i"), 0n],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("copy_cnt")],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), sym("nvp"), [sym("+"), 16n, [sym("shl"), sym("i"), 3n]]],
                  [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("old_p")], sym("i"), 8n, 16n]]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("store"),
                sym("val"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]],
                0n,
                [sym("i64->val"), [sym("or"), sym("nvp"), 5n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 24n, sym("nvcap")]
            ]
          ],
          [sym("call-void"), "rt_w2s_jev_memo_sync", sym("ht")],
          [
            sym("if"),
            [sym(">="), [sym("shl"), sym("cnt"), 1n], sym("cap")],
            [
              sym("let*"),
              [
                [
                  sym("old_bytes"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736n]], 0n]
                ],
                [sym("new_bytes"), sym("i64"), [sym("shl"), sym("old_bytes"), 1n]],
                [sym("new_cap"), sym("i64"), [sym("shl"), sym("cap"), 1n]],
                [sym("nmask"), sym("i64"), [sym("-"), sym("new_cap"), 1n]],
                [sym("nht"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("new_bytes"), 3n, 34n, -1n, 0n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("nht"), 0n], [sym("u>"), sym("nht"), -4096n]],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w2s_jev_memo_end"],
                  [sym("call-void"), "rt_gc_oom"],
                  [sym("ret")]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 0n, sym("new_cap")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 8n, sym("cnt")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 16n, sym("vlen")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("nht")],
                24n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 24n]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("nht")],
                32n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 32n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 40n, 0n],
              [
                sym("let"),
                [
                  [sym("oslots"), sym("i64"), [sym("+"), sym("ht"), 48n]],
                  [sym("nslots"), sym("i64"), [sym("+"), sym("nht"), 48n]],
                  [sym("i"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("cap")],
                  [
                    sym("let*"),
                    [
                      [sym("off"), sym("i64"), [sym("shl"), sym("i"), 4n]],
                      [sym("ek"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oslots")], sym("off")]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("ek"), 0n],
                      [
                        sym("let*"),
                        [
                          [
                            sym("ev"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oslots")], [sym("+"), sym("off"), 8n]]
                          ],
                          [sym("k"), sym("i64"), [sym("shr"), sym("ek"), 3n]],
                          [
                            sym("j"),
                            sym("i64"),
                            [
                              sym("and"),
                              [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30n]], -7046029254386353131n],
                              sym("nmask")
                            ]
                          ]
                        ],
                        [
                          sym("while"),
                          [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nslots")], [sym("shl"), sym("j"), 4n]],
                            0n
                          ],
                          [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1n], sym("nmask")]]
                        ],
                        [
                          sym("let"),
                          [[sym("noff"), sym("i64"), [sym("shl"), sym("j"), 4n]]],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nslots")], sym("noff"), sym("ek")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nslots")], [sym("+"), sym("noff"), 8n], sym("ev")]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ],
              [sym("sys-void"), sym("munmap"), sym("ht"), sym("old_bytes")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728n]], 0n, sym("nht")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736n]], 0n, sym("new_bytes")],
              [sym("set!"), sym("ht"), sym("nht")],
              [sym("set!"), sym("cap"), sym("new_cap")]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("sk"), sym("i64"), [sym("val->i64"), sym("src_val")]],
              [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1n]],
              [sym("k"), sym("i64"), [sym("shr"), sym("sk"), 3n]],
              [
                sym("idx"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30n]], -7046029254386353131n],
                  sym("mask")
                ]
              ],
              [sym("slots"), sym("i64"), [sym("+"), sym("ht"), 48n]],
              [
                sym("vv"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744n]], 0n]
              ],
              [sym("vp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("vv")], 5n]]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let*"),
                [
                  [sym("off"), sym("i64"), [sym("shl"), sym("idx"), 4n]],
                  [sym("ek"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off")]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("ek"), sym("sk")],
                  [
                    sym("let"),
                    [
                      [
                        sym("sidx"),
                        sym("i64"),
                        [
                          sym("-"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], [sym("+"), sym("off"), 8n]],
                          1n
                        ]
                      ]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), sym("vp"), [sym("+"), 24n, [sym("shl"), sym("sidx"), 4n]]],
                      [sym("val->i64"), sym("ev_val")]
                    ],
                    [sym("ret")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("ek"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), sym("vp"), [sym("+"), 16n, [sym("shl"), sym("vlen"), 4n]]],
                      sym("sk")
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), sym("vp"), [sym("+"), 24n, [sym("shl"), sym("vlen"), 4n]]],
                      [sym("val->i64"), sym("ev_val")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 16n, [sym("+"), sym("vlen"), 1n]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off"), sym("sk")],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("slots")],
                      [sym("+"), sym("off"), 8n],
                      [sym("+"), sym("vlen"), 1n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 8n, [sym("+"), sym("cnt"), 1n]],
                    [sym("ret")]
                  ]
                ],
                [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1n], sym("mask")]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_rawbox",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]],
          [sym("obj"), sym("i64"), [sym("-"), sym("w"), sym("tg")]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("u<"), sym("obj"), sym("lo")], [sym("u>="), sym("obj"), sym("hi")]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("let*"),
          [
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
            [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]
          ],
          [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
          [
            sym("let*"),
            [
              [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], sym("tg")]]
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("totb")],
            [
              sym("let"),
              [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), sym("tg")]]]],
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_tagbox1",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w2s_jev_depth_inc"],
      [
        sym("let*"),
        [
          [sym("w0"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("obj0"), sym("i64"), [sym("-"), sym("w0"), 5n]],
          [
            sym("in_jit"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
              1n,
              0n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("in_jit"), 0n],
          [
            sym("let*"),
            [
              [sym("hdr0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 0n]],
              [sym("totb"), sym("i64"), [sym("shr"), sym("hdr0"), 8n]]
            ],
            [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
            [
              sym("let*"),
              [
                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("dv"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("obj0")], sym("totb")],
              [sym("store"), sym("val"), [sym("i64->ptr"), sym("dst")], 8n, [null]],
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")],
              [
                sym("let*"),
                [
                  [sym("f0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 8n]],
                  [sym("f1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("f0"), sym("lo"), sym("hi")]]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("dv")], 5n], 8n],
                  [sym("val->i64"), sym("f1")]
                ],
                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                [sym("ret"), sym("dv")]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("f0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 8n]],
            [sym("f1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("f0"), sym("lo"), sym("hi")]],
            [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("val->i64"), sym("f1")],
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8n]]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("v")],
              [sym("call-void"), "rt_w2s_jev_depth_dec"],
              [sym("ret"), sym("v")]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("totb"),
                sym("i64"),
                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 8n]
              ]
            ],
            [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
            [
              sym("let*"),
              [
                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
              ],
              [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("totb")],
              [sym("call-void"), "rt_rem_slot", [sym("+"), sym("dst"), 8n], [sym("val->i64"), sym("f1")]],
              [
                sym("let"),
                [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]]],
                [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                [sym("ret"), sym("res")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_map",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w2s_jev_depth_inc"],
      [
        sym("let*"),
        [
          [sym("obj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
          [
            sym("in_jit"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
              1n,
              0n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("in_jit"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2s_jev_charge", 24n],
            [
              sym("let*"),
              [
                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("dv"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]]
              ],
              [sym("store"), sym("i64"), sym("dp"), 0n, 6312n],
              [
                sym("store"),
                sym("i64"),
                sym("dp"),
                8n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 8n]
              ],
              [sym("store"), sym("val"), sym("dp"), 16n, [null]],
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")],
              [
                sym("let*"),
                [
                  [sym("r0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 16n]],
                  [sym("r1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("r0"), sym("lo"), sym("hi")]]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("dv")], 5n], 16n],
                  [sym("val->i64"), sym("r1")]
                ],
                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                [sym("ret"), sym("dv")]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("r0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 16n]],
            [sym("r1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("r0"), sym("lo"), sym("hi")]],
            [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("val->i64"), sym("r1")],
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16n]]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("v")],
              [sym("call-void"), "rt_w2s_jev_depth_dec"],
              [sym("ret"), sym("v")]
            ]
          ],
          [sym("call-void"), "rt_w2s_jev_charge", 24n],
          [
            sym("let*"),
            [
              [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
              [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
            ],
            [sym("store"), sym("i64"), sym("dp"), 0n, 6312n],
            [
              sym("store"),
              sym("i64"),
              sym("dp"),
              8n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src")], 8n]
            ],
            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("dst"), 16n], [sym("val->i64"), sym("r1")]],
            [
              sym("let"),
              [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]]],
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
              [sym("call-void"), "rt_w2s_jev_depth_dec"],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_hnode",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w2s_jev_depth_inc"],
      [
        sym("let*"),
        [
          [sym("obj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
          [sym("hdr0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 0n]],
          [sym("totb"), sym("i64"), [sym("shr"), sym("hdr0"), 8n]],
          [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16n], 3n]],
          [
            sym("in_jit"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
              1n,
              0n
            ]
          ],
          [sym("dv"), sym("val"), sym("v")],
          [sym("cloned"), sym("i64"), 0n],
          [sym("k"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), sym("in_jit"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
            [
              sym("let*"),
              [
                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("dp"),
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("dp"),
                8n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nslots")],
                [sym("storex"), sym("val"), sym("dp"), sym("i"), 8n, 16n, [null]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]],
              [sym("set!"), sym("cloned"), 1n],
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("nslots")],
          [
            sym("let*"),
            [
              [sym("src_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              [
                sym("ov"),
                sym("val"),
                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src_i")], sym("k"), 8n, 16n]
              ],
              [sym("nv"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("ov"), sym("lo"), sym("hi")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("cloned"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("ov2"),
                    sym("val"),
                    [
                      sym("loadx"),
                      sym("val"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                      sym("k"),
                      8n,
                      16n
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("val->i64"), sym("nv")], [sym("val->i64"), sym("ov2")]],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                    [
                      sym("let*"),
                      [
                        [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("src2"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                        [sym("j"), sym("i64"), 0n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        sym("dp"),
                        0n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src2")], 0n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        sym("dp"),
                        8n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src2")], 8n]
                      ],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("nslots")],
                        [sym("storex"), sym("val"), sym("dp"), sym("j"), 8n, 16n, [null]],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ],
                      [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]],
                      [sym("set!"), sym("cloned"), 1n],
                      [sym("set!"), sym("j"), 0n],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("k")],
                        [
                          sym("let"),
                          [
                            [
                              sym("el_j"),
                              sym("val"),
                              [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src2")], sym("j"), 8n, 16n]
                            ],
                            [sym("dst_j"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5n]]
                          ],
                          [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), sym("dst_j"), 16n, [sym("*"), sym("j"), 8n]],
                            [sym("val->i64"), sym("el_j")]
                          ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("cloned"), 0n],
              [
                sym("let"),
                [[sym("dst_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5n]]],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), sym("dst_i"), 16n, [sym("*"), sym("k"), 8n]],
                  [sym("val->i64"), sym("nv")]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("in_jit"), 0n],
          [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
        ],
        [sym("call-void"), "rt_w2s_jev_depth_dec"],
        [sym("ret"), sym("dv")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_vec",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w2s_jev_depth_inc"],
      [
        sym("let*"),
        [
          [sym("obj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 8n]],
          [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
          [
            sym("in_jit"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
              1n,
              0n
            ]
          ],
          [sym("dv"), sym("val"), sym("v")],
          [sym("cloned"), sym("i64"), 0n],
          [sym("k"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), sym("in_jit"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
            [
              sym("let*"),
              [
                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("i64"), sym("dp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
              [sym("store"), sym("i64"), sym("dp"), 8n, sym("n")],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("storex"), sym("val"), sym("dp"), sym("i"), 8n, 16n, [null]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]],
              [sym("set!"), sym("cloned"), 1n],
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("n")],
          [
            sym("let*"),
            [
              [sym("src_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
              [
                sym("ov"),
                sym("val"),
                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src_i")], sym("k"), 8n, 16n]
              ],
              [sym("nv"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("ov"), sym("lo"), sym("hi")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("cloned"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("ov2"),
                    sym("val"),
                    [
                      sym("loadx"),
                      sym("val"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                      sym("k"),
                      8n,
                      16n
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("val->i64"), sym("nv")], [sym("val->i64"), sym("ov2")]],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                    [
                      sym("let*"),
                      [
                        [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("src2"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                        [sym("j"), sym("i64"), 0n]
                      ],
                      [sym("store"), sym("i64"), sym("dp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
                      [sym("store"), sym("i64"), sym("dp"), 8n, sym("n")],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("n")],
                        [sym("storex"), sym("val"), sym("dp"), sym("j"), 8n, 16n, [null]],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ],
                      [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5n]]],
                      [sym("set!"), sym("cloned"), 1n],
                      [sym("set!"), sym("j"), 0n],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("k")],
                        [
                          sym("let"),
                          [
                            [
                              sym("el_j"),
                              sym("val"),
                              [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src2")], sym("j"), 8n, 16n]
                            ],
                            [sym("dst_j"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5n]]
                          ],
                          [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), sym("dst_j"), 16n, [sym("*"), sym("j"), 8n]],
                            [sym("val->i64"), sym("el_j")]
                          ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("cloned"), 0n],
              [
                sym("let"),
                [[sym("dst_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5n]]],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), sym("dst_i"), 16n, [sym("*"), sym("k"), 8n]],
                  [sym("val->i64"), sym("nv")]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("in_jit"), 0n],
          [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
        ],
        [sym("call-void"), "rt_w2s_jev_depth_dec"],
        [sym("ret"), sym("dv")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_pair_mark_clean",
      [[sym("v"), sym("val")], [sym("clean_cnt"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("p"), sym("val"), sym("v")], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("clean_cnt")],
          [sym("call-void"), "rt_w2s_jev_memo_put", sym("p"), sym("p")],
          [
            sym("set!"),
            sym("p"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("p")], 1n]], 16n]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ],
      [sym("call-void"), "rt_w2s_jev_depth_dec"],
      [sym("ret"), sym("v")]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_pair_copy_prefix",
      [[sym("v"), sym("val")], [sym("clean_cnt"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("val")],
      [
        sym("let"),
        [
          [sym("head_res"), sym("val"), [null]],
          [sym("prev"), sym("val"), [null]],
          [sym("p"), sym("val"), sym("v")],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("clean_cnt")],
          [sym("call-void"), "rt_w2s_jev_charge", 24n],
          [
            sym("let*"),
            [
              [
                sym("hd"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("p")], 1n]], 8n]
              ],
              [sym("nc"), sym("val"), [sym("call"), "rt_b_cons", sym("hd"), [null]]]
            ],
            [sym("call-void"), "rt_w2s_jev_memo_put", sym("p"), sym("nc")],
            [
              sym("set!"),
              sym("p"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("p")], 1n]], 16n]
            ],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("prev")], 7n],
              [sym("set!"), sym("head_res"), sym("nc")],
              [
                sym("call-void"),
                "rt_rem_slot",
                [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1n], 16n],
                [sym("val->i64"), sym("nc")]
              ]
            ],
            [sym("set!"), sym("prev"), sym("nc")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("head_res"), sym("prev")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_pair_finish_prefix",
      [[sym("v"), sym("val")], [sym("clean_cnt"), sym("i64")], [sym("tail"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("head_res"), sym("val"), [null]], [sym("prev"), sym("val"), [null]]],
        [
          sym("let-mv"),
          [[sym("hp"), sym("val")], [sym("pv"), sym("val")]],
          [sym("call"), "rt_w2s_jev_pair_copy_prefix", sym("v"), sym("clean_cnt")],
          [sym("set!"), sym("head_res"), sym("hp")],
          [sym("set!"), sym("prev"), sym("pv")]
        ],
        [
          sym("if"),
          [sym("=="), [sym("val->i64"), sym("prev")], 7n],
          [sym("set!"), sym("head_res"), sym("tail")],
          [
            sym("call-void"),
            "rt_rem_slot",
            [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1n], 16n],
            [sym("val->i64"), sym("tail")]
          ]
        ],
        [sym("call-void"), "rt_w2s_jev_depth_dec"],
        [sym("ret"), sym("head_res")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_pair",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w2s_jev_depth_inc"],
      [
        sym("let"),
        [
          [sym("cur"), sym("val"), sym("v")],
          [sym("clean_cnt"), sym("i64"), 0n],
          [sym("dirty_has_eh"), sym("i64"), 0n],
          [sym("first_eh"), sym("val"), [null]]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [
            sym("let"),
            [[sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]]],
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("obj"), sym("lo")], [sym("u<"), sym("obj"), sym("hi")]],
              [sym("break")]
            ],
            [
              sym("let-mv"),
              [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
              [sym("call"), "rt_w2s_jev_memo_get", sym("cur")],
              [
                sym("if"),
                [sym("!="), sym("hit"), 0n],
                [
                  sym("if"),
                  [sym("=="), [sym("val->i64"), sym("cached")], [sym("val->i64"), sym("cur")]],
                  [sym("tailcall"), "rt_w2s_jev_pair_mark_clean", sym("v"), sym("clean_cnt")],
                  [sym("tailcall"), "rt_w2s_jev_pair_finish_prefix", sym("v"), sym("clean_cnt"), sym("cached")]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8n]],
                [sym("eh"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("hd"), sym("lo"), sym("hi")]],
                [
                  sym("hd2"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("val->i64"), sym("eh")], [sym("val->i64"), sym("hd2")]],
                [
                  sym("progn"),
                  [sym("set!"), sym("first_eh"), sym("eh")],
                  [sym("set!"), sym("dirty_has_eh"), 1n],
                  [sym("break")]
                ]
              ],
              [sym("set!"), sym("clean_cnt"), [sym("+"), sym("clean_cnt"), 1n]],
              [
                sym("set!"),
                sym("cur"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [
            sym("let"),
            [[sym("acc"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("cur"), sym("lo"), sym("hi")]]],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("acc")], [sym("val->i64"), sym("cur")]],
              [sym("tailcall"), "rt_w2s_jev_pair_mark_clean", sym("v"), sym("clean_cnt")],
              [sym("tailcall"), "rt_w2s_jev_pair_finish_prefix", sym("v"), sym("clean_cnt"), sym("acc")]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("head_res"), sym("val"), [null]], [sym("prev"), sym("val"), [null]]],
          [
            sym("let-mv"),
            [[sym("hp"), sym("val")], [sym("pv"), sym("val")]],
            [sym("call"), "rt_w2s_jev_pair_copy_prefix", sym("v"), sym("clean_cnt")],
            [sym("set!"), sym("head_res"), sym("hp")],
            [sym("set!"), sym("prev"), sym("pv")]
          ],
          [
            sym("if"),
            [sym("!="), sym("dirty_has_eh"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2s_jev_charge", 24n],
              [
                sym("let"),
                [[sym("nc"), sym("val"), [sym("call"), "rt_b_cons", sym("first_eh"), [null]]]],
                [sym("call-void"), "rt_w2s_jev_memo_put", sym("cur"), sym("nc")],
                [
                  sym("if"),
                  [sym("=="), [sym("val->i64"), sym("prev")], 7n],
                  [sym("set!"), sym("head_res"), sym("nc")],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1n], 16n],
                    [sym("val->i64"), sym("nc")]
                  ]
                ],
                [sym("set!"), sym("prev"), sym("nc")],
                [
                  sym("set!"),
                  sym("cur"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                ]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [
              sym("let-mv"),
              [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
              [sym("call"), "rt_w2s_jev_memo_get", sym("cur")],
              [
                sym("if"),
                [sym("!="), sym("hit"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("prev")], 7n],
                    [sym("set!"), sym("head_res"), sym("cached")],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1n], 16n],
                      [sym("val->i64"), sym("cached")]
                    ]
                  ],
                  [sym("call-void"), "rt_w2s_jev_depth_dec"],
                  [sym("ret"), sym("head_res")]
                ]
              ]
            ],
            [sym("call-void"), "rt_w2s_jev_charge", 24n],
            [
              sym("let"),
              [[sym("nc"), sym("val"), [sym("call"), "rt_b_cons", [null], [null]]]],
              [sym("call-void"), "rt_w2s_jev_memo_put", sym("cur"), sym("nc")],
              [
                sym("if"),
                [sym("=="), [sym("val->i64"), sym("prev")], 7n],
                [sym("set!"), sym("head_res"), sym("nc")],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1n], 16n],
                  [sym("val->i64"), sym("nc")]
                ]
              ],
              [sym("set!"), sym("prev"), sym("nc")],
              [
                sym("let*"),
                [
                  [
                    sym("hd"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                  ],
                  [sym("eh"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("hd"), sym("lo"), sym("hi")]]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("nc")], 1n], 8n],
                  [sym("val->i64"), sym("eh")]
                ],
                [
                  sym("set!"),
                  sym("cur"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("acc"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("cur"), sym("lo"), sym("hi")]]],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("prev")], 7n],
              [sym("set!"), sym("head_res"), sym("acc")],
              [
                sym("call-void"),
                "rt_rem_slot",
                [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1n], 16n],
                [sym("val->i64"), sym("acc")]
              ]
            ],
            [sym("call-void"), "rt_w2s_jev_depth_dec"],
            [sym("ret"), sym("head_res")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jev_rec",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("w"), 7n]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [
              sym("bud"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472n]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("bud"), 0n],
            [
              sym("let"),
              [[sym("nb"), sym("i64"), [sym("-"), sym("bud"), 1n]]],
              [
                sym("if"),
                [sym("<="), sym("nb"), 0n],
                [sym("progn"), [sym("call-void"), "rt_w2s_jev_memo_end"], [sym("call-void"), "rt_sandbox_mem_err"]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472n]], 0n, sym("nb")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 4n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2s_jev_memo_end"],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_clo_jit"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("w"), sym("tg")]],
            [
              sym("in_jit"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("u>="), sym("obj"), sym("lo")], [sym("u<"), sym("obj"), sym("hi")]],
                1n,
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 3n],
            [
              sym("let*"),
              [
                [sym("sv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8n]],
                [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sv")], 2n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), sym("in_jit"), 0n],
                  [sym("and"), [sym("u>="), sym("so"), sym("lo")], [sym("u<"), sym("so"), sym("hi")]]
                ],
                [
                  sym("progn"),
                  [
                    sym("let-mv"),
                    [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                    [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                    [sym("if"), [sym("!="), sym("hit"), 0n], [sym("ret"), sym("cached")]]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
                      [sym("chgb"), sym("i64"), [sym("+"), 32n, [sym("and"), [sym("+"), sym("slen"), 24n], -8n]]]
                    ],
                    [sym("call-void"), "rt_w2s_jev_charge", sym("chgb")],
                    [
                      sym("let"),
                      [[sym("res"), sym("val"), [sym("call"), "rt_b_string_to_symbol", sym("sv")]]],
                      [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                      [sym("ret"), sym("res")]
                    ]
                  ]
                ]
              ],
              [sym("ret"), sym("v")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 6n],
            [
              sym("progn"),
              [sym("if"), [sym("=="), sym("in_jit"), 0n], [sym("ret"), sym("v")]],
              [
                sym("let-mv"),
                [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                [sym("if"), [sym("!="), sym("hit"), 0n], [sym("ret"), sym("cached")]]
              ],
              [sym("tailcall"), "rt_w2s_jev_rawbox", sym("v"), sym("lo"), sym("hi")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 2n],
            [
              sym("progn"),
              [sym("if"), [sym("=="), sym("in_jit"), 0n], [sym("ret"), sym("v")]],
              [
                sym("let-mv"),
                [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                [sym("if"), [sym("!="), sym("hit"), 0n], [sym("ret"), sym("cached")]]
              ],
              [
                sym("let*"),
                [
                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
                  [sym("chgb"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 24n], -8n]]
                ],
                [sym("call-void"), "rt_w2s_jev_charge", sym("chgb")],
                [
                  sym("let"),
                  [
                    [
                      sym("res"),
                      sym("val"),
                      [sym("call"), "rt_w2s_str_from_buf", [sym("+"), sym("obj"), 16n], sym("slen")]
                    ]
                  ],
                  [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                  [sym("ret"), sym("res")]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 1n],
            [
              sym("progn"),
              [
                sym("let-mv"),
                [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                [sym("if"), [sym("!="), sym("hit"), 0n], [sym("ret"), sym("cached")]]
              ],
              [sym("tailcall"), "rt_w2s_jev_pair", sym("v"), sym("lo"), sym("hi")]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("let"),
              [
                [
                  sym("sub"),
                  sym("i64"),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sub"), 56n],
                  [sym("=="), sym("sub"), 72n],
                  [sym("=="), sym("sub"), 88n],
                  [sym("=="), sym("sub"), 136n],
                  [sym("=="), sym("sub"), 184n],
                  [sym("=="), sym("sub"), 208n],
                  [sym("=="), sym("sub"), 216n],
                  [sym("=="), sym("sub"), 248n]
                ],
                [
                  sym("progn"),
                  [sym("if"), [sym("=="), sym("in_jit"), 0n], [sym("ret"), sym("v")]],
                  [
                    sym("let-mv"),
                    [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                    [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                    [sym("if"), [sym("!="), sym("hit"), 0n], [sym("ret"), sym("cached")]]
                  ],
                  [sym("tailcall"), "rt_w2s_jev_rawbox", sym("v"), sym("lo"), sym("hi")]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sub"), 104n],
                  [sym("=="), sym("sub"), 232n],
                  [sym("=="), sym("sub"), 168n],
                  [sym("=="), sym("sub"), 40n],
                  [sym("=="), sym("sub"), 120n],
                  [sym("=="), sym("sub"), 152n],
                  [sym("=="), sym("sub"), 176n],
                  [sym("=="), sym("sub"), 200n]
                ],
                [
                  sym("progn"),
                  [
                    sym("let-mv"),
                    [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                    [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                    [sym("if"), [sym("!="), sym("hit"), 0n], [sym("ret"), sym("cached")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 104n],
                    [sym("tailcall"), "rt_w2s_jev_vec", sym("v"), sym("lo"), sym("hi")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [sym("tailcall"), "rt_w2s_jev_hnode", sym("v"), sym("lo"), sym("hi")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 168n],
                    [sym("tailcall"), "rt_w2s_jev_map", sym("v"), sym("lo"), sym("hi")]
                  ],
                  [sym("tailcall"), "rt_w2s_jev_tagbox1", sym("v"), sym("lo"), sym("hi")]
                ]
              ]
            ]
          ],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_jit_evacuate_val",
      [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("w"), 7n]],
          [sym("ret"), sym("v")]
        ],
        [
          sym("let"),
          [[sym("res"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("v"), sym("lo"), sym("hi")]]],
          [sym("call-void"), "rt_w2s_jev_memo_end"],
          [sym("ret"), sym("res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_cleanup_jit_chain",
      [[sym("stop_node"), sym("i64")], [sym("kept_in"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]], [sym("kept"), sym("val"), sym("kept_in")]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [
                sym("node"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("node"), 0n], [sym("=="), sym("node"), sym("stop_node")]],
              [sym("break")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528n]], 0n, 0n],
            [
              sym("set!"),
              sym("kept"),
              [sym("call"), "rt_jit_evacuate_val", sym("kept"), sym("node"), [sym("+"), sym("node"), 33554432n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("nxt"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("nxt")],
              [sym("sys-void"), sym("munmap"), sym("node"), 33554432n]
            ]
          ]
        ],
        [sym("ret"), sym("kept")]
      ]
    ]
  ];
}

/**
 * Returns Wave 2 Sandbox capability CSV parsing, W^X xa-jit-call, in-process xa-jit-sandbox
 * execution, CLI JIT runner, and xa-jit-sandbox-stats reporting routines.
 */
export function xaAirRtW2sSbRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_sb_parse_cap_tok",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("buf")]]],
        [
          sym("if"),
          [sym("=="), sym("n"), 2n],
          [
            sym("let"),
            [
              [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]]],
              [sym("c1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1n]]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("=="), sym("c0"), 105n], [sym("=="), sym("c1"), 111n]],
              [sym("ret"), 1n]
            ],
            [
              sym("if"),
              [sym("and"), [sym("=="), sym("c0"), 102n], [sym("=="), sym("c1"), 115n]],
              [sym("ret"), 6n]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), 3n],
          [
            sym("let"),
            [
              [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]]],
              [sym("c1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1n]]],
              [sym("c2"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2n]]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("c0"), 110n],
                [sym("=="), sym("c1"), 101n],
                [sym("=="), sym("c2"), 116n]
              ],
              [sym("ret"), 8n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("c0"), 106n],
                [sym("=="), sym("c1"), 105n],
                [sym("=="), sym("c2"), 116n]
              ],
              [sym("ret"), 0n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("c0"), 102n],
                [sym("=="), sym("c1"), 102n],
                [sym("=="), sym("c2"), 105n]
              ],
              [sym("ret"), 0n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("c0"), 116n],
                [sym("=="), sym("c1"), 114n],
                [sym("=="), sym("c2"), 121n]
              ],
              [sym("ret"), 128n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("c0"), 100n],
                [sym("=="), sym("c1"), 121n],
                [sym("=="), sym("c2"), 110n]
              ],
              [sym("ret"), 256n]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), 4n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]], 101n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1n]], 120n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2n]], 101n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 3n]], 99n]
            ],
            [sym("ret"), 16n],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), 5n],
          [
            sym("progn"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]], 102n],
                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1n]], 115n],
                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2n]], 45n],
                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 3n]], 114n]
              ],
              [
                sym("let"),
                [[sym("c4"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 4n]]]],
                [sym("if"), [sym("=="), sym("c4"), 111n], [sym("ret"), 2n]],
                [sym("if"), [sym("=="), sym("c4"), 119n], [sym("ret"), 6n]]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), 6n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0n]], 97n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1n]], 99n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2n]], 116n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 3n]], 111n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 4n]], 114n],
              [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 5n]], 115n]
            ],
            [sym("ret"), 32n]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_sb_is_all_str",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("slen"), 1n],
            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 16n]], 42n]
          ],
          [sym("ret"), 191n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("slen"), 3n],
            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 16n]], 97n],
            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 17n]], 108n],
            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 18n]], 108n]
          ],
          [sym("ret"), 191n]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_sb_parse_str_csv",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
          [sym("base_p"), sym("i64"), [sym("+"), sym("obj"), 16n]],
          [sym("i"), sym("i64"), 0n],
          [sym("mask"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("slen")],
          [
            sym("let"),
            [[sym("start"), sym("i64"), sym("i")]],
            [
              sym("while"),
              [
                sym("and"),
                [sym("<"), sym("i"), sym("slen")],
                [
                  sym("!="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("i")]],
                  44n
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("set!"),
              sym("mask"),
              [
                sym("or"),
                sym("mask"),
                [
                  sym("call"),
                  "rt_sb_parse_cap_tok",
                  [sym("+"), sym("base_p"), sym("start")],
                  [sym("-"), sym("i"), sym("start")]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("mask")]
      ]
    ],
    [
      sym("routine"),
      "rt_sb_parse_caps",
      [[sym("caps"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("caps")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), 0n]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 2n], [sym("=="), sym("tg"), 3n]],
          [
            sym("let*"),
            [
              [
                sym("sv"),
                sym("val"),
                [
                  sym("if"),
                  [sym("=="), sym("tg"), 2n],
                  sym("caps"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3n]], 8n]
                ]
              ],
              [sym("allm"), sym("i64"), [sym("call"), "rt_w2s_sb_is_all_str", sym("sv")]]
            ],
            [sym("if"), [sym("!="), sym("allm"), 0n], [sym("ret"), sym("allm")]],
            [sym("tailcall"), "rt_w2s_sb_parse_str_csv", sym("sv")]
          ]
        ],
        [sym("if"), [sym("!="), sym("tg"), 1n], [sym("ret"), 0n]],
        [
          sym("let"),
          [
            [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 8n]],
            [sym("tl"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]], 16n]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("val->i64"), sym("tl")], 7n],
            [
              sym("let*"),
              [
                [sym("hw"), sym("i64"), [sym("val->i64"), sym("hd")]],
                [sym("htg"), sym("i64"), [sym("and"), sym("hw"), 7n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("htg"), 2n], [sym("=="), sym("htg"), 3n]],
                [
                  sym("let*"),
                  [
                    [
                      sym("sv"),
                      sym("val"),
                      [
                        sym("if"),
                        [sym("=="), sym("htg"), 2n],
                        sym("hd"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("hw"), 3n]], 8n]
                      ]
                    ],
                    [sym("allm"), sym("i64"), [sym("call"), "rt_w2s_sb_is_all_str", sym("sv")]]
                  ],
                  [sym("if"), [sym("!="), sym("allm"), 0n], [sym("ret"), sym("allm")]],
                  [
                    sym("ret"),
                    [
                      sym("call"),
                      "rt_sb_parse_cap_tok",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("sv")], 2n], 16n],
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("sv")], 2n]], 8n]
                    ]
                  ]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("cur"), sym("val"), sym("caps")], [sym("mask"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
              [
                sym("let*"),
                [
                  [
                    sym("el"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                  ],
                  [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]],
                  [sym("etg"), sym("i64"), [sym("and"), sym("ew"), 7n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("etg"), 2n], [sym("=="), sym("etg"), 3n]],
                  [
                    sym("let"),
                    [
                      [
                        sym("sv"),
                        sym("val"),
                        [
                          sym("if"),
                          [sym("=="), sym("etg"), 2n],
                          sym("el"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 3n]], 8n]
                        ]
                      ]
                    ],
                    [
                      sym("set!"),
                      sym("mask"),
                      [
                        sym("or"),
                        sym("mask"),
                        [
                          sym("call"),
                          "rt_sb_parse_cap_tok",
                          [sym("+"), [sym("-"), [sym("val->i64"), sym("sv")], 2n], 16n],
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("sv")], 2n]], 8n]
                        ]
                      ]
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
            [sym("ret"), sym("mask")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_xa_jit_call",
      [[sym("forms"), sym("val")], [sym("fn_name"), sym("val")], [sym("args"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_jitcall"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn_name")], 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [sym("call-void"), "rt_w2s_check_no_nul", sym("fn_name")],
      [
        sym("let"),
        [
          [
            sym("comp_clo"),
            sym("val"),
            [
              sym("call"),
              "rt_w2s_host_export_cached",
              8n,
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_comp"]], 2n], 16n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("val->i64"), sym("comp_clo")], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_nojit"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("sb0"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
            [
              sym("saved_jrs"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
            ],
            [
              sym("saved_jre"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
            ],
            [
              sym("saved_exp"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n]
            ],
            [
              sym("saved_ini"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n]
            ],
            [
              sym("saved_480"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n]
            ],
            [
              sym("saved_488"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n]
            ],
            [
              sym("saved_chain"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
            ],
            [sym("jit_buf"), sym("i64"), [sym("call"), "rt_w2s_jit_acquire"]]
          ],
          [
            sym("if"),
            [sym("<="), sym("jit_buf"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554352n]],
            0n,
            [sym("if"), [sym("=="), sym("sb0"), 3n], 1n, 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554360n]],
            0n,
            sym("saved_jrs")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554368n]],
            0n,
            sym("saved_jre")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554376n]],
            0n,
            sym("saved_exp")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554384n]],
            0n,
            sym("saved_ini")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554392n]],
            0n,
            sym("saved_480")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554400n]],
            0n,
            sym("saved_488")
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554408n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554416n]], 0n, 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554424n]],
            0n,
            sym("saved_chain")
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("jit_buf")],
          [
            sym("let*"),
            [
              [sym("symalist"), sym("val"), [sym("call"), "rt_build_jit_symalist"]],
              [
                sym("cargs"),
                sym("val"),
                [
                  sym("call"),
                  "rt_b_cons",
                  sym("forms"),
                  [
                    sym("call"),
                    "rt_b_cons",
                    sym("symalist"),
                    [sym("call"), "rt_b_cons", [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3n]], [null]]
                  ]
                ]
              ],
              [sym("pkg"), sym("val"), [sym("call"), "rt_apply_list", sym("comp_clo"), sym("cargs")]]
            ],
            [
              sym("let-mv"),
              [
                [sym("init_fn"), sym("i64")],
                [sym("jit_exp"), sym("i64")],
                [sym("r_start"), sym("i64")],
                [sym("r_end"), sym("i64")]
              ],
              [sym("call"), "rt_w2s_install_jit", sym("jit_buf"), sym("pkg")],
              [
                sym("if"),
                [sym("=="), sym("init_fn"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("saved_chain")],
                  [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("saved_ct"), sym("i64"), [sym("tc-load"), sym("catch-top")]],
                  [
                    sym("saved_224"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 224n]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("saved_ct"), 0n],
                  [
                    sym("let"),
                    [[sym("rec"), sym("i64"), [sym("+"), sym("saved_ct"), 32n]]],
                    [
                      sym("if"),
                      [sym("=="), sym("rec"), [sym("+"), sym("tc"), 63392n]],
                      [sym("set!"), sym("rec"), [sym("+"), sym("tc"), 66624n]],
                      [
                        sym("if"),
                        [sym("u>="), sym("rec"), [sym("+"), sym("tc"), 69632n]],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("saved_chain")],
                          [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                          [sym("call-void"), "rt_err_catch_depth"],
                          [sym("ret"), [null]]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rec")]]],
                      [sym("store"), sym("i64"), sym("rp"), 0n, sym("saved_ct")],
                      [sym("store"), sym("i64"), sym("rp"), 8n, [sym("fp-get")]],
                      [sym("store"), sym("i64"), sym("rp"), 16n, [sym("ptr->i64"), [sym("alloca"), 8n]]],
                      [sym("store"), sym("i64"), sym("rp"), 24n, [sym("sym-addr"), "rt_bad_ret"]],
                      [sym("tc-store"), sym("catch-top"), sym("rec")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("saved_480"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n, sym("saved_jrs")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n, sym("saved_jre")]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, sym("r_start")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, sym("r_end")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, sym("jit_exp")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, sym("init_fn")],
                [
                  sym("let"),
                  [
                    [
                      sym("_init_ign"),
                      sym("val"),
                      [sym("call-rt"), "rt_jit_invoke_tramp", sym("init_fn"), 0n, 0n, 0n, 0n, 0n, 0n]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("fn_clo"),
                        sym("val"),
                        [
                          sym("call"),
                          "rt_find_export",
                          sym("jit_exp"),
                          [sym("+"), [sym("-"), [sym("val->i64"), sym("fn_name")], 2n], 16n]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("val->i64"), sym("fn_clo")], 0n],
                      [
                        sym("progn"),
                        [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 224n]], 0n, sym("saved_224")],
                        [sym("tc-store"), sym("mv-count"), 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, sym("saved_jrs")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, sym("saved_jre")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, sym("saved_exp")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, sym("saved_ini")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n, sym("saved_480")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n, sym("saved_488")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("saved_chain")],
                        [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_notfound"]],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("raw_res"), sym("val"), [sym("call"), "rt_apply_list", sym("fn_clo"), sym("args")]]],
                      [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 224n]], 0n, sym("saved_224")],
                      [sym("tc-store"), sym("mv-count"), 0n],
                      [
                        sym("let*"),
                        [
                          [
                            sym("ev_res"),
                            sym("val"),
                            [
                              sym("call"),
                              "rt_jit_evacuate_val",
                              sym("raw_res"),
                              sym("jit_buf"),
                              [sym("+"), sym("jit_buf"), 33554432n]
                            ]
                          ],
                          [sym("stash0"), sym("val"), [sym("tc-load"), sym("root-stash")]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), [sym("val->i64"), sym("stash0")], 7n],
                          [
                            sym("tc-store"),
                            sym("root-stash"),
                            [
                              sym("call"),
                              "rt_jit_evacuate_val",
                              sym("stash0"),
                              sym("jit_buf"),
                              [sym("+"), sym("jit_buf"), 33554432n]
                            ]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, sym("saved_jrs")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, sym("saved_jre")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, sym("saved_exp")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, sym("saved_ini")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n, sym("saved_480")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n, sym("saved_488")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("saved_chain")],
                        [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                        [sym("ret"), sym("ev_res")]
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
      "rt_w2s_jit_cli_cleanup",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("node"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("node"), 0n],
            [
              sym("=="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352n]], 0n],
              2n
            ]
          ],
          [
            sym("progn"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554360n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554368n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554384n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554392n]], 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554400n]], 0n]
            ],
            [
              sym("let"),
              [
                [
                  sym("nxt"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("nxt")],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
                  0n
                ],
                [sym("sys-void"), sym("munmap"), sym("node"), 33554432n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jit_cli_exec",
      [[sym("forms"), sym("val")], [sym("call_name_cstr"), sym("i64")], [sym("call_args"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("comp_clo"),
            sym("val"),
            [
              sym("call"),
              "rt_w2s_host_export_cached",
              8n,
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_comp"]], 2n], 16n]
            ]
          ],
          [sym("dem_clo"), sym("val"), [sym("i64->val"), 0n]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("val->i64"), sym("comp_clo")], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_nojit"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("call_name_cstr"), 0n],
          [
            sym("set!"),
            sym("dem_clo"),
            [
              sym("call"),
              "rt_find_export",
              [sym("sym-addr"), "xa_exports_table"],
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_dem"]], 2n], 16n]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [
              sym("saved_jrs"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
            ],
            [
              sym("saved_jre"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
            ],
            [
              sym("saved_exp"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n]
            ],
            [
              sym("saved_ini"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n]
            ],
            [
              sym("saved_480"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n]
            ],
            [
              sym("saved_488"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n]
            ],
            [
              sym("saved_chain"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
            ],
            [sym("jit_buf"), sym("i64"), [sym("call"), "rt_w2s_jit_mmap"]]
          ],
          [
            sym("if"),
            [sym("<="), sym("jit_buf"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
              [sym("ret"), [null]]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554352n]], 0n, 2n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554360n]],
            0n,
            sym("saved_jrs")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554368n]],
            0n,
            sym("saved_jre")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554376n]],
            0n,
            sym("saved_exp")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554384n]],
            0n,
            sym("saved_ini")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554392n]],
            0n,
            sym("saved_480")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554400n]],
            0n,
            sym("saved_488")
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554408n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554416n]], 0n, 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554424n]],
            0n,
            sym("saved_chain")
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("jit_buf")],
          [
            sym("let*"),
            [
              [sym("symalist"), sym("val"), [sym("call"), "rt_build_jit_symalist"]],
              [sym("pkg"), sym("val"), [null]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("val->i64"), sym("dem_clo")], 0n],
              [
                sym("set!"),
                sym("pkg"),
                [
                  sym("call"),
                  "rt_apply_list",
                  sym("dem_clo"),
                  [
                    sym("call"),
                    "rt_b_cons",
                    sym("forms"),
                    [
                      sym("call"),
                      "rt_b_cons",
                      sym("symalist"),
                      [
                        sym("call"),
                        "rt_b_cons",
                        [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3n]],
                        [sym("call"), "rt_b_cons", [sym("call"), "rt_w1s_str_from_cstr", sym("call_name_cstr")], [null]]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("pkg"),
                [
                  sym("call"),
                  "rt_apply_list",
                  sym("comp_clo"),
                  [
                    sym("call"),
                    "rt_b_cons",
                    sym("forms"),
                    [
                      sym("call"),
                      "rt_b_cons",
                      sym("symalist"),
                      [sym("call"), "rt_b_cons", [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3n]], [null]]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let-mv"),
              [
                [sym("init_fn"), sym("i64")],
                [sym("jit_exp"), sym("i64")],
                [sym("r_start"), sym("i64")],
                [sym("r_end"), sym("i64")]
              ],
              [sym("call"), "rt_w2s_install_jit", sym("jit_buf"), sym("pkg")],
              [
                sym("if"),
                [sym("=="), sym("init_fn"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("saved_chain")],
                  [sym("sys-void"), sym("munmap"), sym("jit_buf"), 33554432n],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("saved_480"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n, sym("saved_jrs")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n, sym("saved_jre")]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, sym("r_start")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, sym("r_end")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, sym("jit_exp")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, sym("init_fn")],
              [
                sym("let"),
                [
                  [
                    sym("_init_ign"),
                    sym("val"),
                    [sym("call-rt"), "rt_jit_invoke_tramp", sym("init_fn"), 0n, 0n, 0n, 0n, 0n, 0n]
                  ]
                ],
                [sym("call-void"), "rt_w2s_cli_freeze", 1n],
                [
                  sym("if"),
                  [sym("=="), sym("call_name_cstr"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w2s_jit_cli_cleanup"], [sym("ret"), [null]]]
                ],
                [
                  sym("let"),
                  [[sym("fn_clo"), sym("val"), [sym("call"), "rt_find_export", sym("jit_exp"), sym("call_name_cstr")]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("fn_clo")], 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_w2s_jit_cli_cleanup"],
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_notfound"]],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("raw_res"), sym("val"), [sym("call"), "rt_apply_list", sym("fn_clo"), sym("call_args")]]],
                    [sym("ret"), sym("raw_res")]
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
      "rt_w2s_capture_sb_stats",
      [[sym("stats_ptr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("stats_ptr")]],
          [sym("now"), sym("i64"), [sym("call"), "rt_w2s_now_ns"]],
          [sym("t0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0n]],
          [sym("ns_el"), sym("i64"), [sym("-"), sym("now"), sym("t0")]]
        ],
        [sym("if"), [sym("<"), sym("ns_el"), 0n], [sym("set!"), sym("ns_el"), 0n]],
        [sym("store"), sym("i64"), sym("sp"), 40n, sym("ns_el")],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), sym("sp"), 8n], 0n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("sp"), 24n, 0n],
            [sym("store"), sym("i64"), sym("sp"), 32n, 0n],
            [sym("store"), sym("i64"), sym("sp"), 16n, 1n],
            [sym("ret")]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("max_s"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 56n]],
            [
              sym("rem_s"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n]
            ],
            [sym("st_used"), sym("i64"), [sym("-"), sym("max_s"), sym("rem_s")]]
          ],
          [sym("if"), [sym("<"), sym("st_used"), 0n], [sym("set!"), sym("st_used"), 0n]],
          [sym("if"), [sym(">"), sym("st_used"), sym("max_s")], [sym("set!"), sym("st_used"), sym("max_s")]],
          [sym("store"), sym("i64"), sym("sp"), 24n, sym("st_used")],
          [
            sym("let"),
            [
              [sym("mem_b"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 64n]],
              [
                sym("oom_f"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("oom_f"), 0n],
              [sym("store"), sym("i64"), sym("sp"), 32n, sym("mem_b")],
              [
                sym("let*"),
                [
                  [
                    sym("hwm"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n]
                  ],
                  [
                    sym("sbhp"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                  ],
                  [
                    sym("rem_m"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                  ],
                  [
                    sym("cur_used"),
                    sym("i64"),
                    [sym("if"), [sym("u>"), sym("hwm"), sym("sbhp")], [sym("-"), sym("hwm"), sym("sbhp")], 0n]
                  ],
                  [sym("m_used"), sym("i64"), [sym("-"), sym("mem_b"), [sym("-"), sym("rem_m"), sym("cur_used")]]]
                ],
                [sym("if"), [sym("<"), sym("m_used"), 0n], [sym("set!"), sym("m_used"), 0n]],
                [sym("if"), [sym(">"), sym("m_used"), sym("mem_b")], [sym("set!"), sym("m_used"), sym("mem_b")]],
                [sym("store"), sym("i64"), sym("sp"), 32n, sym("m_used")]
              ]
            ]
          ],
          [sym("store"), sym("i64"), sym("sp"), 16n, 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_sb_runner",
      [[sym("req"), sym("val")], [sym("stats_ptr"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("req")], 5n]]],
          [sym("forms"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
          [sym("fn_name"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24n]],
          [sym("fn_args"), sym("val"), [sym("load"), sym("val"), sym("rp"), 32n]],
          [sym("caps"), sym("val"), [sym("load"), sym("val"), sym("rp"), 40n]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("stats_ptr")]],
          [sym("want_stats"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 48n]],
          [sym("max_steps"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 56n]],
          [sym("mem_bytes"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 64n]],
          [sym("caps_mask"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 72n]],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("saved_chain"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("want_stats"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 0n, [sym("call"), "rt_w2s_now_ns"]]
        ],
        [
          sym("let"),
          [[sym("jit_buf"), sym("i64"), [sym("call"), "rt_w2s_jit_mmap"]]],
          [
            sym("if"),
            [sym("<="), sym("jit_buf"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554376n]],
            0n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554408n]], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554416n]], 0n, 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554424n]],
            0n,
            sym("saved_chain")
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("jit_buf")],
          [
            sym("let*"),
            [
              [sym("symalist"), sym("val"), [sym("call"), "rt_build_jit_symalist"]],
              [
                sym("cargs"),
                sym("val"),
                [
                  sym("call"),
                  "rt_b_cons",
                  sym("forms"),
                  [
                    sym("call"),
                    "rt_b_cons",
                    sym("symalist"),
                    [
                      sym("call"),
                      "rt_b_cons",
                      [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3n]],
                      [sym("call"), "rt_b_cons", sym("caps"), [null]]
                    ]
                  ]
                ]
              ],
              [
                sym("comp_clo"),
                sym("val"),
                [
                  sym("call"),
                  "rt_w2s_host_export_cached",
                  16n,
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_sb"]], 2n], 16n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("comp_clo")], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_nojit"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("pkg"), sym("val"), [sym("call"), "rt_apply_list", sym("comp_clo"), sym("cargs")]]],
              [
                sym("let-mv"),
                [
                  [sym("init_fn"), sym("i64")],
                  [sym("jit_exp"), sym("i64")],
                  [sym("r_start"), sym("i64")],
                  [sym("r_end"), sym("i64")]
                ],
                [sym("call"), "rt_w2s_install_jit", sym("jit_buf"), sym("pkg")],
                [
                  sym("if"),
                  [sym("=="), sym("init_fn"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n], 0n],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, sym("r_start")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, sym("r_end")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, sym("jit_exp")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, sym("init_fn")],
                [
                  sym("let"),
                  [[sym("cur_hp"), sym("i64"), [sym("hp-get")]], [sym("cur_hl"), sym("i64"), [sym("hl-get")]]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n, sym("max_steps")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, sym("mem_bytes")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("cur_hl")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("cur_hp")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424n]], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 496n]], 0n, sym("caps_mask")],
                  [
                    sym("if"),
                    [sym("u<"), sym("mem_bytes"), [sym("-"), sym("cur_hl"), sym("cur_hp")]],
                    [sym("hl-set"), [sym("+"), sym("cur_hp"), sym("mem_bytes")]]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 8n, 1n],
                [
                  sym("if"),
                  [sym("!="), sym("want_stats"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 0n, [sym("call"), "rt_w2s_now_ns"]]
                ],
                [sym("tc-store"), sym("sandbox"), 2n],
                [
                  sym("let"),
                  [
                    [
                      sym("_init_ign"),
                      sym("val"),
                      [sym("call-rt"), "rt_jit_invoke_tramp", sym("init_fn"), 0n, 0n, 0n, 0n, 0n, 0n]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("fn_clo"),
                        sym("val"),
                        [
                          sym("call"),
                          "rt_find_export",
                          sym("jit_exp"),
                          [sym("+"), [sym("-"), [sym("val->i64"), sym("fn_name")], 2n], 16n]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("val->i64"), sym("fn_clo")], 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_notfound"]],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("raw_res"), sym("val"), [sym("call"), "rt_apply_list", sym("fn_clo"), sym("fn_args")]]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, [sym("hp-get")]],
                      [sym("hl-set"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n]],
                      [sym("tc-store"), sym("caps-mask"), 0n],
                      [sym("tc-store"), sym("sandbox"), 1n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 16n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448n]], 0n, 0n],
                      [
                        sym("let*"),
                        [
                          [sym("bud0"), sym("i64"), [sym("shr"), sym("mem_bytes"), 3n]],
                          [sym("bud1"), sym("i64"), [sym("if"), [sym("u<"), sym("bud0"), 65536n], 65536n, sym("bud0")]],
                          [sym("bud2"), sym("i64"), [sym("if"), [sym("u>"), sym("bud1"), 4194304n], 4194304n, sym("bud1")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472n]], 0n, sym("bud2")]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("cap_b"),
                            sym("i64"),
                            [sym("if"), [sym("u<"), sym("mem_bytes"), 16777216n], sym("mem_bytes"), 16777216n]
                          ]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), sym("tc"), 65528n]],
                          0n,
                          [sym("+"), sym("cap_b"), 1n]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("ev_res"),
                            sym("val"),
                            [
                              sym("call"),
                              "rt_jit_evacuate_val",
                              sym("raw_res"),
                              sym("jit_buf"),
                              [sym("+"), sym("jit_buf"), 33554432n]
                            ]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528n]], 0n, 0n],
                        [
                          sym("if"),
                          [sym("!="), sym("want_stats"), 0n],
                          [sym("call-void"), "rt_w2s_capture_sb_stats", sym("stats_ptr")]
                        ],
                        [sym("ret"), sym("ev_res")]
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
      "rt_w2s_sb_early_err",
      [[sym("msg"), sym("val")], [sym("want_stats"), sym("i64")], [sym("t0"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("esym"),
            sym("val"),
            [
              sym("call"),
              "rt_intern_buf",
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_err"]], 2n], 16n],
              3n
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("want_stats"), 0n],
          [sym("tailcall"), "rt_w2s_iso_mk_pair", sym("esym"), sym("msg")]
        ],
        [
          sym("let*"),
          [
            [sym("el0"), sym("i64"), [sym("-"), [sym("call"), "rt_w2s_now_ns"], sym("t0")]],
            [sym("el"), sym("i64"), [sym("if"), [sym("<"), sym("el0"), 0n], 0n, sym("el0")]],
            [sym("nv"), sym("val"), [sym("call-rt"), "rt_u64_to_val", sym("el")]],
            [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", 56n]],
            [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
          ],
          [sym("store"), sym("i64"), sym("vpp"), 0n, 14440n],
          [sym("store"), sym("i64"), sym("vpp"), 8n, 5n],
          [sym("storex"), sym("val"), sym("vpp"), 0n, 8n, 16n, sym("esym")],
          [sym("storex"), sym("val"), sym("vpp"), 1n, 8n, 16n, sym("msg")],
          [sym("storex"), sym("val"), sym("vpp"), 2n, 8n, 16n, [sym("i64->val"), 0n]],
          [sym("storex"), sym("val"), sym("vpp"), 3n, 8n, 16n, [sym("i64->val"), 0n]],
          [sym("storex"), sym("val"), sym("vpp"), 4n, 8n, 16n, sym("nv")],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_sb_common",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")], [sym("want_stats"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), sym("argc"), 6n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_arity"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("if"),
        [sym("!="), [sym("tc-load"), sym("sandbox")], 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_nested"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
          [
            sym("t0"),
            sym("i64"),
            [sym("if"), [sym("!="), sym("want_stats"), 0n], [sym("call"), "rt_w2s_now_ns"], 0n]
          ],
          [sym("forms"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0n, 8n, 0n]],
          [sym("fn_name"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1n, 8n, 0n]],
          [sym("fn_args"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 2n, 8n, 0n]],
          [sym("caps"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 3n, 8n, 0n]],
          [sym("mem_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 4n, 8n, 0n]],
          [sym("steps_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 5n, 8n, 0n]],
          [sym("mw"), sym("i64"), [sym("val->i64"), sym("mem_v")]],
          [sym("sw"), sym("i64"), [sym("val->i64"), sym("steps_v")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_w2s_sb_early_err",
              [sym("data"), "rt_d_msg_not_num"],
              sym("want_stats"),
              sym("t0")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<="), sym("mw"), 0n],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_w2s_sb_early_err",
              [sym("data"), "rt_d_w2s_msg_sb_lim"],
              sym("want_stats"),
              sym("t0")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("sw"), 7n], 0n],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_w2s_sb_early_err",
              [sym("data"), "rt_d_msg_not_num"],
              sym("want_stats"),
              sym("t0")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("<="), sym("sw"), 0n],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_w2s_sb_early_err",
              [sym("data"), "rt_d_w2s_msg_sb_lim"],
              sym("want_stats"),
              sym("t0")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("fn_name")], 7n], 2n],
          [
            sym("ret"),
            [
              sym("call"),
              "rt_w2s_sb_early_err",
              [sym("data"), "rt_d_msg_not_str"],
              sym("want_stats"),
              sym("t0")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_w2s_str_has_nul", sym("fn_name")], 0n],
          [
            sym("ret"),
            [sym("call"), "rt_w2s_sb_early_err", [sym("data"), "rt_d_w1s_io"], sym("want_stats"), sym("t0")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("mem_b0"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
            [sym("steps0"), sym("i64"), [sym("sar"), sym("sw"), 3n]]
          ],
          [
            sym("let*"),
            [
              [
                sym("mem_bytes"),
                sym("i64"),
                [sym("if"), [sym(">"), sym("mem_b0"), 67108864n], 67108864n, sym("mem_b0")]
              ],
              [
                sym("max_steps"),
                sym("i64"),
                [sym("if"), [sym(">"), sym("steps0"), 1000000000n], 1000000000n, sym("steps0")]
              ],
              [sym("caps_mask"), sym("i64"), [sym("call"), "rt_sb_parse_caps", sym("caps")]],
              [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
              [
                sym("saved_jrs"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n]
              ],
              [
                sym("saved_jre"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n]
              ],
              [
                sym("saved_exp"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n]
              ],
              [
                sym("saved_ini"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n]
              ],
              [
                sym("saved_480"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n]
              ],
              [
                sym("saved_488"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n]
              ],
              [
                sym("saved_chain"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n]
              ],
              [sym("saved_stash"), sym("val"), [sym("tc-load"), sym("root-stash")]],
              [sym("stats_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 96n]]],
              [sym("sb_stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 16777216n, 3n, 16418n, -1n, 0n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("sb_stk"), 0n], [sym("u>"), sym("sb_stk"), -4096n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("<"), [sym("sys"), sym("mprotect"), sym("sb_stk"), 65536n, 0n], 0n],
              [
                sym("progn"),
                [sym("sys-void"), sym("munmap"), sym("sb_stk"), 16777216n],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                [sym("ret"), [null]]
              ]
            ],
            [sym("tc-store"), sym("root-stash"), [null]],
            [sym("tc-store"), sym("sb-stack-limit"), [sym("+"), sym("sb_stk"), 131072n]],
            [sym("memset"), [sym("i64->ptr"), sym("stats_i")], 0n, 96n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 48n, sym("want_stats")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 56n, sym("max_steps")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 64n, sym("mem_bytes")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 72n, sym("caps_mask")],
            [
              sym("let*"),
              [
                [sym("req_p"), sym("i64"), [sym("call"), "rt_alloc", 48n]],
                [sym("req_pp"), sym("ptr"), [sym("i64->ptr"), sym("req_p")]]
              ],
              [sym("store"), sym("i64"), sym("req_pp"), 0n, 12392n],
              [sym("store"), sym("i64"), sym("req_pp"), 8n, 4n],
              [sym("storex"), sym("val"), sym("req_pp"), 0n, 8n, 16n, sym("forms")],
              [sym("storex"), sym("val"), sym("req_pp"), 1n, 8n, 16n, sym("fn_name")],
              [sym("storex"), sym("val"), sym("req_pp"), 2n, 8n, 16n, sym("fn_args")],
              [sym("storex"), sym("val"), sym("req_pp"), 3n, 8n, 16n, sym("caps")],
              [
                sym("let*"),
                [
                  [sym("req"), sym("val"), [sym("i64->val"), [sym("or"), sym("req_p"), 5n]]],
                  [sym("rav"), sym("ptr"), [sym("alloca"), 16n]]
                ],
                [sym("store"), sym("val"), sym("rav"), 0n, sym("req")],
                [sym("store"), sym("i64"), sym("rav"), 8n, sym("stats_i")],
                [
                  sym("let"),
                  [
                    [
                      sym("res_pair"),
                      sym("val"),
                      [
                        sym("call-rt"),
                        "rt_jit_invoke_tramp",
                        [sym("sym-addr"), "rt_w2s_sb_runner"],
                        2n,
                        [sym("ptr->i64"), sym("rav")],
                        1n,
                        sym("max_steps"),
                        sym("mem_bytes"),
                        sym("caps_mask")
                      ]
                    ]
                  ],
                  [sym("tc-store"), sym("sb-stack-limit"), 0n],
                  [sym("sys-void"), sym("munmap"), sym("sb_stk"), 16777216n],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("want_stats"), 0n],
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 16n], 0n]
                    ],
                    [sym("call-void"), "rt_w2s_capture_sb_stats", sym("stats_i")]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res_pair")], 5n]]],
                      [sym("tag_s"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
                      [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24n]],
                      [
                        sym("ev_pl"),
                        sym("val"),
                        [sym("call"), "rt_w2s_cleanup_jit_chain", sym("saved_chain"), sym("payload")]
                      ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, sym("saved_jrs")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, sym("saved_jre")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, sym("saved_exp")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, sym("saved_ini")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n, sym("saved_480")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n, sym("saved_488")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]], 0n, sym("saved_chain")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424n]], 0n, 0n],
                    [sym("tc-store"), sym("root-stash"), sym("saved_stash")],
                    [
                      sym("if"),
                      [sym("=="), sym("want_stats"), 0n],
                      [sym("tailcall"), "rt_w2s_iso_mk_pair", sym("tag_s"), sym("ev_pl")]
                    ],
                    [
                      sym("let*"),
                      [
                        [
                          sym("sv"),
                          sym("val"),
                          [sym("call-rt"), "rt_u64_to_val", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 24n]]
                        ],
                        [
                          sym("mv"),
                          sym("val"),
                          [sym("call-rt"), "rt_u64_to_val", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 32n]]
                        ],
                        [
                          sym("nv"),
                          sym("val"),
                          [sym("call-rt"), "rt_u64_to_val", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 40n]]
                        ],
                        [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", 56n]],
                        [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
                      ],
                      [sym("store"), sym("i64"), sym("vpp"), 0n, 14440n],
                      [sym("store"), sym("i64"), sym("vpp"), 8n, 5n],
                      [sym("storex"), sym("val"), sym("vpp"), 0n, 8n, 16n, sym("tag_s")],
                      [sym("storex"), sym("val"), sym("vpp"), 1n, 8n, 16n, sym("ev_pl")],
                      [sym("storex"), sym("val"), sym("vpp"), 2n, 8n, 16n, sym("sv")],
                      [sym("storex"), sym("val"), sym("vpp"), 3n, 8n, 16n, sym("mv")],
                      [sym("storex"), sym("val"), sym("vpp"), 4n, 8n, 16n, sym("nv")],
                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5n]]]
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
      "rt_b_xa_jit_sandbox",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w2s_sb_common", sym("argc"), sym("argv"), 0n]
    ],
    [
      sym("routine"),
      "rt_b_xa_jit_sandbox_stats",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w2s_sb_common", sym("argc"), sym("argv"), 1n]
    ]
  ];
}

/**
 * Returns Wave 2 Sandbox self-contained bounded binary IPC codec (encode/decode over cursor structs)
 * used to serialize requests and replies across the isolated sandbox pipe.
 */
export function xaAirRtW2sIsoCodecRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2s_iso_enc_u8",
      [[sym("cur_ptr"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
        ],
        [sym("if"), [sym("u>="), sym("p"), sym("e")], [sym("ret"), -1n]],
        [sym("store"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n, [sym("trunc"), sym("i8"), sym("b")]],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), 1n]],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_enc_u32",
      [[sym("cur_ptr"), sym("i64")], [sym("v"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
        ],
        [sym("if"), [sym("u>"), [sym("+"), sym("p"), 4n], sym("e")], [sym("ret"), -1n]],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n, [sym("trunc"), sym("i32"), sym("v")]],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), 4n]],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_enc_i64",
      [[sym("cur_ptr"), sym("i64")], [sym("v"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
        ],
        [sym("if"), [sym("u>"), [sym("+"), sym("p"), 8n], sym("e")], [sym("ret"), -1n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, sym("v")],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), 8n]],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_enc_bytes",
      [[sym("cur_ptr"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<"), sym("n"), 0n], [sym("ret"), -1n]],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
        ],
        [sym("if"), [sym("u>"), sym("n"), [sym("-"), sym("e"), sym("p")]], [sym("ret"), -1n]],
        [
          sym("if"),
          [sym(">"), sym("n"), 0n],
          [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("src")], sym("n")]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), sym("n")]],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_count_hnode",
      [[sym("hn"), sym("val")], [sym("d"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym(">"), sym("d"), 64n], [sym("ret"), -1n]],
      [
        sym("let*"),
        [
          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]],
          [sym("totb"), sym("i64"), [sym("shr"), [sym("load"), sym("i64"), sym("op"), 0n], 8n]],
          [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16n], 3n]],
          [sym("cnt"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("nslots")],
          [
            sym("let*"),
            [
              [sym("el"), sym("val"), [sym("loadx"), sym("val"), sym("op"), sym("i"), 8n, 16n]],
              [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
              [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("ew"), 7n], 5n],
                [
                  sym("let"),
                  [
                    [
                      sym("sub"),
                      sym("i64"),
                      [sym("call"), "rt_w2s_iso_count_hnode", sym("el"), [sym("+"), sym("d"), 1n]]
                    ]
                  ],
                  [sym("if"), [sym("<"), sym("sub"), 0n], [sym("ret"), -1n]],
                  [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), sym("sub")]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("cnt")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_enc_hnode",
      [[sym("cur_ptr"), sym("i64")], [sym("hn"), sym("val")], [sym("d"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym(">"), sym("d"), 64n], [sym("ret"), -1n]],
      [
        sym("let*"),
        [
          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]]],
          [sym("totb"), sym("i64"), [sym("shr"), [sym("load"), sym("i64"), sym("op"), 0n], 8n]],
          [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16n], 3n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("nslots")],
          [
            sym("let*"),
            [
              [sym("el"), sym("val"), [sym("loadx"), sym("val"), sym("op"), sym("i"), 8n, 16n]],
              [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
              [
                sym("let*"),
                [
                  [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]]],
                  [sym("k"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8n]],
                  [sym("v"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16n]]
                ],
                [
                  sym("if"),
                  [
                    sym("<"),
                    [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("k"), [sym("+"), sym("d"), 1n]],
                    0n
                  ],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [
                    sym("<"),
                    [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("v"), [sym("+"), sym("d"), 1n]],
                    0n
                  ],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("ew"), 7n], 5n],
                [
                  sym("if"),
                  [
                    sym("<"),
                    [sym("call"), "rt_w2s_iso_enc_hnode", sym("cur_ptr"), sym("el"), [sym("+"), sym("d"), 1n]],
                    0n
                  ],
                  [sym("ret"), -1n]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_enc_val",
      [[sym("cur_ptr"), sym("i64")], [sym("v"), sym("val")], [sym("d"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym(">"), sym("d"), 256n], [sym("ret"), -1n]],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("tailcall"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 0n]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 1n], 0n],
              [sym("ret"), -1n]
            ],
            [sym("tailcall"), "rt_w2s_iso_enc_i64", sym("cur_ptr"), [sym("sar"), sym("w"), 3n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [
            sym("let*"),
            [
              [sym("so"), sym("i64"), [sym("-"), sym("w"), 2n]],
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("slen"), 0n], [sym("u>"), sym("slen"), 4194304n]],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 3n], 0n],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("slen")], 0n],
              [sym("ret"), -1n]
            ],
            [sym("tailcall"), "rt_w2s_iso_enc_bytes", sym("cur_ptr"), [sym("+"), sym("so"), 16n], sym("slen")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 3n],
          [
            sym("let*"),
            [
              [sym("sv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3n]], 8n]],
              [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sv")], 2n]],
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("slen"), 0n], [sym("u>"), sym("slen"), 4096n]],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 4n], 0n],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("slen")], 0n],
              [sym("ret"), -1n]
            ],
            [sym("tailcall"), "rt_w2s_iso_enc_bytes", sym("cur_ptr"), [sym("+"), sym("so"), 16n], sym("slen")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 6n],
          [
            sym("let*"),
            [
              [sym("bo"), sym("i64"), [sym("-"), sym("w"), 6n]],
              [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bo")], 8n]],
              [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bo")], 16n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("nl"), 0n], [sym("u>"), sym("nl"), 65536n]],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 2n], 0n],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_i64", sym("cur_ptr"), sym("sign")], 0n],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("nl")], 0n],
              [sym("ret"), -1n]
            ],
            [
              sym("tailcall"),
              "rt_w2s_iso_enc_bytes",
              sym("cur_ptr"),
              [sym("+"), sym("bo"), 24n],
              [sym("shl"), sym("nl"), 2n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 1n],
          [
            sym("let"),
            [[sym("cur"), sym("val"), sym("v")], [sym("n_el"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
              [sym("set!"), sym("n_el"), [sym("+"), sym("n_el"), 1n]],
              [sym("if"), [sym(">"), sym("n_el"), 65536n], [sym("ret"), -1n]],
              [
                sym("if"),
                [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 5n], 0n],
                [sym("ret"), -1n]
              ],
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
                  [
                    sym("<"),
                    [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("hd"), [sym("+"), sym("d"), 1n]],
                    0n
                  ],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("set!"),
                sym("cur"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
              ]
            ],
            [sym("tailcall"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("cur"), [sym("+"), sym("d"), 1n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let*"),
            [
              [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5n]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 216n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 11n], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("tailcall"),
                  "rt_w2s_iso_enc_i64",
                  sym("cur_ptr"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
              [
                sym("let*"),
                [
                  [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                  [sym("nf"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16n], 3n]],
                  [sym("tcode"), sym("i64"), [sym("if"), [sym("=="), sym("sub"), 120n], 13n, 14n]],
                  [sym("tval"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("nf"), 0n], [sym("u>"), sym("nf"), 65536n]],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), sym("tcode")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("nf")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [
                    sym("<"),
                    [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("tval"), [sym("+"), sym("d"), 1n]],
                    0n
                  ],
                  [sym("ret"), -1n]
                ],
                [
                  sym("tailcall"),
                  "rt_w2s_iso_enc_bytes",
                  sym("cur_ptr"),
                  [sym("+"), sym("obj"), 16n],
                  [sym("shl"), sym("nf"), 3n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 104n],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
                  [sym("i"), sym("i64"), 0n]
                ],
                [sym("if"), [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 65536n]], [sym("ret"), -1n]],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 6n], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("n")],
                  [
                    sym("let"),
                    [
                      [
                        sym("el"),
                        sym("val"),
                        [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("obj")], sym("i"), 8n, 16n]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("<"),
                        [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("el"), [sym("+"), sym("d"), 1n]],
                        0n
                      ],
                      [sym("ret"), -1n]
                    ]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 168n],
              [
                sym("let"),
                [[sym("root"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16n]]],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 7n], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("val->i64"), sym("root")], 7n],
                  [sym("tailcall"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), 0n]
                ],
                [
                  sym("let"),
                  [[sym("cnt"), sym("i64"), [sym("call"), "rt_w2s_iso_count_hnode", sym("root"), 0n]]],
                  [sym("if"), [sym("<"), sym("cnt"), 0n], [sym("ret"), -1n]],
                  [
                    sym("if"),
                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("cnt")], 0n],
                    [sym("ret"), -1n]
                  ],
                  [sym("tailcall"), "rt_w2s_iso_enc_hnode", sym("cur_ptr"), sym("root"), 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 136n], [sym("=="), sym("sub"), 56n]],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
                  [sym("tcode"), sym("i64"), [sym("if"), [sym("=="), sym("sub"), 136n], 12n, 21n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 524288n]],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), sym("tcode")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("tailcall"),
                  "rt_w2s_iso_enc_bytes",
                  sym("cur_ptr"),
                  [sym("+"), sym("obj"), 16n],
                  [sym("shl"), sym("n"), 3n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 88n], [sym("=="), sym("sub"), 184n]],
              [
                sym("let"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
                  [sym("tcode"), sym("i64"), [sym("if"), [sym("=="), sym("sub"), 88n], 16n, 17n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 1048576n]],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), sym("tcode")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("tailcall"),
                  "rt_w2s_iso_enc_bytes",
                  sym("cur_ptr"),
                  [sym("+"), sym("obj"), 16n],
                  [sym("shl"), sym("n"), 2n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 248n],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 4194304n]],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 18n], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0n],
                  [sym("ret"), -1n]
                ],
                [sym("tailcall"), "rt_w2s_iso_enc_bytes", sym("cur_ptr"), [sym("+"), sym("obj"), 16n], sym("n")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 200n],
              [
                sym("let*"),
                [
                  [sym("bk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8n]],
                  [sym("off"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]],
                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24n]],
                  [sym("bko"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bk")], 2n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("slen"), 0n], [sym("u>"), sym("slen"), 4194304n]],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 3n], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("slen")], 0n],
                  [sym("ret"), -1n]
                ],
                [
                  sym("tailcall"),
                  "rt_w2s_iso_enc_bytes",
                  sym("cur_ptr"),
                  [sym("+"), sym("bko"), 16n, sym("off")],
                  sym("slen")
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), -1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_encode_into",
      [[sym("v"), sym("val")], [sym("buf"), sym("i64")], [sym("max_len"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cp"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("store"), sym("i64"), sym("cp"), 0n, sym("buf")],
        [sym("store"), sym("i64"), sym("cp"), 8n, [sym("+"), sym("buf"), sym("max_len")]],
        [
          sym("if"),
          [sym("<"), [sym("call"), "rt_w2s_iso_enc_val", [sym("ptr->i64"), sym("cp")], sym("v"), 0n], 0n],
          [sym("ret"), -1n]
        ],
        [sym("ret"), [sym("-"), [sym("load"), sym("i64"), sym("cp"), 0n], sym("buf")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_dec_u8",
      [[sym("cur_ptr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
        ],
        [
          sym("if"),
          [sym("u>="), sym("p"), sym("e")],
          [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [
            [
              sym("b"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]]
            ]
          ],
          [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), 1n]],
          [sym("ret"), sym("b")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_dec_u32",
      [[sym("cur_ptr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
        ],
        [
          sym("if"),
          [sym("u>"), [sym("+"), sym("p"), 4n], sym("e")],
          [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [
            [
              sym("v"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]]
            ]
          ],
          [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), 4n]],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_dec_i64",
      [[sym("cur_ptr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
          [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
        ],
        [
          sym("if"),
          [sym("u>"), [sym("+"), sym("p"), 8n], sym("e")],
          [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]]],
          [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), 8n]],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_dec_val",
      [[sym("cur_ptr"), sym("i64")], [sym("d"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("cp0"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]]],
        [sym("if"), [sym("=="), [sym("load"), sym("i64"), sym("cp0"), 16n], 0n], [sym("ret"), [null]]],
        [
          sym("if"),
          [sym(">"), sym("d"), 256n],
          [sym("progn"), [sym("store"), sym("i64"), sym("cp0"), 16n, 0n], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("tag"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u8", sym("cur_ptr")]]],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
            [sym("ret"), [null]]
          ],
          [sym("if"), [sym("=="), sym("tag"), 0n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("=="), sym("tag"), 1n],
            [
              sym("let"),
              [[sym("x"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_i64", sym("cur_ptr")]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                [sym("ret"), [null]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("sar"), [sym("shl"), sym("x"), 3n], 3n], sym("x")],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n, 0n],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3n]]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tag"), 11n],
            [
              sym("let"),
              [[sym("bits"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_i64", sym("cur_ptr")]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                [sym("ret"), [null]]
              ],
              [
                sym("let*"),
                [
                  [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]],
                  [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0n, 4312n],
                [sym("store"), sym("i64"), sym("pp"), 8n, sym("bits")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("tag"), 13n], [sym("=="), sym("tag"), 14n]],
            [
              sym("let*"),
              [
                [sym("nf"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                [sym("sub"), sym("i64"), [sym("if"), [sym("=="), sym("tag"), 13n], 120n, 152n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                  [sym("u>"), sym("nf"), 65536n]
                ],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n, 0n],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("tval"),
                    sym("val"),
                    [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1n]]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("tval")], 7n], 3n]
                  ],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n, 0n],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]],
                    [sym("dbytes"), sym("i64"), [sym("shl"), sym("nf"), 3n]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("u>"), sym("dbytes"), [sym("-"), sym("e"), sym("p")]],
                      [sym("u>"), sym("dbytes"), 4194304n]
                    ],
                    [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
                  ],
                  [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), sym("dbytes")]],
                  [
                    sym("let*"),
                    [
                      [sym("totb"), sym("i64"), [sym("+"), 16n, sym("dbytes")]],
                      [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("vp")],
                      0n,
                      [sym("or"), [sym("shl"), sym("totb"), 8n], sym("sub")]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("vp")], 8n, sym("tval")],
                    [
                      sym("if"),
                      [sym(">"), sym("dbytes"), 0n],
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("vp"), 16n]],
                        [sym("i64->ptr"), sym("p")],
                        sym("dbytes")
                      ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5n]]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tag"), 3n],
            [
              sym("let*"),
              [
                [sym("slen"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16n], 0n],
                  [sym("u>"), sym("slen"), [sym("-"), sym("e"), sym("p")]],
                  [sym("u>"), sym("slen"), 4194304n]
                ],
                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
              ],
              [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), sym("slen")]],
              [sym("ret"), [sym("call"), "rt_w2s_str_from_buf", sym("p"), sym("slen")]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tag"), 4n],
            [
              sym("let*"),
              [
                [sym("slen"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16n], 0n],
                  [sym("u>"), sym("slen"), [sym("-"), sym("e"), sym("p")]],
                  [sym("u>"), sym("slen"), 4096n]
                ],
                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [[sym("k"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("slen")],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("k")]],
                      0n
                    ],
                    [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
                  ],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ]
              ],
              [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), sym("slen")]],
              [sym("ret"), [sym("call"), "rt_intern_buf", sym("p"), sym("slen")]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tag"), 2n],
            [
              sym("let*"),
              [
                [sym("sign"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_i64", sym("cur_ptr")]],
                [sym("nl"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]],
                [sym("nbytes"), sym("i64"), [sym("shl"), sym("nl"), 2n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16n], 0n],
                  [sym("and"), [sym("!="), sym("sign"), 1n], [sym("!="), sym("sign"), -1n]],
                  [sym("<="), sym("nl"), 0n],
                  [sym("u>"), sym("nl"), 65536n],
                  [sym("u>"), sym("nbytes"), [sym("-"), sym("e"), sym("p")]]
                ],
                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [
                  sym("=="),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], [sym("*"), [sym("-"), sym("nl"), 1n], 4n]]
                  ],
                  0n
                ],
                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
              ],
              [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), sym("nbytes")]],
              [
                sym("let*"),
                [
                  [sym("totb"), sym("i64"), [sym("and"), [sym("+"), 24n, sym("nbytes"), 7n], -8n]],
                  [sym("bp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                  [sym("bpp"), sym("ptr"), [sym("i64->ptr"), sym("bp")]]
                ],
                [sym("store"), sym("i64"), sym("bpp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 48n]],
                [sym("store"), sym("i64"), sym("bpp"), 8n, sym("sign")],
                [sym("store"), sym("i64"), sym("bpp"), 16n, sym("nl")],
                [sym("store"), sym("i64"), sym("bpp"), [sym("-"), sym("totb"), 8n], 0n],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("bp"), 24n]],
                  [sym("i64->ptr"), sym("p")],
                  sym("nbytes")
                ],
                [sym("ret"), [sym("call"), "rt_big_norm", [sym("i64->val"), [sym("or"), sym("bp"), 6n]]]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tag"), 5n],
            [
              sym("let"),
              [[sym("rev"), sym("val"), [null]], [sym("cnt"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
                [
                  sym("if"),
                  [sym(">"), sym("cnt"), 65536n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n, 0n],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("hd"),
                      sym("val"),
                      [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                    [sym("ret"), [null]]
                  ],
                  [sym("set!"), sym("rev"), [sym("call"), "rt_b_cons", sym("hd"), sym("rev")]]
                ],
                [
                  sym("let*"),
                  [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("u>="), sym("p"), sym("e")],
                    [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]],
                      5n
                    ],
                    [sym("break")]
                  ],
                  [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), 1n]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("acc"),
                    sym("val"),
                    [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                  [sym("ret"), [null]]
                ],
                [
                  sym("while"),
                  [sym("=="), [sym("and"), [sym("val->i64"), sym("rev")], 7n], 1n],
                  [
                    sym("let"),
                    [
                      [
                        sym("hd"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1n]], 8n]
                      ],
                      [
                        sym("tl"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1n]], 16n]
                      ]
                    ],
                    [sym("set!"), sym("rev"), sym("tl")],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("hd"), sym("acc")]]
                  ]
                ],
                [sym("ret"), sym("acc")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tag"), 6n],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                  [sym("u>"), sym("n"), 65536n]
                ],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n, 0n],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("rev"), sym("val"), [null]], [sym("i"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("n")],
                  [
                    sym("let"),
                    [
                      [
                        sym("el"),
                        sym("val"),
                        [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                      [sym("ret"), [null]]
                    ],
                    [sym("set!"), sym("rev"), [sym("call"), "rt_b_cons", sym("el"), sym("rev")]]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [
                  sym("let*"),
                  [
                    [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
                    [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]],
                    [sym("k"), sym("i64"), [sym("-"), sym("n"), 1n]]
                  ],
                  [sym("store"), sym("i64"), sym("vpp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
                  [sym("store"), sym("i64"), sym("vpp"), 8n, sym("n")],
                  [
                    sym("while"),
                    [sym(">="), sym("k"), 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("hd"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1n]], 8n]
                        ],
                        [
                          sym("tl"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1n]], 16n]
                        ]
                      ],
                      [sym("set!"), sym("rev"), sym("tl")],
                      [sym("storex"), sym("val"), sym("vpp"), sym("k"), 8n, 16n, sym("hd")]
                    ],
                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
                  ],
                  [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5n]]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tag"), 7n],
            [
              sym("let"),
              [[sym("cnt"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                  [sym("u>"), sym("cnt"), 65536n]
                ],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n, 0n],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("m"), sym("val"), [sym("call-rt"), "rt_b_make_map"]], [sym("i"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("cnt")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("k"),
                        sym("val"),
                        [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1n]]
                      ],
                      [
                        sym("v"),
                        sym("val"),
                        [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n], 0n],
                      [sym("ret"), [null]]
                    ],
                    [sym("set!"), sym("m"), [sym("call-rt"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [sym("ret"), sym("m")]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("tag"), 12n],
              [sym("=="), sym("tag"), 21n],
              [sym("=="), sym("tag"), 16n],
              [sym("=="), sym("tag"), 17n],
              [sym("=="), sym("tag"), 18n]
            ],
            [
              sym("let*"),
              [
                [sym("n"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                [
                  sym("shift"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tag"), 12n], [sym("=="), sym("tag"), 21n]],
                    3n,
                    [sym("if"), [sym("or"), [sym("=="), sym("tag"), 16n], [sym("=="), sym("tag"), 17n]], 2n, 0n]
                  ]
                ],
                [
                  sym("sub"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), sym("tag"), 12n],
                    136n,
                    [
                      sym("if"),
                      [sym("=="), sym("tag"), 21n],
                      56n,
                      [
                        sym("if"),
                        [sym("=="), sym("tag"), 16n],
                        88n,
                        [sym("if"), [sym("=="), sym("tag"), 17n], 184n, 248n]
                      ]
                    ]
                  ]
                ],
                [sym("nbytes"), sym("i64"), [sym("shl"), sym("n"), sym("shift")]],
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16n], 0n],
                  [sym("u>"), sym("nbytes"), [sym("-"), sym("e"), sym("p")]],
                  [sym("u>"), sym("nbytes"), 4194304n]
                ],
                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16n, 0n], [sym("ret"), [null]]]
              ],
              [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p"), sym("nbytes")]],
              [
                sym("let*"),
                [
                  [sym("totb"), sym("i64"), [sym("and"), [sym("+"), 16n, sym("nbytes"), 7n], -8n]],
                  [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                  [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
                ],
                [sym("store"), sym("i64"), sym("vpp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], sym("sub")]],
                [sym("store"), sym("i64"), sym("vpp"), 8n, sym("n")],
                [
                  sym("if"),
                  [sym(">"), sym("totb"), 16n],
                  [sym("store"), sym("i64"), sym("vpp"), [sym("-"), sym("totb"), 8n], 0n]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("nbytes"), 0n],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("vp"), 16n]],
                    [sym("i64->ptr"), sym("p")],
                    sym("nbytes")
                  ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5n]]]
              ]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16n, 0n],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_decode_from",
      [[sym("buf"), sym("i64")], [sym("nbytes"), sym("i64")], [sym("ok_out"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("alloca"), 24n]],
          [sym("cp_i"), sym("i64"), [sym("ptr->i64"), sym("cp")]]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, sym("buf")],
        [sym("store"), sym("i64"), sym("cp"), 8n, [sym("+"), sym("buf"), sym("nbytes")]],
        [sym("store"), sym("i64"), sym("cp"), 16n, 1n],
        [
          sym("let*"),
          [
            [sym("v"), sym("val"), [sym("call"), "rt_w2s_iso_dec_val", sym("cp_i"), 0n]],
            [sym("ok"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp_i")], 16n]],
            [sym("endp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp_i")], 0n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("ok"), 0n],
              [sym("!="), sym("endp"), [sym("+"), sym("buf"), sym("nbytes")]]
            ],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ok_out")], 0n, 0n],
              [sym("ret"), [null]]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ok_out")], 0n, 1n],
          [sym("ret"), sym("v")]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 2 Sandbox arch-aware seccomp-BPF filter builder, timed pipe IPC,
 * fork/exec xa-jit-sandbox-isolated, rlimit/prctl lockdown, and rt_sandbox_worker_main.
 */
export function xaAirRtW2sIsoRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2s_emit_bpf_ins",
      [
        [sym("buf_i64"), sym("i64")],
        [sym("idx"), sym("i64")],
        [sym("code"), sym("i64")],
        [sym("jt"), sym("i64")],
        [sym("jf"), sym("i64")],
        [sym("k"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("buf_i64"), [sym("*"), sym("idx"), 8n]]]]],
        [sym("store"), sym("i16"), sym("p"), 0n, [sym("trunc"), sym("i16"), sym("code")]],
        [sym("store"), sym("i8"), sym("p"), 2n, [sym("trunc"), sym("i8"), sym("jt")]],
        [sym("store"), sym("i8"), sym("p"), 3n, [sym("trunc"), sym("i8"), sym("jf")]],
        [sym("store"), sym("i32"), sym("p"), 4n, [sym("trunc"), sym("i32"), sym("k")]]
      ]
    ],
    [
      sym("routine"),
      "rt_build_seccomp_bpf",
      [[sym("buf"), sym("ptr")], [sym("is_a64"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("bi"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
          [sym("a64"), sym("b1"), [sym("!="), sym("is_a64"), 0n]],
          [sym("arch_c"), sym("i64"), [sym("if"), sym("a64"), 3221225655n, 3221225534n]],
          [sym("nr_rd"), sym("i64"), [sym("if"), sym("a64"), 63n, 0n]],
          [sym("nr_wr"), sym("i64"), [sym("if"), sym("a64"), 64n, 1n]],
          [sym("nr_mp"), sym("i64"), [sym("if"), sym("a64"), 222n, 9n]],
          [sym("nr_pr"), sym("i64"), [sym("if"), sym("a64"), 226n, 10n]],
          [sym("nr_mu"), sym("i64"), [sym("if"), sym("a64"), 215n, 11n]],
          [sym("nr_ex"), sym("i64"), [sym("if"), sym("a64"), 93n, 60n]],
          [sym("nr_eg"), sym("i64"), [sym("if"), sym("a64"), 94n, 231n]]
        ],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 0n, 32n, 0n, 0n, 4n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 1n, 21n, 0n, 32n, sym("arch_c")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 2n, 32n, 0n, 0n, 0n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 3n, 21n, 6n, 0n, sym("nr_rd")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 4n, 21n, 9n, 0n, sym("nr_wr")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 5n, 21n, 12n, 0n, sym("nr_mp")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 6n, 21n, 21n, 0n, sym("nr_pr")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 7n, 21n, 25n, 0n, sym("nr_mu")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 8n, 21n, 24n, 0n, sym("nr_ex")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 9n, 21n, 23n, 24n, sym("nr_eg")],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 10n, 32n, 0n, 0n, 20n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 11n, 21n, 0n, 22n, 0n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 12n, 32n, 0n, 0n, 16n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 13n, 21n, 19n, 20n, 0n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 14n, 32n, 0n, 0n, 20n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 15n, 21n, 0n, 18n, 0n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 16n, 32n, 0n, 0n, 16n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 17n, 21n, 15n, 16n, 1n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 18n, 32n, 0n, 0n, 36n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 19n, 21n, 0n, 14n, 0n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 20n, 32n, 0n, 0n, 32n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 21n, 69n, 12n, 0n, 4n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 22n, 32n, 0n, 0n, 40n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 23n, 69n, 0n, 10n, 32n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 24n, 32n, 0n, 0n, 52n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 25n, 21n, 0n, 8n, 4294967295n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 26n, 32n, 0n, 0n, 48n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 27n, 21n, 5n, 6n, 4294967295n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 28n, 32n, 0n, 0n, 36n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 29n, 21n, 0n, 4n, 0n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 30n, 32n, 0n, 0n, 32n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 31n, 69n, 0n, 1n, 2n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 32n, 69n, 1n, 0n, 4n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 33n, 6n, 0n, 0n, 2147418112n],
        [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 34n, 6n, 0n, 0n, 2147483648n],
        [sym("ret"), 35n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_mk_pair",
      [[sym("tag"), sym("val")], [sym("payload"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 8296n],
        [sym("store"), sym("i64"), sym("pp"), 8n, 2n],
        [sym("store"), sym("val"), sym("pp"), 16n, sym("tag")],
        [sym("store"), sym("val"), sym("pp"), 24n, sym("payload")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_mk_err",
      [[sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("esym"),
            sym("val"),
            [
              sym("call"),
              "rt_intern_buf",
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_err"]], 2n], 16n],
              3n
            ]
          ]
        ],
        [sym("tailcall"), "rt_w2s_iso_mk_pair", sym("esym"), sym("msg")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_now_ms",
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
        [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), 0n]],
        [
          sym("ret"),
          [
            sym("+"),
            [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0n], 1000n],
            [sym("sdiv"), [sym("load"), sym("i64"), sym("ts"), 8n], 1000000n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_write_timed",
      [
        [sym("fd"), sym("i64")],
        [sym("buf_in"), sym("i64")],
        [sym("n_in"), sym("i64")],
        [sym("deadline_ms"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("buf"), sym("i64"), sym("buf_in")],
          [sym("rem"), sym("i64"), sym("n_in")],
          [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("while"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("let"),
            [[sym("left_ms"), sym("i64"), [sym("-"), sym("deadline_ms"), [sym("call"), "rt_w2s_iso_now_ms"]]]],
            [sym("if"), [sym("<="), sym("left_ms"), 0n], [sym("ret"), -2n]],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0n, [sym("trunc"), sym("i32"), sym("fd")]],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4n, [sym("trunc"), sym("i16"), 4n]],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, [sym("sdiv"), sym("left_ms"), 1000n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("ts")],
              8n,
              [sym("*"), [sym("srem"), sym("left_ms"), 1000n], 1000000n]
            ],
            [
              sym("let"),
              [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1n, sym("ts"), 0n, 8n]]],
              [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
              [sym("if"), [sym("=="), sym("prc"), 0n], [sym("ret"), -2n]],
              [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), -1n]],
              [
                sym("let"),
                [
                  [
                    sym("rev"),
                    sym("i64"),
                    [
                      sym("and"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n]],
                      65535n
                    ]
                  ]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56n], 0n], [sym("ret"), -1n]],
                [sym("if"), [sym("=="), [sym("and"), sym("rev"), 4n], 0n], [sym("continue")]]
              ],
              [
                sym("let*"),
                [
                  [sym("chunk"), sym("i64"), [sym("if"), [sym(">"), sym("rem"), 4096n], 4096n, sym("rem")]],
                  [sym("wrc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), sym("buf"), sym("chunk")]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("wrc"), -4n], [sym("=="), sym("wrc"), -11n]],
                  [sym("continue")]
                ],
                [sym("if"), [sym("<="), sym("wrc"), 0n], [sym("ret"), -1n]],
                [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("wrc")]],
                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("wrc")]]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_read_timed",
      [
        [sym("fd"), sym("i64")],
        [sym("buf_in"), sym("i64")],
        [sym("n_in"), sym("i64")],
        [sym("deadline_ms"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("buf"), sym("i64"), sym("buf_in")],
          [sym("rem"), sym("i64"), sym("n_in")],
          [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("while"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("let"),
            [[sym("left_ms"), sym("i64"), [sym("-"), sym("deadline_ms"), [sym("call"), "rt_w2s_iso_now_ms"]]]],
            [sym("if"), [sym("<="), sym("left_ms"), 0n], [sym("ret"), -2n]],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0n, [sym("trunc"), sym("i32"), sym("fd")]],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4n, [sym("trunc"), sym("i16"), 1n]],
            [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, [sym("sdiv"), sym("left_ms"), 1000n]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("ts")],
              8n,
              [sym("*"), [sym("srem"), sym("left_ms"), 1000n], 1000000n]
            ],
            [
              sym("let"),
              [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1n, sym("ts"), 0n, 8n]]],
              [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
              [sym("if"), [sym("=="), sym("prc"), 0n], [sym("ret"), -2n]],
              [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), -1n]],
              [
                sym("let"),
                [
                  [
                    sym("rev"),
                    sym("i64"),
                    [
                      sym("and"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n]],
                      65535n
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), [sym("and"), sym("rev"), 1n], 0n], [sym("ret"), -1n]]
              ],
              [
                sym("let"),
                [[sym("rrc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), sym("rem")]]],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("rrc"), -4n], [sym("=="), sym("rrc"), -11n]],
                  [sym("continue")]
                ],
                [sym("if"), [sym("<="), sym("rrc"), 0n], [sym("ret"), -1n]],
                [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("rrc")]],
                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rrc")]]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_read_exact",
      [[sym("fd"), sym("i64")], [sym("buf_in"), sym("i64")], [sym("n_in"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("buf"), sym("i64"), sym("buf_in")], [sym("rem"), sym("i64"), sym("n_in")]],
        [
          sym("while"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), sym("rem")]]],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), 0n]],
            [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("rc")]],
            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_write_all_chk",
      [[sym("fd"), sym("i64")], [sym("buf_in"), sym("i64")], [sym("n_in"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("buf"), sym("i64"), sym("buf_in")], [sym("rem"), sym("i64"), sym("n_in")]],
        [
          sym("while"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), sym("buf"), sym("rem")]]],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), -1n]],
            [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("rc")]],
            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_wait_reap",
      [[sym("pid"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0n, 0n],
        [
          sym("while"),
          [sym("=="), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0n, 0n], -4n],
          [sym("set!"), sym("pid"), sym("pid")]
        ],
        [
          sym("ret"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_reap_err",
      [[sym("pid"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("tries"), sym("i64"), 10n],
          [sym("status"), sym("i64"), 0n],
          [sym("got"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym(">"), sym("tries"), 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0n, 0n],
          [
            sym("let"),
            [[sym("wrc"), sym("i64"), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 1n, 0n]]],
            [sym("if"), [sym("=="), sym("wrc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym(">"), sym("wrc"), 0n],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("status"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0n]]
                ],
                [sym("set!"), sym("got"), 1n],
                [sym("break")]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("wrc"), 0n],
              [sym("progn"), [sym("set!"), sym("got"), 1n], [sym("break")]]
            ]
          ],
          [sym("set!"), sym("tries"), [sym("-"), sym("tries"), 1n]],
          [
            sym("if"),
            [sym(">"), sym("tries"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 5000000n],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("got"), 0n],
          [
            sym("progn"),
            [sym("sys-void"), sym("kill"), sym("pid"), 9n],
            [sym("set!"), sym("status"), [sym("call"), "rt_w2s_iso_wait_reap", sym("pid")]]
          ]
        ],
        [
          sym("let"),
          [[sym("sig"), sym("i64"), [sym("and"), sym("status"), 127n]]],
          [
            sym("if"),
            [sym("=="), sym("sig"), 31n],
            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_seccomp"]]
          ],
          [
            sym("if"),
            [sym("=="), sym("sig"), 24n],
            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_xcpu"]]
          ],
          [
            sym("if"),
            [sym("=="), sym("sig"), 11n],
            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_segv"]]
          ],
          [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_term"]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_move_fd_ge2",
      [[sym("fd_in"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym(">="), sym("fd_in"), 2n], [sym("ret"), sym("fd_in")]],
      [
        sym("let"),
        [[sym("nfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd_in"), 0n, 3n]]],
        [sym("ret"), sym("nfd")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_dup3_retry",
      [[sym("oldfd"), sym("i64")], [sym("newfd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("oldfd"), sym("newfd")], [sym("ret"), 0n]],
      [
        sym("while"),
        [sym("=="), 1n, 1n],
        [
          sym("let"),
          [[sym("rc"), sym("i64"), [sym("sys"), sym("dup3"), sym("oldfd"), sym("newfd"), 0n]]],
          [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
          [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), -1n]],
          [sym("ret"), 0n]
        ]
      ],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_b_xa_jit_sandbox_isolated",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("sb"), 2n], [sym("=="), sym("sb"), 1n]],
          [sym("progn"), [sym("call-void"), "rt_sb_cap_err"], [sym("ret"), [null]]]
        ]
      ],
      [
        sym("if"),
        [sym("and"), [sym("!="), sym("argc"), 6n], [sym("!="), sym("argc"), 7n]],
        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_arity"]]
      ],
      [
        sym("let*"),
        [
          [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
          [sym("forms"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0n, 8n, 0n]],
          [sym("fn_name"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1n, 8n, 0n]],
          [sym("fn_args"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 2n, 8n, 0n]],
          [sym("caps"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 3n, 8n, 0n]],
          [sym("mem_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 4n, 8n, 0n]],
          [sym("steps_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 5n, 8n, 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("fw"), sym("i64"), [sym("val->i64"), sym("forms")]],
            [sym("ftg"), sym("i64"), [sym("and"), sym("fw"), 7n]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("fw"), 7n], [sym("!="), sym("ftg"), 1n]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), sym("ftg"), 2n],
                [sym("u>"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("fw"), 2n]], 8n], 1048576n]
              ],
              [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_forms"]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("fnw"), sym("i64"), [sym("val->i64"), sym("fn_name")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("fnw"), 7n], 2n],
            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fn"]]
          ],
          [
            sym("let*"),
            [
              [sym("fno"), sym("i64"), [sym("-"), sym("fnw"), 2n]],
              [sym("fnlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fno")], 8n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("fnlen"), 1n], [sym(">"), sym("fnlen"), 255n]],
              [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fn"]]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("fnlen")],
              [
                sym("if"),
                [
                  sym("=="),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("fno"), 16n]], sym("i")]
                  ],
                  0n
                ],
                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fn"]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("aw"), sym("i64"), [sym("val->i64"), sym("fn_args")]]],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("aw"), 7n], [sym("!="), [sym("and"), sym("aw"), 7n], 1n]],
            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_args"]]
          ]
        ],
        [
          sym("let"),
          [[sym("cw"), sym("i64"), [sym("val->i64"), sym("caps")]]],
          [
            sym("if"),
            [sym("!="), sym("cw"), 7n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("cw"), 7n], 2n],
                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_caps"]]
              ],
              [
                sym("let"),
                [[sym("co"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cw"), 2n]]]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("!="), [sym("load"), sym("i64"), sym("co"), 8n], 4n],
                    [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("co"), 16n]], 1701736302n]
                  ],
                  [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_caps"]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("mw"), sym("i64"), [sym("val->i64"), sym("mem_v")]],
            [sym("sw"), sym("i64"), [sym("val->i64"), sym("steps_v")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
              [sym("!="), [sym("and"), sym("sw"), 7n], 0n]
            ],
            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
          ],
          [
            sym("let"),
            [
              [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
              [sym("ms"), sym("i64"), [sym("sar"), sym("sw"), 3n]],
              [sym("tmo_ms"), sym("i64"), 5000n]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("mb"), 1n],
                [sym(">"), sym("mb"), 67108864n],
                [sym("<"), sym("ms"), 1n],
                [sym(">"), sym("ms"), 1000000000n]
              ],
              [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
            ],
            [
              sym("if"),
              [sym("=="), sym("argc"), 7n],
              [
                sym("let"),
                [
                  [
                    sym("tw"),
                    sym("i64"),
                    [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 6n, 8n, 0n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("tw"), 7n], 0n],
                  [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
                ],
                [sym("set!"), sym("tmo_ms"), [sym("sar"), sym("tw"), 3n]],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("tmo_ms"), 1n], [sym(">"), sym("tmo_ms"), 60000n]],
                  [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("req_p"), sym("i64"), [sym("call"), "rt_alloc", 56n]],
                [sym("req_pp"), sym("ptr"), [sym("i64->ptr"), sym("req_p")]]
              ],
              [sym("store"), sym("i64"), sym("req_pp"), 0n, 14440n],
              [sym("store"), sym("i64"), sym("req_pp"), 8n, 5n],
              [sym("storex"), sym("val"), sym("req_pp"), 0n, 8n, 16n, sym("forms")],
              [sym("storex"), sym("val"), sym("req_pp"), 1n, 8n, 16n, sym("fn_name")],
              [sym("storex"), sym("val"), sym("req_pp"), 2n, 8n, 16n, sym("fn_args")],
              [sym("storex"), sym("val"), sym("req_pp"), 3n, 8n, 16n, sym("mem_v")],
              [sym("storex"), sym("val"), sym("req_pp"), 4n, 8n, 16n, sym("steps_v")],
              [
                sym("let*"),
                [
                  [sym("req"), sym("val"), [sym("i64->val"), [sym("or"), sym("req_p"), 5n]]],
                  [sym("ipc_buf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4198400n, 3n, 34n, -1n, 0n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("ipc_buf"), 0n], [sym("u>"), sym("ipc_buf"), -4096n]],
                  [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_enc"]]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("enc_len"),
                      sym("i64"),
                      [sym("call"), "rt_w2s_iso_encode_into", sym("req"), [sym("+"), sym("ipc_buf"), 24n], 4194304n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("enc_len"), 0n], [sym("u>"), sym("enc_len"), 4194304n]],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                      [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_enc"]]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("p0"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                      [sym("p1"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                    ],
                    [
                      sym("if"),
                      [sym("<"), [sym("sys"), sym("pipe2"), sym("p0"), 524288n], 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_pipe"]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), [sym("sys"), sym("pipe2"), sym("p1"), 524288n], 0n],
                      [
                        sym("progn"),
                        [
                          sym("sys-void"),
                          sym("close"),
                          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 0n]]
                        ],
                        [
                          sym("sys-void"),
                          sym("close"),
                          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 4n]]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_pipe"]]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [
                          sym("p0_rd"),
                          sym("i64"),
                          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 0n]]
                        ],
                        [
                          sym("p0_wr"),
                          sym("i64"),
                          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 4n]]
                        ],
                        [
                          sym("p1_rd"),
                          sym("i64"),
                          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0n]]
                        ],
                        [
                          sym("p1_wr"),
                          sym("i64"),
                          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4n]]
                        ],
                        [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17n, 0n, 0n, 0n, 0n]]
                      ],
                      [
                        sym("if"),
                        [sym("<"), sym("pid"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("p0_rd")],
                          [sym("sys-void"), sym("close"), sym("p0_wr")],
                          [sym("sys-void"), sym("close"), sym("p1_rd")],
                          [sym("sys-void"), sym("close"), sym("p1_wr")],
                          [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                          [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fork"]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("pid"), 0n],
                        [
                          sym("let"),
                          [
                            [sym("fd_in"), sym("i64"), [sym("call"), "rt_w2s_iso_move_fd_ge2", sym("p0_rd")]],
                            [sym("fd_out"), sym("i64"), [sym("call"), "rt_w2s_iso_move_fd_ge2", sym("p1_wr")]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("<"), sym("fd_in"), 0n],
                              [sym("<"), sym("fd_out"), 0n],
                              [sym("<"), [sym("call"), "rt_w2s_iso_dup3_retry", sym("fd_in"), 0n], 0n],
                              [sym("<"), [sym("call"), "rt_w2s_iso_dup3_retry", sym("fd_out"), 1n], 0n]
                            ],
                            [sym("sys-void"), sym("exit_group"), 127n]
                          ],
                          [sym("sys-void"), sym("close"), 2n],
                          [sym("if"), [sym(">"), sym("fd_in"), 2n], [sym("sys-void"), sym("close"), sym("fd_in")]],
                          [sym("if"), [sym(">"), sym("fd_out"), 2n], [sym("sys-void"), sym("close"), sym("fd_out")]],
                          [
                            sym("if"),
                            [sym("<"), [sym("sys"), sym("close_range"), 3n, 4294967295n, 0n], 0n],
                            [
                              sym("let"),
                              [[sym("cfd"), sym("i64"), 3n]],
                              [
                                sym("while"),
                                [sym("<="), sym("cfd"), 1024n],
                                [sym("sys-void"), sym("close"), sym("cfd")],
                                [sym("set!"), sym("cfd"), [sym("+"), sym("cfd"), 1n]]
                              ]
                            ]
                          ],
                          [
                            sym("let"),
                            [
                              [sym("av_exec"), sym("ptr"), [sym("alloca"), 40n]],
                              [sym("ev_exec"), sym("ptr"), [sym("alloca"), 8n]],
                              [sym("notc"), sym("i64"), 0n],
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
                              [sym("ai"), sym("i64"), 1n]
                            ],
                            [
                              sym("while"),
                              [sym("<"), sym("ai"), sym("argc")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("ap"),
                                    sym("i64"),
                                    [
                                      sym("load"),
                                      sym("i64"),
                                      [sym("i64->ptr"), [sym("+"), sym("argv_base"), [sym("shl"), sym("ai"), 3n]]],
                                      0n
                                    ]
                                  ]
                                ],
                                [sym("if"), [sym("=="), sym("ap"), 0n], [sym("break")]],
                                [
                                  sym("if"),
                                  [
                                    sym("!="),
                                    [
                                      sym("call"),
                                      "rt_w2s_cstr_eq",
                                      sym("ap"),
                                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_dashdash"]], 2n], 16n]
                                    ],
                                    0n
                                  ],
                                  [sym("break")]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("!="),
                                    [
                                      sym("call"),
                                      "rt_w2s_cstr_eq",
                                      sym("ap"),
                                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_notc_flag"]], 2n], 16n]
                                    ],
                                    0n
                                  ],
                                  [
                                    sym("progn"),
                                    [sym("set!"), sym("notc"), [sym("or"), sym("notc"), 1n]],
                                    [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1n]],
                                    [sym("continue")]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("!="),
                                    [
                                      sym("call"),
                                      "rt_w2s_cstr_eq",
                                      sym("ap"),
                                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_strict_flag"]], 2n], 16n]
                                    ],
                                    0n
                                  ],
                                  [
                                    sym("progn"),
                                    [sym("set!"), sym("notc"), [sym("or"), sym("notc"), 2n]],
                                    [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1n]],
                                    [sym("continue")]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("or"),
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_call"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_args"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_arg"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_intarg"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_farg"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_farg2"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_larg"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_lman"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_out"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_oelf"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_ohex"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_jit"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_gcsz"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_gcth"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_bench"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_rinit"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_rstep"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_rrep"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_tsep"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_sfile"]], 2n], 16n]
                                      ],
                                      0n
                                    ],
                                    [
                                      sym("!="),
                                      [
                                        sym("call"),
                                        "rt_w2s_cstr_eq",
                                        sym("ap"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_s"]], 2n], 16n]
                                      ],
                                      0n
                                    ]
                                  ],
                                  [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 2n]],
                                  [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1n]]
                                ]
                              ]
                            ],
                            [
                              sym("store"),
                              sym("i64"),
                              sym("av_exec"),
                              0n,
                              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_self_exe"]], 2n], 16n]
                            ],
                            [
                              sym("store"),
                              sym("i64"),
                              sym("av_exec"),
                              8n,
                              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_worker_flag"]], 2n], 16n]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("notc"), 3n],
                              [
                                sym("progn"),
                                [
                                  sym("store"),
                                  sym("i64"),
                                  sym("av_exec"),
                                  16n,
                                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_notc_flag"]], 2n], 16n]
                                ],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  sym("av_exec"),
                                  24n,
                                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_strict_flag"]], 2n], 16n]
                                ],
                                [sym("store"), sym("i64"), sym("av_exec"), 32n, 0n]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("notc"), 1n],
                                [
                                  sym("progn"),
                                  [
                                    sym("store"),
                                    sym("i64"),
                                    sym("av_exec"),
                                    16n,
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_notc_flag"]], 2n], 16n]
                                  ],
                                  [sym("store"), sym("i64"), sym("av_exec"), 24n, 0n]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("notc"), 2n],
                                  [
                                    sym("progn"),
                                    [
                                      sym("store"),
                                      sym("i64"),
                                      sym("av_exec"),
                                      16n,
                                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_strict_flag"]], 2n], 16n]
                                    ],
                                    [sym("store"), sym("i64"), sym("av_exec"), 24n, 0n]
                                  ],
                                  [sym("store"), sym("i64"), sym("av_exec"), 16n, 0n]
                                ]
                              ]
                            ],
                            [sym("store"), sym("i64"), sym("ev_exec"), 0n, 0n],
                            [
                              sym("sys-void"),
                              sym("execve"),
                              [sym("load"), sym("i64"), sym("av_exec"), 0n],
                              [sym("ptr->i64"), sym("av_exec")],
                              [sym("ptr->i64"), sym("ev_exec")]
                            ],
                            [sym("sys-void"), sym("exit_group"), 127n]
                          ]
                        ]
                      ],
                      [sym("sys-void"), sym("close"), sym("p0_rd")],
                      [sym("sys-void"), sym("close"), sym("p1_wr")],
                      [
                        sym("let"),
                        [[sym("deadline"), sym("i64"), [sym("+"), [sym("call"), "rt_w2s_iso_now_ms"], sym("tmo_ms")]]],
                        [
                          sym("store"),
                          sym("i32"),
                          [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20n]],
                          0n,
                          [sym("trunc"), sym("i32"), sym("enc_len")]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("wrc"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_w2s_iso_write_timed",
                                sym("p0_wr"),
                                [sym("+"), sym("ipc_buf"), 20n],
                                [sym("+"), sym("enc_len"), 4n],
                                sym("deadline")
                              ]
                            ]
                          ],
                          [sym("sys-void"), sym("close"), sym("p0_wr")],
                          [
                            sym("if"),
                            [sym("=="), sym("wrc"), -2n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("p1_rd")],
                              [sym("sys-void"), sym("kill"), sym("pid"), 9n],
                              [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                              [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                              [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_timeout"]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("<"), sym("wrc"), 0n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("p1_rd")],
                              [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                              [sym("tailcall"), "rt_w2s_iso_reap_err", sym("pid")]
                            ]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("rrc"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_w2s_iso_read_timed",
                                sym("p1_rd"),
                                [sym("+"), sym("ipc_buf"), 20n],
                                4n,
                                sym("deadline")
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("rrc"), -2n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("p1_rd")],
                              [sym("sys-void"), sym("kill"), sym("pid"), 9n],
                              [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                              [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                              [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_timeout"]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("<"), sym("rrc"), 0n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("p1_rd")],
                              [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                              [sym("tailcall"), "rt_w2s_iso_reap_err", sym("pid")]
                            ]
                          ]
                        ],
                        [
                          sym("let"),
                          [
                            [
                              sym("rep_len"),
                              sym("i64"),
                              [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20n]], 0n]
                              ]
                            ],
                            [
                              sym("rep_cap"),
                              sym("i64"),
                              [
                                sym("if"),
                                [sym("<"), sym("mb"), 4096n],
                                4096n,
                                [sym("if"), [sym(">"), sym("mb"), 4194304n], 4194304n, sym("mb")]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("rep_len"), 1n], [sym("u>"), sym("rep_len"), sym("rep_cap")]],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("close"), sym("p1_rd")],
                              [sym("sys-void"), sym("kill"), sym("pid"), 9n],
                              [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                              [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                              [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_inv_rep"]]
                            ]
                          ],
                          [
                            sym("let"),
                            [
                              [
                                sym("rrc2"),
                                sym("i64"),
                                [
                                  sym("call"),
                                  "rt_w2s_iso_read_timed",
                                  sym("p1_rd"),
                                  [sym("+"), sym("ipc_buf"), 24n],
                                  sym("rep_len"),
                                  sym("deadline")
                                ]
                              ]
                            ],
                            [sym("sys-void"), sym("close"), sym("p1_rd")],
                            [
                              sym("if"),
                              [sym("=="), sym("rrc2"), -2n],
                              [
                                sym("progn"),
                                [sym("sys-void"), sym("kill"), sym("pid"), 9n],
                                [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_timeout"]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("<"), sym("rrc2"), 0n],
                              [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                                [sym("tailcall"), "rt_w2s_iso_reap_err", sym("pid")]
                              ]
                            ]
                          ],
                          [sym("sys-void"), sym("kill"), sym("pid"), 9n],
                          [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                          [
                            sym("let*"),
                            [
                              [sym("bgt"), sym("ptr"), [sym("alloca"), 24n]],
                              [sym("nb0"), sym("i64"), [sym("shr"), sym("mb"), 3n]],
                              [
                                sym("nb1"),
                                sym("i64"),
                                [
                                  sym("if"),
                                  [sym("<"), sym("nb0"), 512n],
                                  512n,
                                  [sym("if"), [sym(">"), sym("nb0"), 262144n], 262144n, sym("nb0")]
                                ]
                              ],
                              [sym("mb0"), sym("i64"), [sym("shr"), sym("mb"), 8n]],
                              [
                                sym("mb1"),
                                sym("i64"),
                                [
                                  sym("if"),
                                  [sym("<"), sym("mb0"), 64n],
                                  64n,
                                  [sym("if"), [sym(">"), sym("mb0"), 65536n], 65536n, sym("mb0")]
                                ]
                              ],
                              [sym("rbuf"), sym("i64"), [sym("+"), sym("ipc_buf"), 24n]],
                              [sym("rend"), sym("i64"), [sym("+"), sym("rbuf"), sym("rep_len")]]
                            ],
                            [sym("store"), sym("i64"), sym("bgt"), 0n, 1024n],
                            [sym("store"), sym("i64"), sym("bgt"), 8n, sym("nb1")],
                            [sym("store"), sym("i64"), sym("bgt"), 16n, sym("mb1")],
                            [
                              sym("if"),
                              [
                                sym("!="),
                                [sym("call"), "rt_w2p_validate_wire", sym("rbuf"), sym("rend"), 0n, [sym("ptr->i64"), sym("bgt")]],
                                sym("rend")
                              ],
                              [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_inv_rep"]]
                              ]
                            ]
                          ],
                          [
                            sym("let*"),
                            [
                              [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                              [sym("ok_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("ipc_buf")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 4198400n],
                            [
                              sym("let"),
                              [
                                [
                                  sym("rep"),
                                  sym("val"),
                                  [
                                    sym("call"),
                                    "rt_w2s_iso_decode_from",
                                    [sym("+"), sym("ipc_buf"), 24n],
                                    sym("rep_len"),
                                    sym("ok_i")
                                  ]
                                ],
                                [sym("ok"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok_i")], 0n]]
                              ],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                              [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400n],
                              [
                                sym("if"),
                                [sym("=="), sym("ok"), 0n],
                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_inv_rep"]]
                              ],
                              [
                                sym("let"),
                                [[sym("rw"), sym("i64"), [sym("val->i64"), sym("rep")]]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("rw"), 7n], 5n],
                                  [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_mal_rep"]]
                                ],
                                [
                                  sym("let"),
                                  [[sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("rw"), 5n]]]],
                                  [
                                    sym("if"),
                                    [
                                      sym("or"),
                                      [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("rp"), 0n], 248n], 104n],
                                      [sym("!="), [sym("load"), sym("i64"), sym("rp"), 8n], 2n]
                                    ],
                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_mal_rep"]]
                                  ],
                                  [
                                    sym("let*"),
                                    [
                                      [sym("tag_v"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
                                      [
                                        sym("ok_sym"),
                                        sym("val"),
                                        [
                                          sym("call"),
                                          "rt_intern_buf",
                                          [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_ok"]], 2n], 16n],
                                          2n
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("=="), [sym("val->i64"), sym("tag_v")], [sym("val->i64"), sym("ok_sym")]],
                                      [sym("ret"), sym("rep")]
                                    ],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("rp2"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rep")], 5n]]],
                                        [sym("tag2"), sym("val"), [sym("load"), sym("val"), sym("rp2"), 16n]],
                                        [
                                          sym("err_sym"),
                                          sym("val"),
                                          [
                                            sym("call"),
                                            "rt_intern_buf",
                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_err"]], 2n], 16n],
                                            3n
                                          ]
                                        ]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), [sym("val->i64"), sym("tag2")], [sym("val->i64"), sym("err_sym")]],
                                        [sym("ret"), sym("rep")]
                                      ]
                                    ],
                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_mal_rep"]]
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_set_rlimit",
      [[sym("res"), sym("i64")], [sym("lim_in"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("rl"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("rl_i"), sym("i64"), [sym("ptr->i64"), sym("rl")]],
          [sym("lim"), sym("i64"), sym("lim_in")]
        ],
        [
          sym("if"),
          [sym("=="), [sym("sys"), sym("prlimit64"), 0n, sym("res"), 0n, sym("rl_i")], 0n],
          [
            sym("let"),
            [[sym("hmax"), sym("i64"), [sym("load"), sym("i64"), sym("rl"), 8n]]],
            [sym("if"), [sym("u<"), sym("hmax"), sym("lim")], [sym("set!"), sym("lim"), sym("hmax")]]
          ]
        ],
        [sym("store"), sym("i64"), sym("rl"), 0n, sym("lim")],
        [sym("store"), sym("i64"), sym("rl"), 8n, sym("lim")],
        [
          sym("if"),
          [sym("<"), [sym("sys"), sym("prlimit64"), 0n, sym("res"), sym("rl_i"), 0n], 0n],
          [sym("sys-void"), sym("exit_group"), 125n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_iso_prctl",
      [[sym("opt"), sym("i64")], [sym("a2"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("<"), [sym("sys"), sym("prctl"), sym("opt"), sym("a2"), 0n, 0n, 0n], 0n],
        [sym("sys-void"), sym("exit_group"), 124n]
      ]
    ],
    [
      sym("routine"),
      "rt_sandbox_worker_main",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("call-void"), "rt_w2s_iso_set_rlimit", 4n, 0n],
      [sym("call-void"), "rt_w2s_iso_set_rlimit", 1n, 0n],
      [sym("call-void"), "rt_w2s_iso_set_rlimit", 6n, 0n],
      [sym("call-void"), "rt_w2s_iso_set_rlimit", 7n, 4n],
      [sym("call-void"), "rt_w2s_iso_set_rlimit", 0n, 60n],
      [sym("call-void"), "rt_w2s_iso_set_rlimit", 9n, 536870912n],
      [sym("call-void"), "rt_w2s_iso_prctl", 1n, 9n],
      [sym("call-void"), "rt_w2s_iso_prctl", 4n, 0n],
      [sym("call-void"), "rt_w2s_iso_prctl", 38n, 1n],
      [
        sym("let*"),
        [
          [sym("bpf_buf"), sym("ptr"), [sym("alloca"), 512n]],
          [
            sym("n_insns"),
            sym("i64"),
            [sym("call"), "rt_build_seccomp_bpf", sym("bpf_buf"), [sym("arch-id")]]
          ],
          [sym("prog"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [sym("store"), sym("i16"), sym("prog"), 0n, [sym("trunc"), sym("i16"), sym("n_insns")]],
        [sym("store"), sym("i64"), sym("prog"), 8n, [sym("ptr->i64"), sym("bpf_buf")]],
        [
          sym("if"),
          [sym("!="), [sym("sys"), sym("seccomp"), 1n, 0n, [sym("ptr->i64"), sym("prog")]], 0n],
          [sym("sys-void"), sym("exit_group"), 123n]
        ]
      ],
      [
        sym("let"),
        [[sym("ipc_buf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 4198400n, 3n, 34n, -1n, 0n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("ipc_buf"), 0n], [sym("u>"), sym("ipc_buf"), -4096n]],
          [sym("sys-void"), sym("exit_group"), 1n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_w2s_iso_read_exact", 0n, [sym("+"), sym("ipc_buf"), 20n], 4n], 0n],
          [sym("sys-void"), sym("exit_group"), 1n]
        ],
        [
          sym("let"),
          [
            [
              sym("req_len"),
              sym("i64"),
              [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20n]], 0n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("req_len"), 1n], [sym("u>"), sym("req_len"), 4194304n]],
            [sym("sys-void"), sym("exit_group"), 1n]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("call"), "rt_w2s_iso_read_exact", 0n, [sym("+"), sym("ipc_buf"), 24n], sym("req_len")],
              0n
            ],
            [sym("sys-void"), sym("exit_group"), 1n]
          ],
          [
            sym("let*"),
            [
              [sym("ok_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [
                sym("req"),
                sym("val"),
                [
                  sym("call"),
                  "rt_w2s_iso_decode_from",
                  [sym("+"), sym("ipc_buf"), 24n],
                  sym("req_len"),
                  sym("ok_i")
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok_i")], 0n], 0n],
              [sym("sys-void"), sym("exit_group"), 1n]
            ],
            [
              sym("let"),
              [[sym("rw"), sym("i64"), [sym("val->i64"), sym("req")]]],
              [sym("if"), [sym("!="), [sym("and"), sym("rw"), 7n], 5n], [sym("sys-void"), sym("exit_group"), 1n]],
              [
                sym("let"),
                [[sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("rw"), 5n]]]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("rp"), 0n], 248n], 104n],
                    [sym("!="), [sym("load"), sym("i64"), sym("rp"), 8n], 5n]
                  ],
                  [sym("sys-void"), sym("exit_group"), 1n]
                ],
                [
                  sym("let*"),
                  [
                    [sym("forms"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
                    [sym("fn_name"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24n]],
                    [sym("fn_args"), sym("val"), [sym("load"), sym("val"), sym("rp"), 32n]],
                    [sym("mem_v"), sym("val"), [sym("load"), sym("val"), sym("rp"), 40n]],
                    [sym("mem_v_orig"), sym("val"), sym("mem_v")],
                    [sym("steps_v"), sym("val"), [sym("load"), sym("val"), sym("rp"), 48n]],
                    [sym("rep"), sym("val"), [null]],
                    [sym("parse_err"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("forms")], 7n], 2n],
                    [
                      sym("let"),
                      [
                        [sym("fo"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("forms")], 2n]]],
                        [sym("mw"), sym("i64"), [sym("val->i64"), sym("mem_v")]],
                        [sym("sw"), sym("i64"), [sym("val->i64"), sym("steps_v")]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("u>"), [sym("load"), sym("i64"), sym("fo"), 8n], 1048576n],
                          [sym("!="), [sym("and"), sym("mw"), 7n], 0n],
                          [sym("!="), [sym("and"), sym("sw"), 7n], 0n]
                        ],
                        [sym("sys-void"), sym("exit_group"), 1n]
                      ],
                      [
                        sym("let"),
                        [
                          [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3n]],
                          [sym("ms"), sym("i64"), [sym("sar"), sym("sw"), 3n]]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("<"), sym("mb"), 1n],
                            [sym(">"), sym("mb"), 67108864n],
                            [sym("<"), sym("ms"), 1n],
                            [sym(">"), sym("ms"), 1000000000n]
                          ],
                          [sym("sys-void"), sym("exit_group"), 1n]
                        ],
                        [
                          sym("let"),
                          [
                            [sym("pav"), sym("ptr"), [sym("alloca"), 8n]],
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                            [sym("cur_hl"), sym("i64"), [sym("hl-get")]]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n, sym("cur_hl")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424n]], 0n, 0n],
                          [
                            sym("let"),
                            [[sym("end_mb"), sym("i64"), [sym("+"), sym("cur_hp"), sym("mb")]]],
                            [
                              sym("if"),
                              [sym("and"), [sym("u>="), sym("end_mb"), sym("cur_hp")], [sym("u<"), sym("end_mb"), sym("cur_hl")]],
                              [sym("hl-set"), sym("end_mb")]
                            ]
                          ],
                          [sym("store"), sym("val"), sym("pav"), 0n, sym("forms")],
                          [
                            sym("let"),
                            [
                              [
                                sym("pres"),
                                sym("val"),
                                [
                                  sym("call-rt"),
                                  "rt_jit_invoke_tramp",
                                  [sym("sym-addr"), "rt_parse_lisp"],
                                  1n,
                                  [sym("ptr->i64"), sym("pav")],
                                  2n,
                                  sym("ms"),
                                  sym("mb"),
                                  0n
                                ]
                              ],
                              [
                                sym("orig_hl"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n]
                              ]
                            ],
                            [sym("if"), [sym("!="), sym("orig_hl"), 0n], [sym("hl-set"), sym("orig_hl")]],
                            [
                              sym("let*"),
                              [
                                [sym("prp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pres")], 5n]]],
                                [sym("ptag"), sym("val"), [sym("load"), sym("val"), sym("prp"), 16n]],
                                [sym("pval"), sym("val"), [sym("load"), sym("val"), sym("prp"), 24n]],
                                [
                                  sym("ok_sym"),
                                  sym("val"),
                                  [
                                    sym("call"),
                                    "rt_intern_buf",
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_ok"]], 2n], 16n],
                                    2n
                                  ]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("=="), [sym("val->i64"), sym("ptag")], [sym("val->i64"), sym("ok_sym")]],
                                [
                                  sym("let*"),
                                  [
                                    [
                                      sym("rem_ms"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n]
                                    ],
                                    [
                                      sym("rem_m"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
                                    ],
                                    [
                                      sym("sbhp"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n]
                                    ],
                                    [
                                      sym("oom_f"),
                                      sym("i64"),
                                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424n]], 0n]
                                    ],
                                    [sym("cur_hp2"), sym("i64"), [sym("hp-get")]],
                                    [
                                      sym("cur_used"),
                                      sym("i64"),
                                      [sym("if"), [sym("u>"), sym("cur_hp2"), sym("sbhp")], [sym("-"), sym("cur_hp2"), sym("sbhp")], 0n]
                                    ],
                                    [
                                      sym("rem_mb"),
                                      sym("i64"),
                                      [sym("if"), [sym("!="), sym("oom_f"), 0n], 0n, [sym("-"), sym("rem_m"), sym("cur_used")]]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("<="), sym("rem_mb"), 0n],
                                    [
                                      sym("progn"),
                                      [sym("set!"), sym("rep"), [sym("call"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_msg_sb_mem"]]],
                                      [sym("set!"), sym("parse_err"), 1n]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("<="), sym("rem_ms"), 0n],
                                      [
                                        sym("progn"),
                                        [sym("set!"), sym("rep"), [sym("call"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_msg_sb_fuel"]]],
                                        [sym("set!"), sym("parse_err"), 1n]
                                      ],
                                      [
                                        sym("progn"),
                                        [sym("set!"), sym("mem_v"), [sym("fix-word"), [sym("shl"), sym("rem_mb"), 3n]]],
                                        [sym("set!"), sym("steps_v"), [sym("fix-word"), [sym("shl"), sym("rem_ms"), 3n]]],
                                        [sym("set!"), sym("forms"), sym("pval")]
                                      ]
                                    ]
                                  ]
                                ],
                                [sym("progn"), [sym("set!"), sym("rep"), sym("pres")], [sym("set!"), sym("parse_err"), 1n]]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("parse_err"), 0n],
                    [
                      sym("let"),
                      [[sym("sba"), sym("ptr"), [sym("alloca"), 48n]]],
                      [sym("storex"), sym("val"), sym("sba"), 0n, 8n, 0n, sym("forms")],
                      [sym("storex"), sym("val"), sym("sba"), 1n, 8n, 0n, sym("fn_name")],
                      [sym("storex"), sym("val"), sym("sba"), 2n, 8n, 0n, sym("fn_args")],
                      [sym("storex"), sym("val"), sym("sba"), 3n, 8n, 0n, [sym("data"), "rt_d_w2s_iso_none"]],
                      [sym("storex"), sym("val"), sym("sba"), 4n, 8n, 0n, sym("mem_v")],
                      [sym("storex"), sym("val"), sym("sba"), 5n, 8n, 0n, sym("steps_v")],
                      [sym("set!"), sym("rep"), [sym("call"), "rt_w2s_sb_common", 6n, sym("sba"), 0n]]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("mw_o"), sym("i64"), [sym("val->i64"), sym("mem_v_orig")]],
                      [
                        sym("mb_o"),
                        sym("i64"),
                        [sym("if"), [sym("=="), [sym("and"), sym("mw_o"), 7n], 0n], [sym("sar"), sym("mw_o"), 3n], 4194304n]
                      ],
                      [
                        sym("rep_cap"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("<"), sym("mb_o"), 4096n],
                          4096n,
                          [sym("if"), [sym(">"), sym("mb_o"), 4194304n], 4194304n, sym("mb_o")]
                        ]
                      ],
                      [
                        sym("rep_len"),
                        sym("i64"),
                        [sym("call"), "rt_w2s_iso_encode_into", sym("rep"), [sym("+"), sym("ipc_buf"), 24n], sym("rep_cap")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("or"), [sym("<="), sym("rep_len"), 0n], [sym("u>"), sym("rep_len"), sym("rep_cap")]],
                      [
                        sym("let"),
                        [[sym("er"), sym("val"), [sym("call"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_rep_big"]]]],
                        [
                          sym("set!"),
                          sym("rep_len"),
                          [sym("call"), "rt_w2s_iso_encode_into", sym("er"), [sym("+"), sym("ipc_buf"), 24n], 4096n]
                        ],
                        [
                          sym("if"),
                          [sym("or"), [sym("<="), sym("rep_len"), 0n], [sym("u>"), sym("rep_len"), 4096n]],
                          [sym("sys-void"), sym("exit_group"), 1n]
                        ]
                      ]
                    ],
                    [
                      sym("store"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20n]],
                      0n,
                      [sym("trunc"), sym("i32"), sym("rep_len")]
                    ],
                    [
                      sym("call-void"),
                      "rt_w2s_iso_write_all_chk",
                      1n,
                      [sym("+"), sym("ipc_buf"), 20n],
                      [sym("+"), sym("rep_len"), 4n]
                    ],
                    [sym("sys-void"), sym("exit_group"), 0n],
                    [sym("ret")]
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
 * Returns the Wave 2 Sandbox region cache (rt_w2s_jit_acquire / rt_w2s_jit_release) and the JIT-unit constant
 * freeze hooks (rt_w2s_freeze_chain_roots, rt_w2s_freeze_chain_gc, rt_w2s_cli_freeze, rt_w2s_jit_init_freeze).
 */
export function xaAirRtW2sPoolRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2s_jit_acquire",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let"),
            [[sym("cells"), sym("i64"), [sym("call"), "rt_w2s_jit_cache_cells"]], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 2n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("i64"), [sym("+"), sym("cells"), [sym("+"), 24n, [sym("shl"), sym("i"), 3n]]]],
                  [sym("r"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("r"), 0n],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n, sym("r"), 0n],
                    [sym("if"), sym("ok"), [sym("ret"), sym("r")]]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("tailcall"), "rt_w2s_jit_mmap"]
          ]
        ],
        [sym("portable"), [sym("tailcall"), "rt_w2s_jit_mmap"]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jit_release",
      [[sym("base"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let"),
            [[sym("ext"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554344n]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>"), sym("ext"), 1048576n],
                [
                  sym("and"),
                  [sym("!="), sym("ext"), 0n],
                  [sym("<"), [sym("sys"), sym("mprotect"), sym("base"), sym("ext"), 3n], 0n]
                ]
              ],
              [sym("progn"), [sym("sys-void"), sym("munmap"), sym("base"), 33554432n], [sym("ret")]]
            ],
            [
              sym("if"),
              [sym("!="), sym("ext"), 0n],
              [sym("memset"), [sym("i64->ptr"), sym("base")], 0n, sym("ext")]
            ],
            [sym("memset"), [sym("i64->ptr"), [sym("+"), sym("base"), 33554344n]], 0n, 88n],
            [
              sym("let"),
              [[sym("cells"), sym("i64"), [sym("call"), "rt_w2s_jit_cache_cells"]], [sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), 2n],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [
                    sym("cas"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("cells"), [sym("+"), 24n, [sym("shl"), sym("i"), 3n]]]],
                    0n,
                    0n,
                    sym("base")
                  ],
                  [sym("if"), sym("ok"), [sym("ret")]]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("sys-void"), sym("munmap"), sym("base"), 33554432n]
          ]
        ],
        [sym("portable"), [sym("sys-void"), sym("munmap"), sym("base"), 33554432n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_freeze_chain_roots",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("node"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 400n]], 0n]
          ],
          [sym("changed"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("!="), sym("node"), 0n],
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554408n]], 0n]
              ],
              [
                sym("hi"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554416n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("while"),
                [sym("u<"), sym("cur"), sym("hi")],
                [
                  sym("let*"),
                  [
                    [sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("fv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("v")]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("fv"), sym("v")],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("fv")],
                      [sym("set!"), sym("changed"), 1n]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8n]]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("node"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
          ]
        ],
        [sym("ret"), sym("changed")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_freeze_chain_gc",
      null,
      sym("->"),
      [sym("i64")],
      [
        sym("let*"),
        [
          [sym("sb"), sym("i64"), [sym("call"), "rt_w2s_freeze_enter"]],
          [sym("gc"), sym("i64"), [sym("call"), "rt_w2s_freeze_chain_roots"]]
        ],
        [
          sym("if"),
          [sym("!="), sym("gc"), 0n],
          [sym("progn"), [sym("tc-store"), sym("is-major"), 1n], [sym("call-void"), "rt_gc_entry"]]
        ],
        [sym("call-void"), "rt_w2s_freeze_leave", sym("sb"), sym("gc")],
        [sym("ret"), sym("gc")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_cli_freeze",
      [[sym("late"), sym("i64")]],
      sym("->"),
      null,
      [
        sym("if"),
        [
          sym("=="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [
            sym("node"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 400n]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("node"), 0n], [sym("ret")]],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352n]], 0n],
            2n
          ],
          [sym("ret")]
        ],
        [
          sym("let*"),
          [
            [sym("sb"), sym("i64"), [sym("call"), "rt_w2s_freeze_enter"]],
            [sym("moved"), sym("i64"), [sym("call"), "rt_w2s_freeze_chain_roots"]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("moved"), 0n], [sym("!="), sym("late"), 0n]],
            [sym("progn"), [sym("tc-store"), sym("is-major"), 1n], [sym("call-void"), "rt_gc_entry"]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("moved"), 0n], [sym("=="), sym("late"), 0n]],
            [sym("call-void"), "rt_w1s_fwd_all_roots"]
          ],
          [
            sym("tailcall"),
            "rt_w2s_freeze_leave",
            sym("sb"),
            [sym("if"), [sym("=="), sym("late"), 0n], 0n, sym("moved")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_jit_init_freeze",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w2s_cli_freeze", 0n]
    ],
    [
      sym("routine"),
      "rt_w2s_freeze_enter",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
        [sym("if"), [sym("=="), sym("sb"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("slim"), 0n],
              [sym("u<="), [sym("-"), [sym("fp-get")], 16384n], sym("slim")]
            ],
            [sym("call-void"), "rt_sb_stack_err"]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("sb"), 2n],
          [
            sym("let*"),
            [
              [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]],
              [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
              [sym("sbhp"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 408n]],
              [
                sym("used"),
                sym("i64"),
                [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0n]
              ],
              [sym("mlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336n]]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("tc_p"),
              336n,
              [sym("if"), [sym("u>"), sym("used"), sym("mlft")], 0n, [sym("-"), sym("mlft"), sym("used")]]
            ],
            [sym("store"), sym("i64"), sym("tc_p"), 408n, sym("cur_hp")],
            [sym("store"), sym("i64"), sym("tc_p"), 416n, sym("cur_hp")]
          ]
        ],
        [sym("tc-store"), sym("sandbox"), 0n],
        [sym("ret"), sym("sb")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2s_freeze_leave",
      [[sym("sb"), sym("i64")], [sym("gc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("sb"), 0n], [sym("ret")]],
      [
        sym("if"),
        [sym("and"), [sym("=="), sym("sb"), 2n], [sym("!="), sym("gc"), 0n]],
        [
          sym("let*"),
          [
            [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]],
            [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
            [sym("cur_hl"), sym("i64"), [sym("hl-get")]],
            [sym("mlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336n]]
          ],
          [sym("store"), sym("i64"), sym("tc_p"), 368n, sym("cur_hl")],
          [sym("store"), sym("i64"), sym("tc_p"), 408n, sym("cur_hp")],
          [sym("store"), sym("i64"), sym("tc_p"), 416n, sym("cur_hp")],
          [
            sym("if"),
            [sym("u<"), sym("mlft"), [sym("-"), sym("cur_hl"), sym("cur_hp")]],
            [sym("hl-set"), [sym("+"), sym("cur_hp"), sym("mlft")]]
          ]
        ]
      ],
      [sym("tc-store"), sym("sandbox"), sym("sb")]
    ]
  ];
}

/** Public export concatenating all Wave 2 Sandbox Alien-S v2 routine groups for AIR runtime assembly. */
export function xaAirRtW2sRoutines(): unknown {
  return xaAirRtW2sConcatRev(reverse(
    [
      xaAirRtW2sGuardRoutines(),
      xaAirRtW2sJitHelpers(),
      xaAirRtW2sJevRoutines(),
      xaAirRtW2sSbRoutines(),
      xaAirRtW2sIsoCodecRoutines(),
      xaAirRtW2sIsoRoutines(),
      xaAirRtW2sPoolRoutines()
    ]
  ), null);
}

