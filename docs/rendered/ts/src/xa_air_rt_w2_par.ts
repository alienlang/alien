// [Alien pure view (ts) | 32 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)

/** Stage-0 tail-recursive reverse-prepend helper used to flatten Wave 2 Parallel routine lists. */
export function xaAirRtW2pRevPrepend(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaAirRtW2pRevPrepend(tail(rxs), cons(head(rxs), acc));
  }
}

/** Stage-0 tail-recursive list append preserving element order without stack growth. */
export function xaAirRtW2pAppend(xs: unknown, ys: unknown): unknown {
  return xaAirRtW2pRevPrepend(reverse(xs), ys);
}

/** Tail-recursively folds a list of routine groups into a single reversed accumulator. */
export function xaAirRtW2pConcatRev(groups: unknown, acc: unknown): unknown {
  if ((groups === null)) {
    return acc;
  } else {
    return xaAirRtW2pConcatRev(tail(groups), xaAirRtW2pRevPrepend(head(groups), acc));
  }
}

/** Flattens Wave 2 Parallel routine-group lists in declaration order. */
export function xaAirRtW2pConcat(groups: unknown): unknown {
  return reverse(xaAirRtW2pConcatRev(groups, null));
}

/**
 * Builds the 256-byte ASCII lowercase map rt_intern_buf_ptr folds 1..4-byte names through (A-Z -> a-z, every
 * other byte unchanged, matching rt_w2p_copy_lower) in reverse countdown order.
 */
export function xaAirRtW2pLc256Rev(i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaAirRtW2pLc256Rev((i - 1n), cons((((i < 65n) || (i > 90n)) ? i : (i + 32n)), acc));
  }
}

/** Appends 8 little-endian mask bytes for one entry of rt_d_w2p_mask8 (low k bytes 255, high 8-k bytes 0). */
export function xaAirRtW2pMask8EntryRev(k: unknown, b: unknown, acc: unknown): unknown {
  if ((b < 0n)) {
    return acc;
  } else {
    return xaAirRtW2pMask8EntryRev(k, (b - 1n), cons(((b < k) ? 255n : 0n), acc));
  }
}

/** Builds the 64-byte little-endian u64 mask table rt_d_w2p_mask8[0..7] = (1 << (8*k)) - 1 for branchless 1..7B loads. */
export function xaAirRtW2pMask8Rev(k: unknown, acc: unknown): unknown {
  if ((k < 0n)) {
    return acc;
  } else {
    return xaAirRtW2pMask8Rev((k - 1n), xaAirRtW2pMask8EntryRev(k, 7n, acc));
  }
}

/**
 * Public export returning Wave 2 Parallel static (data ...) forms: actor/future/network errors,
 * monitor/result symbols, ALNODE02 handshake tags, /proc or /sys paths, and the symbol-interning lowercase/mask maps.
 */
export function xaAirRtW2pData(): unknown {
  return cons(
    [sym("data"), "rt_d_w2p_lc256", "raw", xaAirRtW2pLc256Rev(255n, null)],
    cons(
      [sym("data"), "rt_d_w2p_mask8", "raw", xaAirRtW2pMask8Rev(7n, null)],
      [
        [sym("data"), "rt_d_w2p_msg_not_pid", "string", "Expected pid\n"],
        [
          sym("data"),
          "rt_d_w2p_msg_pid_rng",
          "string",
          "make-pid expects node and local ids in 0..4294967295\n"
        ],
        [sym("data"), "rt_d_w2p_msg_not_fut", "string", "Expected future\n"],
        [sym("data"), "rt_d_w2p_msg_msg_err", "string", "Message encoding/decoding error"],
        [sym("data"), "rt_d_w2p_msg_unser", "string", "Unserializable message value\n"],
        [sym("data"), "rt_d_w2p_msg_clone_err", "string", "Thread spawn/pool error"],
        [sym("data"), "rt_d_w2p_msg_jit_spawn", "string", "spawn is not allowed inside xa-jit-call"],
        [sym("data"), "rt_d_w2p_spawn_list", "string", "spawn: expected proper list, got "],
        [sym("data"), "rt_d_w2p_msg_net_err", "string", "Actor network error"],
        [sym("data"), "rt_d_w2p_msg_sb_fut", "string", "Cannot force pending future inside sandbox"],
        [
          sym("data"),
          "rt_d_w2p_msg_cookie",
          "string",
          "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_bind",
          "string",
          "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_nc_cap",
          "string",
          "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_nc_to",
          "string",
          "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_nc_sh",
          "string",
          "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_nc_rst",
          "string",
          "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_auth",
          "string",
          "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_id0",
          "string",
          "node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_xfer_big",
          "string",
          "Task value too large to transfer between threads (over 512 MiB)\n"
        ],
        [
          sym("data"),
          "rt_d_w2p_msg_xfer_cell",
          "string",
          "Task value holds a mutable cell and cannot be transferred between threads\n"
        ],
        [sym("data"), "rt_d_w2p_msg_xfer_bad", "string", "Task value has a corrupt object header\n"],
        [sym("data"), "rt_d_w2p_msg_intern_heap", "string", "rt_intern_buf: on-heap buffer > 512 bytes"],
        [sym("data"), "rt_d_w2p_sym_ok", "string", "ok"],
        [sym("data"), "rt_d_w2p_sym_err", "string", "err"],
        [sym("data"), "rt_d_w2p_sym_down", "string", "down"],
        [sym("data"), "rt_d_w2p_sym_normal", "string", "normal"],
        [sym("data"), "rt_d_w2p_sym_error", "string", "error"],
        [sym("data"), "rt_d_w2p_sym_noproc", "string", "noproc"],
        [sym("data"), "rt_d_w2p_nsec_magic", "raw", [65n, 76n, 78n, 79n, 68n, 69n, 48n, 50n]],
        [sym("data"), "rt_d_w2p_nsec_lbl_c", "raw", [65n, 76n, 78n, 79n, 68n, 69n, 45n, 67n]],
        [sym("data"), "rt_d_w2p_nsec_lbl_s", "raw", [65n, 76n, 78n, 79n, 68n, 69n, 45n, 83n]],
        [sym("data"), "rt_d_w2p_env_cookie", "raw", "ALIEN_NODE_COOKIE="],
        [sym("data"), "rt_d_w2p_env_bind", "raw", "ALIEN_NODE_BIND="],
        [sym("data"), "rt_d_w2p_thread_status", "raw", "/proc/thread-self/status"],
        [sym("data"), "rt_d_w2p_cpu_online", "raw", "/sys/devices/system/cpu/online"],
        [sym("data"), "rt_d_w2p_proc_task", "raw", "/proc/self/task/"],
        [sym("data"), "rt_d_w2p_localhost", "raw", "localhost"]
      ]
    )
  );
}

/**
 * Returns Wave 2 Parallel TTAS spinlocks, permanent allocator, multicore symbol interning,
 * per-thread TC/dead-thread reaping, shared-bin lifecycle, and cross-heap wire codec routines.
 */
export function xaAirRtW2pLockCodecRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_spin_lock",
      [[sym("lock_ptr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lock_ptr")]]],
        [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n], [sym("ret")]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("while"), [sym("!="), [sym("load-acq"), sym("i64"), sym("lp"), 0n], 0n], [sym("spin-hint")]],
          [sym("if"), [sym("=="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n], [sym("ret")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_spin_unlock",
      [[sym("lock_ptr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lock_ptr")], 0n, 0n]
    ],
    [
      sym("routine"),
      "rt_w2p_tc_lock_set",
      [[sym("bit"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
        [
          sym("store"),
          sym("i64"),
          sym("lp"),
          0n,
          [sym("or"), [sym("load"), sym("i64"), sym("lp"), 0n], sym("bit")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tc_lock_clr",
      [[sym("bit"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432n]]]],
        [
          sym("store"),
          sym("i64"),
          sym("lp"),
          0n,
          [sym("and"), [sym("load"), sym("i64"), sym("lp"), 0n], [sym("xor"), -1n, sym("bit")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_perm_alloc_try",
      [[sym("nbytes"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("u>"), sym("nbytes"), 536870912n], [sym("ret"), 0n]],
      [
        sym("let*"),
        [
          [
            sym("sz"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("nbytes"), 0n], 8n, [sym("and"), [sym("+"), sym("nbytes"), 7n], -8n]]
          ],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("sb"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("sb"), 2n], [sym("u<="), sym("sz"), 4096n]],
          [
            sym("let"),
            [
              [
                sym("tp"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]], 0n]
              ],
              [
                sym("te"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69944n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("u<="), sym("tp"), sym("te")],
                [sym("u<="), sym("sz"), [sym("-"), sym("te"), sym("tp")]]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]],
                  0n,
                  [sym("+"), sym("tp"), sym("sz")]
                ],
                [sym("ret"), sym("tp")]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("laddr"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
                [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("laddr")]],
                [sym("tlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n],
                [sym("call-void"), "rt_spin_lock", sym("laddr")]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("tlp"),
                0n,
                [sym("or"), [sym("load"), sym("i64"), sym("tlp"), 0n], 1n]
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
                  [sym("u>"), [sym("+"), sym("p"), 32768n], sym("pend")],
                  [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 8388608n, 3n, 34n, -1n, 0n]]],
                    [
                      sym("if"),
                      [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i64"),
                          sym("tlp"),
                          0n,
                          [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
                        ],
                        [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
                        [sym("ret"), 0n]
                      ]
                    ],
                    [
                      sym("impl"),
                      [
                        sym("static"),
                        [sym("set!"), sym("p"), sym("m")],
                        [sym("set!"), sym("pend"), [sym("+"), sym("m"), 8388608n]],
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
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, 8388608n],
                          [sym("store"), sym("i64"), sym("hp_addr"), 0n, sym("m")]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("m"), 16n]],
                        [sym("set!"), sym("pend"), [sym("+"), sym("m"), 8388608n]],
                        [sym("store"), sym("i64"), sym("pe_addr"), 0n, sym("pend")]
                      ]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), sym("pp_addr"), 0n, [sym("+"), sym("p"), 32768n]],
                [
                  sym("store"),
                  sym("i64"),
                  sym("tlp"),
                  0n,
                  [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
                ],
                [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]],
                  0n,
                  [sym("+"), sym("p"), sym("sz")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 69944n]],
                  0n,
                  [sym("+"), sym("p"), 32768n]
                ],
                [sym("ret"), sym("p")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("sb"), 2n],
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
                sym("mlft"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>"), sym("used"), sym("mlft")],
                [sym("u>"), sym("sz"), [sym("-"), sym("mlft"), sym("used")]]
              ],
              [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0n]]
            ],
            [
              sym("let*"),
              [
                [sym("nrem"), sym("i64"), [sym("-"), [sym("-"), sym("mlft"), sym("used")], sym("sz")]],
                [
                  sym("orig_hl"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368n]], 0n]
                ],
                [
                  sym("avail"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("u>="), sym("orig_hl"), sym("cur_hp")],
                    [sym("-"), sym("orig_hl"), sym("cur_hp")],
                    0n
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336n]], 0n, sym("nrem")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408n]], 0n, sym("cur_hp")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416n]], 0n, sym("cur_hp")],
              [
                sym("hl-set"),
                [
                  sym("if"),
                  [sym("u<"), sym("nrem"), sym("avail")],
                  [sym("+"), sym("cur_hp"), sym("nrem")],
                  sym("orig_hl")
                ]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("laddr"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]],
            [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("laddr")]],
            [sym("tlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("xchg"), sym("i64"), sym("lp"), 0n, 1n], 0n],
            [sym("call-void"), "rt_spin_lock", sym("laddr")]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("tlp"),
            0n,
            [sym("or"), [sym("load"), sym("i64"), sym("tlp"), 0n], 1n]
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
                      sym("tlp"),
                      0n,
                      [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
                    ],
                    [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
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
              sym("tlp"),
              0n,
              [sym("and"), [sym("load"), sym("i64"), sym("tlp"), 0n], -2n]
            ],
            [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
            [sym("ret"), sym("p")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_perm_alloc",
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
        [[sym("p"), sym("i64"), [sym("call"), "rt_perm_alloc_try", sym("nbytes")]]],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
        ],
        [sym("ret"), sym("p")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_alloc_local_id",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_next_local_id"]]]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let*"),
            [
              [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("ap"), 0n]],
              [sym("base"), sym("i64"), [sym("if"), [sym("<"), sym("cur"), 2n], 2n, sym("cur")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("base"), 1n]]
            ],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), sym("ap"), 0n, sym("cur"), sym("nxt")],
              [sym("if"), sym("ok"), [sym("ret"), sym("base")]]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_semi_sz",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("s"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]], 0n]
          ]
        ],
        [sym("ret"), [sym("if"), [sym("<="), sym("s"), 0n], 33554432n, sym("s")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sym_find_range",
      [
        [sym("cur_in"), sym("i64")],
        [sym("stop"), sym("i64")],
        [sym("src_bytes"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("h"), sym("i64")],
        [sym("downcase_src"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("m80"), sym("i64"), -9187201950435737472n],
          [sym("c3f"), sym("i64"), 4557430888798830399n],
          [sym("c25"), sym("i64"), 2676586395008836901n],
          [sym("cur"), sym("i64"), sym("cur_in")]
        ],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("cur"), 0n], [sym("!="), sym("cur"), sym("stop")]],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("h")],
            [
              sym("let*"),
              [
                [sym("nv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 8n]],
                [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("nv")], 2n]],
                [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("nl"), sym("slen")],
                [
                  sym("let"),
                  [
                    [sym("sb"), sym("i64"), [sym("+"), sym("no"), 16n]],
                    [sym("k"), sym("i64"), 0n],
                    [sym("ok"), sym("i64"), 1n]
                  ],
                  [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("k"), 8n], sym("slen")],
                    [
                      sym("let"),
                      [
                        [
                          sym("q1"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("src_bytes"), sym("k")]], 0n]
                        ],
                        [
                          sym("q2"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sb"), sym("k")]], 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("q1"), sym("q2")],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("!="), sym("downcase_src"), 0n],
                            [sym("=="), [sym("and"), sym("q1"), sym("m80")], 0n]
                          ],
                          [
                            sym("let"),
                            [
                              [
                                sym("up"),
                                sym("i64"),
                                [
                                  sym("and"),
                                  [sym("xor"), [sym("+"), sym("q1"), sym("c3f")], [sym("+"), sym("q1"), sym("c25")]],
                                  sym("m80")
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("!="), [sym("or"), sym("q1"), [sym("shr"), sym("up"), 2n]], sym("q2")],
                              [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("downcase_src"), 0n],
                            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]],
                            [sym("break")]
                          ]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("ok"), 0n],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("slen")],
                      [
                        sym("let"),
                        [
                          [
                            sym("c1"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src_bytes")], sym("k")]]
                          ],
                          [
                            sym("c2"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb")], sym("k")]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("c1"), sym("c2")],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("=="), sym("downcase_src"), 0n],
                              [sym("u>="), [sym("-"), sym("c1"), 65n], 26n],
                              [sym("!="), [sym("+"), sym("c1"), 32n], sym("c2")]
                            ],
                            [sym("progn"), [sym("set!"), sym("ok"), 0n], [sym("break")]]
                          ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("ok"), 0n],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3n]]]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sym_find_bucket",
      [
        [sym("bkt"), sym("i64")],
        [sym("src_bytes"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("h"), sym("i64")],
        [sym("downcase_src"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("bkts"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
          ],
          [
            sym("cur"),
            sym("i64"),
            [
              sym("load-acq"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]]],
              0n
            ]
          ]
        ],
        [
          sym("tailcall"),
          "rt_w2p_sym_find_range",
          sym("cur"),
          0n,
          sym("src_bytes"),
          sym("slen"),
          sym("h"),
          sym("downcase_src")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_copy_lower",
      [[sym("dst"), sym("i64")], [sym("buf"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("m80"), sym("i64"), -9187201950435737472n],
          [sym("c3f"), sym("i64"), 4557430888798830399n],
          [sym("c25"), sym("i64"), 2676586395008836901n],
          [sym("j"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("j"), 8n], sym("slen")],
          [
            sym("let"),
            [
              [
                sym("w"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("j")]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("w"), sym("m80")], 0n],
              [
                sym("let"),
                [
                  [
                    sym("up"),
                    sym("i64"),
                    [
                      sym("and"),
                      [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                      sym("m80")
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("dst"), sym("j")]],
                  0n,
                  [sym("or"), sym("w"), [sym("shr"), sym("up"), 2n]]
                ]
              ],
              [
                sym("let"),
                [[sym("e8"), sym("i64"), [sym("+"), sym("j"), 8n]], [sym("k"), sym("i64"), sym("j")]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("e8")],
                  [
                    sym("let"),
                    [
                      [
                        sym("c"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
                      [sym("set!"), sym("c"), [sym("+"), sym("c"), 32n]]
                    ],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("dst")],
                      sym("k"),
                      [sym("trunc"), sym("i8"), sym("c")]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("slen")],
          [
            sym("let"),
            [
              [
                sym("c"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("j")]]
              ]
            ],
            [
              sym("if"),
              [sym("u<"), [sym("-"), sym("c"), 65n], 26n],
              [sym("set!"), sym("c"), [sym("+"), sym("c"), 32n]]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), sym("dst")],
              sym("j"),
              [sym("trunc"), sym("i8"), sym("c")]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_perm_sym_str_ptr",
      [[sym("buf"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("stot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("slen")], 8n], -8n]],
          [sym("sp"), sym("i64"), [sym("call"), "rt_perm_alloc", sym("stot")]],
          [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]]
        ],
        [sym("if"), [sym("=="), sym("sp"), 0n], [sym("ret"), 0n]],
        [sym("store"), sym("i64"), sym("spp"), 0n, [sym("or"), [sym("shl"), sym("stot"), 8n], 16n]],
        [sym("store"), sym("i64"), sym("spp"), 8n, sym("slen")],
        [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16n], sym("buf"), sym("slen")],
        [
          sym("store"),
          sym("i8"),
          [sym("i64->ptr"), [sym("+"), sym("sp"), 16n]],
          sym("slen"),
          [sym("trunc"), sym("i8"), 0n]
        ],
        [sym("ret"), sym("sp")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_perm_sym_str",
      [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("os3"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]],
        [sym("tailcall"), "rt_w2p_perm_sym_str_ptr", [sym("+"), sym("os3"), 16n], sym("slen")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_perm_alloc_sym",
      [[sym("tot"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u<="), sym("tot"), 64n],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [
              sym("sb"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("sb"), 2n],
            [
              sym("let*"),
              [
                [
                  sym("tp"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]], 0n]
                ],
                [
                  sym("te"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69944n]], 0n]
                ],
                [sym("ap"), sym("i64"), [sym("and"), [sym("+"), sym("tp"), 63n], -64n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("u>="), sym("ap"), sym("tp")],
                  [sym("u<="), [sym("+"), sym("ap"), 64n], sym("te")]
                ],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69936n]],
                    0n,
                    [sym("+"), sym("ap"), 64n]
                  ],
                  [sym("ret"), sym("ap")]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_perm_alloc", sym("tot")]
    ],
    [
      sym("routine"),
      "rt_intern_buf_miss",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("bkt"), sym("i64")], [sym("h"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("!="),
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
            [sym("slot_a"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]]],
            [sym("head0"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("head0"), 0n],
            [
              sym("let"),
              [
                [
                  sym("found"),
                  sym("val"),
                  [sym("call"), "rt_w2p_sym_find_range", sym("head0"), 0n, sym("buf"), sym("n"), sym("h"), 1n]
                ]
              ],
              [sym("if"), [sym("!="), [sym("val->i64"), sym("found")], 7n], [sym("ret"), sym("found")]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("stot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 8n], -8n]],
              [sym("np"), sym("i64"), [sym("call"), "rt_w2p_perm_alloc_sym", [sym("+"), 32n, sym("stot")]]]
            ],
            [sym("if"), [sym("=="), sym("np"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [[sym("sp"), sym("i64"), [sym("+"), sym("np"), 32n]]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("sp")],
                0n,
                [sym("or"), [sym("shl"), sym("stot"), 8n], 16n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8n, sym("n")],
              [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16n], sym("buf"), sym("n")],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("sp"), 16n]],
                sym("n"),
                [sym("trunc"), sym("i8"), 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 0n, 8216n],
              [
                sym("store"),
                sym("val"),
                [sym("i64->ptr"), sym("np")],
                8n,
                [sym("i64->val"), [sym("or"), sym("sp"), 2n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 16n, sym("h")],
              [
                sym("let"),
                [[sym("head"), sym("i64"), sym("head0")], [sym("checked"), sym("i64"), sym("head0")]],
                [
                  sym("while"),
                  [sym("=="), 1n, 1n],
                  [
                    sym("if"),
                    [sym("!="), sym("head"), sym("checked")],
                    [
                      sym("let"),
                      [
                        [
                          sym("f2"),
                          sym("val"),
                          [
                            sym("call"),
                            "rt_w2p_sym_find_range",
                            sym("head"),
                            sym("checked"),
                            sym("buf"),
                            sym("n"),
                            sym("h"),
                            1n
                          ]
                        ]
                      ],
                      [sym("if"), [sym("!="), [sym("val->i64"), sym("f2")], 7n], [sym("ret"), sym("f2")]],
                      [sym("set!"), sym("checked"), sym("head")]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("np")], 24n, sym("head")],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("head"), sym("np")],
                    [sym("if"), sym("ok"), [sym("ret"), [sym("i64->val"), [sym("or"), sym("np"), 3n]]]],
                    [sym("set!"), sym("head"), sym("old")]
                  ]
                ]
              ],
              [sym("ret"), [null]]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym(">"), [sym("tc-load"), sym("arena-depth")], 0n],
        [
          sym("let*"),
          [
            [sym("stot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 8n], -8n]],
            [sym("np"), sym("i64"), [sym("call"), "rt_w2p_perm_alloc_sym", [sym("+"), 32n, sym("stot")]]]
          ],
          [sym("if"), [sym("=="), sym("np"), 0n], [sym("ret"), [null]]],
          [
            sym("let*"),
            [
              [sym("sp"), sym("i64"), [sym("+"), sym("np"), 32n]],
              [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
              [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
              [
                sym("bkts"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
              ],
              [sym("slot_a"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]]],
              [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]]
            ],
            [sym("store"), sym("i64"), sym("spp"), 0n, [sym("or"), [sym("shl"), sym("stot"), 8n], 16n]],
            [sym("store"), sym("i64"), sym("spp"), 8n, sym("n")],
            [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16n], sym("buf"), sym("n")],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("sp"), 16n]],
              sym("n"),
              [sym("trunc"), sym("i8"), 0n]
            ],
            [sym("store"), sym("i64"), sym("npp"), 0n, 8216n],
            [sym("store"), sym("val"), sym("npp"), 8n, [sym("i64->val"), [sym("or"), sym("sp"), 2n]]],
            [sym("store"), sym("i64"), sym("npp"), 16n, sym("h")],
            [sym("store"), sym("i64"), sym("npp"), 24n, sym("head")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("np")],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("np"), 3n]]]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("nm"), sym("val"), [sym("data"), "rt_d_empty"]]],
        [
          sym("if"),
          [sym(">"), sym("n"), 0n],
          [
            sym("if"),
            [sym("<="), sym("n"), 512n],
            [
              sym("let"),
              [[sym("tmp_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]]],
              [sym("call-void"), "rt_w2p_copy_lower", sym("tmp_i"), sym("buf"), sym("n")],
              [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]],
                [sym("i64->ptr"), sym("tmp_i")],
                sym("n")
              ]
            ],
            [
              sym("progn"),
              [
                sym("let"),
                [
                  [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                  [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                  [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                  [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("and"),
                      [sym("!="), sym("ns"), 0n],
                      [sym("u>="), sym("buf"), sym("ns")],
                      [sym("u<"), sym("buf"), sym("ne")]
                    ],
                    [
                      sym("and"),
                      [sym("!="), sym("os"), 0n],
                      [sym("u>="), sym("buf"), sym("os")],
                      [sym("u<"), sym("buf"), sym("oe")]
                    ]
                  ],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_intern_heap"]]
                ]
              ],
              [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
              [
                sym("call-void"),
                "rt_w2p_copy_lower",
                [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n],
                sym("buf"),
                sym("n")
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
            [
              sym("slot_a"),
              sym("i64"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
                [sym("shl"), sym("bkt"), 3n]
              ]
            ],
            [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, 8216n],
          [sym("store"), sym("val"), sym("pp"), 8n, sym("nm")],
          [sym("store"), sym("i64"), sym("pp"), 16n, sym("h")],
          [sym("store"), sym("i64"), sym("pp"), 24n, sym("head")],
          [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), 8n], [sym("val->i64"), sym("nm")]],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("p")],
          [sym("tc-store"), sym("weak-sym-dirty"), [sym("or"), [sym("tc-load"), sym("weak-sym-dirty")], 1n]],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enter_multicore",
      null,
      sym("->"),
      null,
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [sym("slk"), sym("i64"), [sym("sym-addr"), "rt_sym_lock"]],
          [sym("sb_mc"), sym("i64"), [sym("call"), "rt_w2s_freeze_enter"]]
        ],
        [sym("call-void"), "rt_spin_lock", sym("slk")],
        [sym("call-void"), "rt_w2p_tc_lock_set", 2n],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
            0n
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2p_tc_lock_clr", 2n],
            [sym("call-void"), "rt_spin_unlock", sym("slk")],
            [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("tc-load"), sym("weak-sym-dirty")], 0n],
            [sym("=="), [sym("tc-load"), sym("weak-sym-head")], 0n]
          ],
          [
            sym("progn"),
            [
              sym("let"),
              [
                [
                  sym("bkts0"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                ],
                [sym("poff"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("poff"), 131072n],
                [
                  sym("let"),
                  [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bkts0"), sym("poff")]]]],
                  [sym("store"), sym("i64"), sym("p"), 0n, [sym("load"), sym("i64"), sym("p"), 0n]]
                ],
                [sym("set!"), sym("poff"), [sym("+"), sym("poff"), 4096n]]
              ]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n, 1n],
            [sym("call-void"), "rt_w2p_tc_lock_clr", 2n],
            [sym("call-void"), "rt_spin_unlock", sym("slk")],
            [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), [sym("call"), "rt_w2s_freeze_chain_gc"]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("bkts"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
            ],
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
            [sym("need_gc"), sym("i64"), 0n],
            [sym("bkt"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("bkt"), 16384n],
            [
              sym("let*"),
              [
                [sym("pa"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3n]]],
                [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n]]
              ],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let*"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                    [
                      sym("in_n"),
                      sym("b1"),
                      [
                        sym("and"),
                        [sym("!="), sym("ns"), 0n],
                        [sym("u>="), sym("cur"), sym("ns")],
                        [sym("u<"), sym("cur"), sym("ne")]
                      ]
                    ],
                    [
                      sym("in_o"),
                      sym("b1"),
                      [
                        sym("and"),
                        [sym("!="), sym("os"), 0n],
                        [sym("u>="), sym("cur"), sym("os")],
                        [sym("u<"), sym("cur"), sym("oe")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), sym("in_n"), sym("in_o")],
                    [
                      sym("let*"),
                      [
                        [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                        [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]],
                        [sym("np"), sym("i64"), [sym("call"), "rt_perm_alloc", 32n]],
                        [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("np"), 0n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), sym("npp"), 0n, 8216n],
                          [sym("store"), sym("i64"), sym("npp"), 8n, sym("fnv")],
                          [sym("store"), sym("i64"), sym("npp"), 16n, sym("h")],
                          [sym("store"), sym("i64"), sym("npp"), 24n, sym("nxt")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("np")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, [sym("or"), sym("np"), 1n]],
                          [sym("set!"), sym("pa"), [sym("+"), sym("np"), 24n]],
                          [sym("set!"), sym("need_gc"), 1n]
                        ],
                        [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24n]]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                        [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("fnv")],
                      [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24n]]
                    ]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ],
            [sym("set!"), sym("bkt"), [sym("+"), sym("bkt"), 1n]]
          ],
          [
            sym("let"),
            [[sym("wcur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]],
            [
              sym("while"),
              [sym("!="), sym("wcur"), 0n],
              [
                sym("let*"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 24n]],
                  [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 16n]],
                  [sym("wbkt"), sym("i64"), [sym("and"), sym("h"), 16383n]],
                  [
                    sym("in_n"),
                    sym("b1"),
                    [
                      sym("and"),
                      [sym("!="), sym("ns"), 0n],
                      [sym("u>="), sym("wcur"), sym("ns")],
                      [sym("u<"), sym("wcur"), sym("ne")]
                    ]
                  ],
                  [
                    sym("in_o"),
                    sym("b1"),
                    [
                      sym("and"),
                      [sym("!="), sym("os"), 0n],
                      [sym("u>="), sym("wcur"), sym("os")],
                      [sym("u<"), sym("wcur"), sym("oe")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), sym("in_n"), sym("in_o")],
                  [
                    sym("let*"),
                    [
                      [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 8n]],
                      [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]],
                      [sym("np"), sym("i64"), [sym("call"), "rt_perm_alloc", 32n]],
                      [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                      [
                        sym("head"),
                        sym("i64"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("np"), 0n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("npp"), 0n, 8216n],
                        [sym("store"), sym("i64"), sym("npp"), 8n, sym("fnv")],
                        [sym("store"), sym("i64"), sym("npp"), 16n, sym("h")],
                        [sym("store"), sym("i64"), sym("npp"), 24n, sym("head")],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n, sym("np")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 0n, [sym("or"), sym("np"), 1n]],
                        [sym("set!"), sym("need_gc"), 1n]
                      ]
                    ]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 8n]],
                      [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]],
                      [
                        sym("head"),
                        sym("i64"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n]
                      ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 8n, sym("fnv")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 24n, sym("head")],
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8n, 0n, sym("wcur")]
                  ]
                ],
                [sym("set!"), sym("wcur"), sym("nxt")]
              ]
            ],
            [sym("tc-store"), sym("weak-sym-head"), 0n],
            [sym("tc-store"), sym("weak-sym-dirty"), 0n]
          ],
          [
            sym("let"),
            [[sym("poff"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("poff"), 131072n],
              [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bkts"), sym("poff")]]]],
                [sym("store"), sym("i64"), sym("p"), 0n, [sym("load"), sym("i64"), sym("p"), 0n]]
              ],
              [sym("set!"), sym("poff"), [sym("+"), sym("poff"), 4096n]]
            ]
          ],
          [
            sym("let"),
            [[sym("tc_mc"), sym("i64"), [sym("tc-load"), sym("base")]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc_mc"), 73712n]], 0n, -1n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc_mc"), 73720n]], 0n, -1n]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n, 1n],
          [sym("call-void"), "rt_w2p_tc_lock_clr", 2n],
          [sym("call-void"), "rt_spin_unlock", sym("slk")],
          [
            sym("let"),
            [[sym("gc_mc"), sym("i64"), [sym("or"), [sym("call"), "rt_w2s_freeze_chain_roots"], sym("need_gc")]]],
            [
              sym("if"),
              [sym("!="), sym("gc_mc"), 0n],
              [sym("progn"), [sym("tc-store"), sym("is-major"), 1n], [sym("call-void"), "rt_gc_entry"]]
            ],
            [sym("tailcall"), "rt_w2s_freeze_leave", sym("sb_mc"), sym("gc_mc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_alloc_thread_tc",
      [
        [sym("local_id"), sym("i64")],
        [sym("kind"), sym("i64")],
        [sym("nursery_sz"), sym("i64")],
        [sym("stack_guard"), sym("i64")],
        [sym("cap_base"), sym("i64")],
        [sym("cap_bump"), sym("i64")],
        [sym("cap_end"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 131072n, 3n, 34n, -1n, 0n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("tc"), 0n], [sym("u>"), sym("tc"), -4096n]],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [
            [sym("ns"), sym("i64"), 0n],
            [sym("ne"), sym("i64"), 0n],
            [sym("os"), sym("i64"), sym("cap_base")],
            [sym("oe"), sym("i64"), sym("cap_end")],
            [sym("ob"), sym("i64"), sym("cap_bump")],
            [sym("rb"), sym("i64"), 0n],
            [sym("rcap"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym(">"), sym("nursery_sz"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0n, sym("nursery_sz"), 3n, 34n, -1n, 0n]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                [sym("progn"), [sym("sys-void"), sym("munmap"), sym("tc"), 131072n], [sym("ret"), 0n]]
              ],
              [sym("set!"), sym("ne"), [sym("+"), sym("ns"), sym("nursery_sz")]],
              [
                sym("let"),
                [[sym("rbytes"), sym("i64"), [sym("if"), [sym("=="), sym("kind"), 2n], 16384n, 4096n]]],
                [sym("set!"), sym("rcap"), [sym("shr"), sym("rbytes"), 3n]],
                [sym("set!"), sym("rb"), [sym("sys"), sym("mmap"), 0n, sym("rbytes"), 3n, 34n, -1n, 0n]],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("rb"), 0n], [sym("u>"), sym("rb"), -4096n]],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("munmap"), sym("ns"), sym("nursery_sz")],
                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                    [sym("ret"), 0n]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
              [
                sym("nid"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
              ]
            ],
            [sym("store"), sym("i64"), sym("tp"), 0n, sym("tc")],
            [
              sym("store"),
              sym("i64"),
              sym("tp"),
              8n,
              [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("local_id"), 4294967295n]]
            ],
            [sym("store"), sym("i64"), sym("tp"), 16n, sym("ns")],
            [sym("store"), sym("i64"), sym("tp"), 24n, sym("ne")],
            [sym("store"), sym("i64"), sym("tp"), 32n, sym("nursery_sz")],
            [sym("store"), sym("i64"), sym("tp"), 40n, sym("os")],
            [sym("store"), sym("i64"), sym("tp"), 48n, sym("oe")],
            [sym("store"), sym("i64"), sym("tp"), 56n, sym("ob")],
            [sym("store"), sym("i64"), sym("tp"), 64n, 0n],
            [sym("store"), sym("i64"), sym("tp"), 72n, 0n],
            [
              sym("let"),
              [[sym("fb_nsz"), sym("i64"), sym("nursery_sz")]],
              [
                sym("if"),
                [sym("<="), sym("fb_nsz"), 0n],
                [
                  sym("let"),
                  [[sym("s"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]]],
                  [sym("set!"), sym("fb_nsz"), [sym("if"), [sym("u>"), sym("s"), 2097152n], 2097152n, sym("s")]]
                ]
              ],
              [sym("store"), sym("i64"), sym("tp"), 80n, sym("fb_nsz")]
            ],
            [sym("store"), sym("i64"), sym("tp"), 120n, sym("rb")],
            [sym("store"), sym("i64"), sym("tp"), 136n, sym("rcap")],
            [sym("store"), sym("val"), sym("tp"), 232n, [null]],
            [sym("store"), sym("val"), sym("tp"), 240n, [null]],
            [sym("store"), sym("val"), sym("tp"), 248n, [null]],
            [sym("store"), sym("val"), sym("tp"), 256n, [null]],
            [sym("store"), sym("i64"), sym("tp"), 272n, sym("kind")],
            [sym("store"), sym("i64"), sym("tp"), 504n, sym("stack_guard")],
            [sym("store"), sym("val"), sym("tp"), 65480n, [null]],
            [sym("store"), sym("i64"), sym("tp"), 69648n, 0n],
            [sym("ret"), sym("tc")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_dead_push",
      [
        [sym("sbase"), sym("i64")],
        [sym("ssz"), sym("i64")],
        [sym("tc"), sym("i64")],
        [sym("tid"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("node"), sym("i64"), [sym("call"), "rt_perm_alloc_try", 40n]]],
        [
          sym("if"),
          [sym("!="), sym("node"), 0n],
          [
            sym("let"),
            [
              [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
              [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
              [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("store"), sym("i64"), sym("np"), 0n, sym("sbase")],
            [sym("store"), sym("i64"), sym("np"), 8n, sym("ssz")],
            [sym("store"), sym("i64"), sym("np"), 16n, sym("tc")],
            [sym("store"), sym("i64"), sym("np"), 24n, sym("tid")],
            [sym("call-void"), "rt_spin_lock", sym("lk")],
            [sym("store"), sym("i64"), sym("np"), 32n, [sym("load"), sym("i64"), sym("hd_addr"), 0n]],
            [sym("store"), sym("i64"), sym("hd_addr"), 0n, sym("node")],
            [sym("call-void"), "rt_spin_unlock", sym("lk")]
          ]
        ]
      ],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("if"),
            [sym("<"), sym("tid"), 0n],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [sym("<"), sym("tid"), 0n],
            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tid_dead_p",
      [[sym("tid"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("tid"), 0n], [sym("ret"), 0n]],
      [
        sym("impl"),
        [sym("static"), [sym("progn")]],
        [sym("linux"), [sym("ret"), [sym("call"), "rt_pal_thread_tryjoin", sym("tid")]]]
      ],
      [
        sym("let"),
        [
          [sym("pbuf"), sym("ptr"), [sym("alloca"), 64n]],
          [sym("pfx"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]]]]
        ],
        [sym("memcpy"), sym("pbuf"), sym("pfx"), 16n],
        [
          sym("let"),
          [
            [sym("tmp"), sym("ptr"), [sym("alloca"), 32n]],
            [sym("u"), sym("i64"), sym("tid")],
            [sym("len_d"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym(">"), sym("u"), 0n],
            [
              sym("store"),
              sym("i8"),
              sym("tmp"),
              sym("len_d"),
              [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]]
            ],
            [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]],
            [sym("set!"), sym("len_d"), [sym("+"), sym("len_d"), 1n]]
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("len_d")],
              [
                sym("store"),
                sym("i8"),
                sym("pbuf"),
                [sym("+"), 16n, sym("i")],
                [sym("load"), sym("i8"), sym("tmp"), [sym("-"), [sym("-"), sym("len_d"), 1n], sym("i")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("store"), sym("i8"), sym("pbuf"), [sym("+"), 16n, sym("len_d")], [sym("trunc"), sym("i8"), 0n]],
          [
            sym("let"),
            [[sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100n, [sym("ptr->i64"), sym("pbuf")], 0n, 0n]]],
            [
              sym("if"),
              [sym(">="), sym("fd"), 0n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("fd"), -2n],
              [
                sym("let"),
                [
                  [
                    sym("dfd"),
                    sym("i64"),
                    [sym("sys"), sym("openat"), -100n, [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]], 0n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("dfd"), 0n],
                  [sym("progn"), [sym("sys-void"), sym("close"), sym("dfd")], [sym("ret"), 1n]]
                ]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_reap_dead_threads",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("progn")]],
        [sym("portable"), [sym("call-void"), "rt_lib_drain_orphans"]]
      ],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
          [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
        ],
        [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), sym("hd_addr"), 0n], 0n], [sym("ret")]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [[sym("list"), sym("i64"), [sym("load"), sym("i64"), sym("hd_addr"), 0n]]],
          [sym("store"), sym("i64"), sym("hd_addr"), 0n, 0n],
          [sym("call-void"), "rt_spin_unlock", sym("lk")],
          [
            sym("let"),
            [[sym("keep"), sym("i64"), 0n], [sym("cur"), sym("i64"), sym("list")]],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n]],
                  [sym("tid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                ],
                [
                  sym("impl"),
                  [
                    sym("apple"),
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [
                          sym("load-acq"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], 192n]],
                          0n
                        ],
                        0n
                      ],
                      [
                        sym("let"),
                        [
                          [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                          [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                          [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]]
                        ],
                        [sym("call-void"), "rt_pal_thread_join", sym("tid")],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                        ],
                        [sym("if"), [sym("!="), sym("tc"), 0n], [sym("sys-void"), sym("munmap"), sym("tc"), 131072n]]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, sym("keep")],
                        [sym("set!"), sym("keep"), sym("cur")]
                      ]
                    ]
                  ],
                  [
                    sym("android"),
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [
                          sym("load-acq"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], 192n]],
                          0n
                        ],
                        0n
                      ],
                      [
                        sym("let"),
                        [
                          [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                          [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                          [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]]
                        ],
                        [sym("if"), [sym("<"), sym("tid"), 0n], [sym("call-void"), "rt_pal_thread_join", sym("tid")]],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                        ],
                        [sym("if"), [sym("!="), sym("tc"), 0n], [sym("sys-void"), sym("munmap"), sym("tc"), 131072n]]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, sym("keep")],
                        [sym("set!"), sym("keep"), sym("cur")]
                      ]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("if"),
                      [sym("!="), [sym("call"), "rt_w2p_tid_dead_p", sym("tid")], 0n],
                      [
                        sym("let"),
                        [
                          [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                          [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                          [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                        ],
                        [sym("if"), [sym("!="), sym("tc"), 0n], [sym("sys-void"), sym("munmap"), sym("tc"), 131072n]]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, sym("keep")],
                        [sym("set!"), sym("keep"), sym("cur")]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("keep"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                  sym("let"),
                  [[sym("tail"), sym("i64"), sym("keep")]],
                  [
                    sym("while"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tail")], 32n], 0n],
                    [sym("set!"), sym("tail"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tail")], 32n]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("tail")],
                    32n,
                    [sym("load"), sym("i64"), sym("hd_addr"), 0n]
                  ],
                  [sym("store"), sym("i64"), sym("hd_addr"), 0n, sym("keep")]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_msg_alloc",
      [[sym("cap_hint"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), sym("cap_hint"), 67108864n],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
      ],
      [
        sym("let"),
        [
          [sym("need"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("cap_hint"), 24n], 4095n], -4096n]],
          [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
          [sym("nsh"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 14n, 12n]],
          [sym("ncap"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 64n, 256n]]
        ],
        [
          sym("if"),
          [sym("<="), sym("need"), sym("nsz")],
          [
            sym("let*"),
            [
              [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
              [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
              [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
              [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n], 0n],
              [sym("call-void"), "rt_spin_lock", sym("lk")]
            ],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("hd_a"), 0n]]],
              [
                sym("if"),
                [sym("!="), sym("n"), 0n],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    sym("hd_a"),
                    0n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("cnt_a"),
                    0n,
                    [sym("-"), [sym("load"), sym("i64"), sym("cnt_a"), 0n], 1n]
                  ],
                  [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8n, sym("nsz")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 16n, 0n],
                  [sym("ret"), sym("n")]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
            [
              sym("let"),
              [
                [sym("bm"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 65536n, 3n, 34n, -1n, 0n]],
                [sym("nper"), sym("i64"), [sym("shr"), 65536n, sym("nsh")]]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">"), sym("bm"), 0n], [sym("u<="), sym("bm"), -4096n]],
                [
                  sym("progn"),
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), 1n]],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), [sym("-"), sym("nper"), 1n]],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("shl"), sym("k"), sym("nsh")]]],
                        0n,
                        [sym("+"), sym("bm"), [sym("shl"), [sym("+"), sym("k"), 1n], sym("nsh")]]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n], 0n],
                    [sym("call-void"), "rt_spin_lock", sym("lk")]
                  ],
                  [
                    sym("let"),
                    [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("cnt_a"), 0n]]],
                    [
                      sym("if"),
                      [sym("<"), [sym("+"), sym("cnt"), [sym("-"), sym("nper"), 1n]], sym("ncap")],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("-"), 65536n, sym("nsz")]]],
                          0n,
                          [sym("load"), sym("i64"), sym("hd_a"), 0n]
                        ],
                        [sym("store"), sym("i64"), sym("hd_a"), 0n, [sym("+"), sym("bm"), sym("nsz")]],
                        [sym("store"), sym("i64"), sym("cnt_a"), 0n, [sym("+"), sym("cnt"), [sym("-"), sym("nper"), 1n]]],
                        [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n]
                      ],
                      [
                        sym("progn"),
                        [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                        [sym("sys-void"), sym("munmap"), [sym("+"), sym("bm"), sym("nsz")], [sym("-"), 65536n, sym("nsz")]]
                      ]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bm")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bm")], 8n, sym("nsz")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bm")], 16n, 0n],
                  [sym("ret"), sym("bm")]
                ]
              ]
            ],
            [sym("set!"), sym("need"), sym("nsz")]
          ]
        ],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("need"), 3n, 34n, -1n, 0n]]],
          [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, sym("need")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n, 0n],
          [sym("ret"), sym("m")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_msg_free_sbins",
      [[sym("cur_in"), sym("i64")], [sym("end"), sym("i64")], [sym("depth"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym(">="), sym("depth"), 260n], [sym("u>="), sym("cur_in"), sym("end")]],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("op"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cur_in")], 0n]]
          ],
          [sym("cur"), sym("i64"), [sym("+"), sym("cur_in"), 1n]]
        ],
        [sym("if"), [sym("=="), sym("op"), 0n], [sym("ret"), sym("cur")]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 1n], [sym("=="), sym("op"), 8n], [sym("=="), sym("op"), 11n]],
          [
            sym("ret"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], 0n, [sym("+"), sym("cur"), 8n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 10n],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [sym("sv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                [sym("m"), sym("i64"), [sym("-"), [sym("-"), sym("sv"), 2n], 16n]]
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
            ],
            [sym("ret"), [sym("+"), sym("cur"), 8n]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 3n], [sym("=="), sym("op"), 4n], [sym("=="), sym("op"), 15n]],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("n"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
              ],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]],
                  0n,
                  [sym("+"), sym("p0"), sym("n")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 2n],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 12n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [
                  sym("nl"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 12n]],
                [sym("lb"), sym("i64"), [sym("shl"), sym("nl"), 2n]]
              ],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym("u>"), sym("lb"), [sym("-"), sym("end"), sym("p0")]],
                  0n,
                  [sym("+"), sym("p0"), sym("lb")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 5n],
          [
            sym("let"),
            [[sym("c"), sym("i64"), sym("cur")]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("set!"),
                sym("c"),
                [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>="), sym("c"), sym("end")]],
                [sym("ret"), 0n]
              ],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c")], 0n]],
                  5n
                ],
                [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]],
                [
                  sym("ret"),
                  [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
                ]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 6n], [sym("=="), sym("op"), 7n]],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("cnt"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [sym("c"), sym("i64"), [sym("+"), sym("cur"), 4n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("if"), [sym("=="), sym("op"), 7n], [sym("set!"), sym("cnt"), [sym("shl"), sym("cnt"), 1n]]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("set!"),
                  sym("c"),
                  [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
                ],
                [sym("if"), [sym("=="), sym("c"), 0n], [sym("ret"), 0n]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("c")]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("op"), 12n],
            [sym("=="), sym("op"), 21n],
            [sym("=="), sym("op"), 16n],
            [sym("=="), sym("op"), 17n],
            [sym("=="), sym("op"), 18n]
          ],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [
                  sym("cnt"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]],
                [
                  sym("eb"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
                    8n,
                    [sym("if"), [sym("or"), [sym("=="), sym("op"), 16n], [sym("=="), sym("op"), 17n]], 4n, 1n]
                  ]
                ],
                [sym("db"), sym("i64"), [sym("*"), sym("cnt"), sym("eb")]]
              ],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("p0")]],
                  0n,
                  [sym("+"), sym("p0"), sym("db")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 13n], [sym("=="), sym("op"), 14n]],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [
                  sym("nf"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [
                  sym("c"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w2p_msg_free_sbins",
                    [sym("+"), sym("cur"), 4n],
                    sym("end"),
                    [sym("+"), sym("depth"), 1n]
                  ]
                ],
                [sym("db"), sym("i64"), [sym("shl"), sym("nf"), 3n]]
              ],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("c")]]],
                  0n,
                  [sym("+"), sym("c"), sym("db")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 19n],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [[sym("pend"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("pend"), 0n],
                  [sym("!="), sym("pend"), 1n],
                  [sym("!="), sym("pend"), 2n]
                ],
                [sym("call-void"), "rt_w2p_fut_release_blk", sym("pend")]
              ]
            ],
            [
              sym("ret"),
              [
                sym("call"),
                "rt_w2p_msg_free_sbins",
                [sym("+"), sym("cur"), 8n],
                sym("end"),
                [sym("+"), sym("depth"), 1n]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 20n],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 20n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("cnt"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 16n]],
                    1n
                  ]
                ],
                [sym("c"), sym("i64"), [sym("+"), sym("cur"), 20n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("set!"),
                  sym("c"),
                  [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1n]]
                ],
                [sym("if"), [sym("=="), sym("c"), 0n], [sym("ret"), 0n]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("c")]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_msg_free",
      [[sym("msg"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("msg"), 0n], [sym("ret")]],
      [
        sym("let*"),
        [
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
          [sym("fl"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 16n]],
          [sym("ab"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 8n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("fl"), 3746994889972252672n], 0n],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 58n], 1n], 0n],
              [
                sym("call-void"),
                "rt_w2p_xf_release_refs",
                [sym("+"), [sym("+"), sym("msg"), 48n], [sym("load"), sym("i64"), sym("mp"), 32n]],
                [sym("load"), sym("i64"), sym("mp"), 40n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("shr"), sym("fl"), 62n], 1n], 0n],
                [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 60n], 1n], 0n]
              ],
              [
                sym("let"),
                [[sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295n]]],
                [
                  sym("if"),
                  [sym(">"), sym("plen"), 0n],
                  [
                    sym("call"),
                    "rt_w2p_msg_free_sbins",
                    [sym("+"), sym("msg"), 24n],
                    [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")],
                    0n
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 61n], 1n], 0n],
              [
                sym("let"),
                [
                  [sym("tok"), sym("i64"), [sym("and"), [sym("shr"), sym("fl"), 32n], 2097151n]],
                  [sym("gen"), sym("i64"), 0n],
                  [sym("idx"), sym("i64"), 0n]
                ],
                [
                  sym("xadd"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                  0n,
                  [sym("-"), 0n, sym("ab")]
                ],
                [sym("set!"), sym("gen"), [sym("shr"), sym("tok"), 8n]],
                [sym("set!"), sym("idx"), [sym("and"), sym("tok"), 255n]],
                [
                  sym("let"),
                  [
                    [
                      sym("slot_p"),
                      sym("ptr"),
                      [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3n]]]
                    ]
                  ],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [
                      sym("let*"),
                      [
                        [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("slot_p"), 0n]],
                        [sym("cgen"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n]],
                        [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775n]]
                      ],
                      [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("cgen"), sym("gen")], [sym("u<"), sym("cnt"), sym("ab")]],
                        [sym("break")]
                      ],
                      [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("slot_p"), 0n, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                        [sym("if"), sym("ok"), [sym("break")]]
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
          [sym("=="), sym("ab"), 256n],
          [
            sym("let"),
            [
              [
                sym("sc"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("sc"), 0n],
              [
                sym("let*"),
                [
                  [sym("slk"), sym("i64"), [sym("+"), sym("sc"), 2128n]],
                  [sym("slkp"), sym("ptr"), [sym("i64->ptr"), sym("slk")]],
                  [sym("shd_a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136n]]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n], 0n],
                  [sym("call-void"), "rt_spin_lock", sym("slk")]
                ],
                [sym("store"), sym("i64"), sym("mp"), 0n, [sym("load"), sym("i64"), sym("shd_a"), 0n]],
                [sym("store"), sym("i64"), sym("shd_a"), 0n, sym("msg")],
                [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
                [sym("ret")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("ab"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
          [
            sym("let*"),
            [
              [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
              [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
              [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
              [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n], 0n],
              [sym("call-void"), "rt_spin_lock", sym("lk")]
            ],
            [
              sym("let"),
              [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("cnt_a"), 0n]]],
              [
                sym("if"),
                [sym("<"), sym("cnt"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 64n, 256n]],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("mp"), 0n, [sym("load"), sym("i64"), sym("hd_a"), 0n]],
                  [sym("store"), sym("i64"), sym("hd_a"), 0n, sym("msg")],
                  [sym("store"), sym("i64"), sym("cnt_a"), 0n, [sym("+"), sym("cnt"), 1n]],
                  [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                  [sym("ret")]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n]
          ]
        ],
        [sym("tailcall"), "rt_w2p_xf_blk_release", sym("msg"), sym("ab")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_fut_drain_dead",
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
          sym("let"),
          [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16n]]],
          [sym("if"), [sym("=="), sym("cur"), 0n], [sym("ret")]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16n, 0n],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let*"),
              [
                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                [
                  sym("enc"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 40n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("!="), [sym("and"), sym("enc"), 7n], 0n], [sym("!="), sym("enc"), 7n]],
                [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("enc"), -8n]]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("cur")],
                8n,
                [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n, 0n],
              [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_register_tc",
      [[sym("tc"), sym("i64")], [sym("m"), sym("i64")]],
      sym("->"),
      [sym("i64")],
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
        [
          sym("if"),
          [sym("!="), sym("tab"), 0n],
          [
            sym("let"),
            [
              [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
              [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n]],
              [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("len")],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("shl"), sym("i"), 4n]],
                  sym("m")
                ],
                [sym("ret"), 1n]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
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
                    [sym("and"), [sym("+"), [sym("+"), 16n, [sym("shl"), sym("cap"), 4n]], 4095n], -4096n]
                  ],
                  [sym("new_bytes"), sym("i64"), [sym("shl"), sym("old_bytes"), 1n]],
                  [sym("new_cap"), sym("i64"), [sym("shr"), [sym("-"), sym("new_bytes"), 16n], 4n]],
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
                  [sym("+"), 16n, [sym("shl"), sym("len"), 4n]]
                ],
                [sym("sys-void"), sym("munmap"), sym("tab"), sym("old_bytes")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntab")], 0n, sym("new_cap")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n, sym("ntab")],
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
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n, 255n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n, sym("tab")]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("len2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n]],
            [sym("woff"), sym("i64"), [sym("shl"), sym("len2"), 4n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tab"), 16n]], sym("woff"), sym("m")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tab"), 16n]],
            [sym("+"), sym("woff"), 8n],
            0n
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, [sym("+"), sym("len2"), 1n]],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, 1n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]],
            0n,
            [
              sym("+"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]],
            0n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n], 1n]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_register",
      [[sym("m"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w2p_sbin_register_tc", [sym("tc-load"), sym("base")], sym("m")]
    ],
    [
      sym("routine"),
      "rt_w2p_sbin_release_all_tc",
      [[sym("tc"), sym("i64")], [sym("unmap_tab"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n, 0n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n, 0n],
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
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0n]],
            [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("len")],
            [
              sym("let"),
              [
                [
                  sym("m"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("shl"), sym("i"), 4n]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, -1n], 1n],
                [
                  sym("impl"),
                  [
                    sym("apple"),
                    [
                      sym("call-void"),
                      "rt_pal_munmap_raw",
                      sym("m"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n]
                    ]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("sys-void"),
                      sym("munmap"),
                      sym("m"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8n, 0n],
          [
            sym("if"),
            [sym("!="), sym("unmap_tab"), 0n],
            [
              sym("let"),
              [
                [
                  sym("bytes"),
                  sym("i64"),
                  [sym("and"), [sym("+"), [sym("+"), 16n, [sym("shl"), sym("cap"), 4n]], 4095n], -4096n]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n, 0n],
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
      "rt_w2p_sbin_release_all",
      [[sym("unmap_tab"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w2p_sbin_release_all_tc", [sym("tc-load"), sym("base")], sym("unmap_tab")]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_abort",
      [[sym("est"), sym("i64")], [sym("err_kind"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
          [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
          [sym("no_throw"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 32n]]
        ],
        [sym("store"), sym("i64"), sym("ep"), 40n, sym("err_kind")],
        [
          sym("if"),
          [sym("!="), sym("m"), 0n],
          [
            sym("let"),
            [[sym("old_fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n]]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("m")],
              16n,
              [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1n, 60n]], sym("used")]
            ],
            [sym("store"), sym("i64"), sym("ep"), 0n, 0n],
            [sym("call-void"), "rt_w2p_msg_free", sym("m")]
          ]
        ],
        [sym("if"), [sym("!="), sym("no_throw"), 0n], [sym("ret")]],
        [
          sym("if"),
          [sym("=="), sym("err_kind"), 1n],
          [sym("call-void"), "rt_prim_oob"],
          [
            sym("if"),
            [sym("=="), sym("err_kind"), 2n],
            [sym("call-void"), "rt_gc_oom"],
            [
              sym("if"),
              [sym("=="), sym("err_kind"), 3n],
              [sym("call-void"), "rt_sb_stack_err"],
              [
                sym("if"),
                [sym("=="), sym("err_kind"), 4n],
                [sym("call-void"), "rt_sandbox_fuel_err"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_reserve",
      [[sym("est"), sym("i64")], [sym("need"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [sym("old_msg"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]]
        ],
        [sym("if"), [sym("=="), sym("old_msg"), 0n], [sym("ret")]],
        [
          sym("let*"),
          [
            [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 16n]],
            [sym("rem"), sym("i64"), [sym("-"), sym("cap"), sym("used")]]
          ],
          [sym("if"), [sym("u>="), sym("rem"), sym("need")], [sym("ret")]],
          [
            sym("let*"),
            [
              [sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 24n]],
              [sym("lim"), sym("i64"), [sym("if"), [sym("=="), sym("is_rem"), 1n], 16781312n, 67108864n]],
              [sym("old_ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("old_msg")], 8n]],
              [sym("req"), sym("i64"), [sym("+"), [sym("+"), 24n, sym("used")], sym("need")]],
              [sym("new_ab"), sym("i64"), [sym("shl"), sym("old_ab"), 1n]]
            ],
            [
              sym("while"),
              [sym("u<"), sym("new_ab"), sym("req")],
              [sym("set!"), sym("new_ab"), [sym("shl"), sym("new_ab"), 1n]]
            ],
            [sym("set!"), sym("new_ab"), [sym("and"), [sym("+"), sym("new_ab"), 4095n], -4096n]],
            [
              sym("if"),
              [sym("u>"), sym("new_ab"), sym("lim")],
              [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n], [sym("ret")]]
            ],
            [
              sym("let"),
              [[sym("nm"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", [sym("-"), sym("new_ab"), 24n]]]],
              [
                sym("if"),
                [sym("=="), sym("nm"), 0n],
                [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2n], [sym("ret")]]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), sym("nm")],
                [sym("i64->ptr"), sym("old_msg")],
                [sym("+"), 24n, sym("used")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8n, sym("new_ab")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old_msg")], 16n, 0n],
              [sym("call-void"), "rt_w2p_msg_free", sym("old_msg")],
              [
                sym("let"),
                [[sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]]],
                [sym("store"), sym("i64"), sym("ep2"), 0n, sym("nm")],
                [sym("store"), sym("i64"), sym("ep2"), 16n, [sym("-"), sym("new_ab"), 24n]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_u8",
      [[sym("est"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
          [sym("u"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>="), sym("u"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16n]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 1n],
            [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
            [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
          ]
        ],
        [
          sym("store"),
          sym("i8"),
          [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
          sym("u"),
          [sym("trunc"), sym("i8"), sym("b")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), 1n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_u32",
      [[sym("est"), sym("i64")], [sym("v"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
          [sym("u"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>"), [sym("+"), sym("u"), 4n], [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16n]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 4n],
            [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
            [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
          ]
        ],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
          sym("u"),
          [sym("trunc"), sym("i32"), sym("v")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), 4n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_u64",
      [[sym("est"), sym("i64")], [sym("v"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
          [sym("u"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>"), [sym("+"), sym("u"), 8n], [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16n]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 8n],
            [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
            [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("m"), 24n]], sym("u"), sym("v")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), 8n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_bytes",
      [[sym("est"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret")]],
      [
        sym("let*"),
        [
          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
          [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
          [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("m"), 0n],
            [sym("u>"), [sym("+"), sym("u"), sym("n")], [sym("load"), sym("i64"), sym("ep"), 16n]]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("n")],
            [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
            [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
          ]
        ],
        [
          sym("let"),
          [[sym("dst"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]],
          [
            sym("if"),
            [sym("<"), sym("n"), 64n],
            [
              sym("let"),
              [
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                [sym("k"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("k"), 8n], sym("n")],
                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("k"), sym("n")],
                [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("n")]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("n")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_str",
      [[sym("est"), sym("i64")], [sym("s"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2n]],
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
          [sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 24n]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("is_rem"), 0n], [sym("u>="), sym("slen"), 4096n]],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("hdr"), 248n], 144n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9n],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                  [sym("ret")]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16n]], 8n, 1n],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10n],
                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("w")],
                [
                  sym("let"),
                  [[sym("m_cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("m_cur"), 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("m_cur")],
                      16n,
                      [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m_cur")], 16n], [sym("shl"), 1n, 60n]]
                    ]
                  ]
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("u>"), sym("slen"), 67108864n],
              [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 1n], [sym("ret")]]
            ],
            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9n],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
              [sym("ret")]
            ],
            [
              sym("let*"),
              [
                [sym("mbytes"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 4128n], -4096n]],
                [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("mbytes"), 3n, 34n, -1n, 0n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2n], [sym("ret")]]
              ],
              [
                sym("let*"),
                [
                  [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]],
                  [sym("atotb"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 24n], -8n]],
                  [sym("shdr"), sym("i64"), [sym("or"), [sym("shl"), sym("atotb"), 8n], 144n]],
                  [sym("obj2"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2n]]
                ],
                [sym("store"), sym("i64"), sym("mp"), 0n, sym("mbytes")],
                [sym("store"), sym("i64"), sym("mp"), 8n, 1n],
                [sym("store"), sym("i64"), sym("mp"), 16n, sym("shdr")],
                [sym("store"), sym("i64"), sym("mp"), 24n, sym("slen")],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("m"), 32n]],
                  [sym("i64->ptr"), [sym("+"), sym("obj2"), 16n]],
                  sym("slen")
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), [sym("+"), sym("m"), 32n]],
                  sym("slen"),
                  [sym("trunc"), sym("i8"), 0n]
                ],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10n],
                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("or"), [sym("+"), sym("m"), 16n], 2n]],
                [
                  sym("let"),
                  [[sym("m_cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("m_cur"), 0n],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("m_cur")],
                      16n,
                      [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m_cur")], 16n], [sym("shl"), 1n, 60n]]
                    ]
                  ]
                ],
                [sym("ret")]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
            [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
            [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
            [sym("need"), sym("i64"), [sym("+"), 5n, sym("slen")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("m"), 0n],
              [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16n]]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
              [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
              [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]],
              [sym("src"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
            ],
            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 3n]],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), sym("bp")],
              1n,
              [sym("trunc"), sym("i32"), sym("slen")]
            ],
            [
              sym("if"),
              [sym("<"), sym("slen"), 64n],
              [
                sym("let"),
                [
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                  [sym("k"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("k"), 8n], sym("slen")],
                  [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("slen")],
                  [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ]
              ],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]],
                [sym("i64->ptr"), sym("src")],
                sym("slen")
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("need")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_enc_hnode",
      [[sym("est"), sym("i64")], [sym("hn"), sym("val")], [sym("depth"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("hn")]]],
        [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret")]],
        [
          sym("let"),
          [
            [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]],
            [
              sym("sb_fast"),
              sym("b1"),
              [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<="), sym("depth"), 256n]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 1n],
            [
              sym("let*"),
              [
                [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 1n]]],
                [sym("pk"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8n]],
                [sym("pv"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16n]]
              ],
              [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                [sym("ret")]
              ],
              [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
              [sym("ret")]
            ]
          ],
          [sym("if"), [sym("!="), sym("tg"), 5n], [sym("ret")]],
          [
            sym("let*"),
            [
              [
                sym("totb"),
                sym("i64"),
                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 8n]
              ],
              [sym("off"), sym("i64"), 16n]
            ],
            [
              sym("while"),
              [sym("u<"), sym("off"), sym("totb")],
              [
                sym("let*"),
                [
                  [
                    sym("el"),
                    sym("val"),
                    [
                      sym("load"),
                      sym("val"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5n]],
                      sym("off")
                    ]
                  ],
                  [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("ew"), 7n], 1n],
                  [
                    sym("let*"),
                    [
                      [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1n]]],
                      [sym("pk"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8n]],
                      [sym("pv"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16n]],
                      [sym("pkw"), sym("i64"), [sym("val->i64"), sym("pk")]],
                      [sym("kdone"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      sym("sb_fast"),
                      [
                        sym("let*"),
                        [
                          [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                          [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                          [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
                          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 16n]]
                        ],
                        [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
                        [
                          sym("if"),
                          [sym("=="), [sym("and"), sym("pkw"), 7n], 3n],
                          [
                            sym("let*"),
                            [
                              [
                                sym("ns"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pkw"), 3n]], 8n]
                              ],
                              [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ns")], 2n]],
                              [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("u<="), sym("nl"), 56n],
                                [sym("u<="), [sym("+"), [sym("+"), sym("u"), 13n], sym("nl")], sym("cap")]
                              ],
                              [
                                sym("let"),
                                [[sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 4n]],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("nl")]],
                                [
                                  sym("let"),
                                  [
                                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                                    [sym("k"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("nl")],
                                    [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                                  ]
                                ],
                                [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), [sym("+"), sym("u"), 5n], sym("nl")]],
                                [sym("set!"), sym("kdone"), 1n]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), sym("pkw"), 7n], 0n],
                              [sym("u<="), [sym("+"), sym("u"), 9n], sym("cap")]
                            ],
                            [
                              sym("let"),
                              [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                              [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), 1n]],
                              [sym("store"), sym("i64"), sym("bp"), 1n, [sym("sar"), sym("pkw"), 3n]],
                              [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
                              [sym("set!"), sym("kdone"), 1n]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("kdone"), 0n],
                      [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                        [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                        [sym("vdone"), sym("i64"), 0n]
                      ],
                      [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
                      [
                        sym("if"),
                        sym("sb_fast"),
                        [
                          sym("let"),
                          [
                            [sym("pvw"), sym("i64"), [sym("val->i64"), sym("pv")]],
                            [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
                            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 16n]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), sym("pvw"), 7n], 0n],
                              [sym("u<="), [sym("+"), sym("u"), 9n], sym("cap")]
                            ],
                            [
                              sym("let"),
                              [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                              [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), 1n]],
                              [sym("store"), sym("i64"), sym("bp"), 1n, [sym("sar"), sym("pvw"), 3n]],
                              [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
                              [sym("set!"), sym("vdone"), 1n]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("=="), sym("pvw"), 7n], [sym("u<"), sym("u"), sym("cap")]],
                              [
                                sym("progn"),
                                [
                                  sym("store"),
                                  sym("i8"),
                                  [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
                                  sym("u"),
                                  [sym("trunc"), sym("i8"), 0n]
                                ],
                                [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]],
                                [sym("set!"), sym("vdone"), 1n]
                              ],
                              [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("pvw"), 7n], 2n],
                                [
                                  sym("let*"),
                                  [
                                    [sym("so"), sym("i64"), [sym("-"), sym("pvw"), 2n]],
                                    [sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("u<="), sym("sl"), 56n],
                                      [sym("u<="), [sym("+"), [sym("+"), sym("u"), 13n], sym("sl")], sym("cap")]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]],
                                      [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 3n]],
                                      [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("sl")]],
                                      [
                                        sym("let"),
                                        [
                                          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                                          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16n]]],
                                          [sym("k"), sym("i64"), 0n]
                                        ],
                                        [
                                          sym("while"),
                                          [sym("<"), sym("k"), sym("sl")],
                                          [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                                        ]
                                      ],
                                      [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), [sym("+"), sym("u"), 5n], sym("sl")]],
                                      [sym("set!"), sym("vdone"), 1n]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("and"), sym("pvw"), 7n], 3n],
                                  [
                                    sym("let*"),
                                    [
                                      [
                                        sym("ns"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("pvw"), 3n]], 8n]
                                      ],
                                      [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ns")], 2n]],
                                      [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]]
                                    ],
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym("u<="), sym("nl"), 56n],
                                        [sym("u<="), [sym("+"), [sym("+"), sym("u"), 13n], sym("nl")], sym("cap")]
                                      ],
                                      [
                                        sym("let"),
                                        [[sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]],
                                        [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 4n]],
                                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("nl")]],
                                        [
                                          sym("let"),
                                          [
                                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                                            [sym("k"), sym("i64"), 0n]
                                          ],
                                          [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("nl")],
                                            [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                                          ]
                                        ],
                                        [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), [sym("+"), sym("u"), 5n], sym("nl")]],
                                        [sym("set!"), sym("vdone"), 1n]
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
                        sym("if"),
                        [sym("=="), sym("vdone"), 0n],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
                          [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                            [sym("ret")]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("ew"), 7n], 5n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("el"), sym("depth")],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                        [sym("ret")]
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
    ],
    [
      sym("routine"),
      "rt_w2p_enc_val",
      [[sym("est"), sym("i64")], [sym("v"), sym("val")], [sym("depth"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
          [
            sym("let"),
            [
              [
                sym("f"),
                sym("i64"),
                [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n], 1n]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n, sym("f")],
            [
              sym("if"),
              [sym("<"), sym("f"), 0n],
              [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 4n], [sym("ret")]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("slim"), 0n], [sym("u<="), [sym("fp-get")], sym("slim")]],
          [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 3n], [sym("ret")]]
        ]
      ],
      [
        sym("if"),
        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
        [sym("ret")]
      ],
      [
        sym("if"),
        [sym(">"), sym("depth"), 256n],
        [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n], [sym("ret")]]
      ],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 0n],
          [
            sym("let*"),
            [
              [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
              [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
              [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]]
            ],
            [
              sym("if"),
              [sym("u<="), [sym("+"), sym("u"), 9n], [sym("load"), sym("i64"), sym("ep"), 16n]],
              [
                sym("let"),
                [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), 1n]],
                [sym("store"), sym("i64"), sym("bp"), 1n, [sym("sar"), sym("w"), 3n]],
                [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
                [sym("ret")]
              ]
            ],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 1n],
            [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("sar"), sym("w"), 3n]],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("w"), 7n],
          [
            sym("let*"),
            [
              [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
              [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
              [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]]
            ],
            [
              sym("if"),
              [sym("u<"), sym("u"), [sym("load"), sym("i64"), sym("ep"), 16n]],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
                  sym("u"),
                  [sym("trunc"), sym("i8"), 0n]
                ],
                [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]],
                [sym("ret")]
              ]
            ],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 1n],
          [
            sym("let"),
            [
              [sym("cur"), sym("val"), sym("v")],
              [
                sym("sb_fast"),
                sym("b1"),
                [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
              ]
            ],
            [
              sym("while"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
              [
                sym("let*"),
                [
                  [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]]],
                  [sym("hd"), sym("val"), [sym("load"), sym("val"), sym("cp"), 8n]],
                  [sym("tl"), sym("val"), [sym("load"), sym("val"), sym("cp"), 16n]],
                  [sym("hw"), sym("i64"), [sym("val->i64"), sym("hd")]],
                  [sym("htg"), sym("i64"), [sym("and"), sym("hw"), 7n]],
                  [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                  [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                  [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
                  [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 16n]],
                  [sym("done"), sym("i64"), 0n]
                ],
                [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
                [
                  sym("if"),
                  sym("sb_fast"),
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("htg"), 0n], [sym("u<="), [sym("+"), sym("u"), 10n], sym("cap")]],
                    [
                      sym("let"),
                      [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                      [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), 5n]],
                      [sym("store"), sym("i8"), sym("bp"), 1n, [sym("trunc"), sym("i8"), 1n]],
                      [sym("store"), sym("i64"), sym("bp"), 2n, [sym("sar"), sym("hw"), 3n]],
                      [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 10n]],
                      [sym("set!"), sym("done"), 1n]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("=="), sym("hw"), 7n], [sym("u<="), [sym("+"), sym("u"), 2n], sym("cap")]],
                      [
                        sym("let"),
                        [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                        [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), 5n]],
                        [sym("store"), sym("i8"), sym("bp"), 1n, [sym("trunc"), sym("i8"), 0n]],
                        [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 2n]],
                        [sym("set!"), sym("done"), 1n]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("htg"), 3n],
                        [
                          sym("let*"),
                          [
                            [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("hw"), 3n]], 8n]],
                            [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ns")], 2n]],
                            [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("u<="), sym("nl"), 56n],
                              [sym("u<="), [sym("+"), [sym("+"), sym("u"), 14n], sym("nl")], sym("cap")]
                            ],
                            [
                              sym("let"),
                              [[sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]],
                              [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 5n]],
                              [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i8"), 4n]],
                              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 2n, [sym("trunc"), sym("i32"), sym("nl")]],
                              [
                                sym("let"),
                                [
                                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 6n]]],
                                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                                  [sym("k"), sym("i64"), 0n]
                                ],
                                [
                                  sym("while"),
                                  [sym("<"), sym("k"), sym("nl")],
                                  [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), [sym("+"), sym("u"), 6n], sym("nl")]],
                              [sym("set!"), sym("done"), 1n]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("htg"), 2n],
                          [
                            sym("let*"),
                            [
                              [sym("so"), sym("i64"), [sym("-"), sym("hw"), 2n]],
                              [sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]]
                            ],
                            [
                              sym("if"),
                              [
                                sym("and"),
                                [sym("u<="), sym("sl"), 56n],
                                [sym("u<="), [sym("+"), [sym("+"), sym("u"), 14n], sym("sl")], sym("cap")]
                              ],
                              [
                                sym("let"),
                                [[sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 5n]],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i8"), 3n]],
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 2n, [sym("trunc"), sym("i32"), sym("sl")]],
                                [
                                  sym("let"),
                                  [
                                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 6n]]],
                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16n]]],
                                    [sym("k"), sym("i64"), 0n]
                                  ],
                                  [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("sl")],
                                    [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                                  ]
                                ],
                                [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), [sym("+"), sym("u"), 6n], sym("sl")]],
                                [sym("set!"), sym("done"), 1n]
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
                  [sym("=="), sym("done"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("u<"), sym("u"), sym("cap")],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i8"),
                          [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
                          sym("u"),
                          [sym("trunc"), sym("i8"), 5n]
                        ],
                        [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]]
                      ],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 5n],
                        [
                          sym("if"),
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                          [sym("ret")]
                        ]
                      ]
                    ],
                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("hd"), [sym("+"), sym("depth"), 1n]],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                      [sym("ret")]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), sym("tl")]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("cw"), sym("i64"), [sym("val->i64"), sym("cur")]],
                [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]]
              ],
              [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]],
              [
                sym("if"),
                [
                  sym("and"),
                  sym("sb_fast"),
                  [sym("=="), sym("cw"), 7n],
                  [sym("u<"), sym("u"), [sym("load"), sym("i64"), sym("ep"), 16n]]
                ],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("+"), sym("m"), 24n]],
                    sym("u"),
                    [sym("trunc"), sym("i8"), 0n]
                  ],
                  [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 1n]],
                  [sym("ret")]
                ]
              ]
            ],
            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("cur"), [sym("+"), sym("depth"), 1n]],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 3n],
          [
            sym("let*"),
            [
              [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3n]], 8n]],
              [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ns")], 2n]],
              [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]],
              [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
              [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
              [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
              [sym("need"), sym("i64"), [sym("+"), 5n, sym("nl")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("m"), 0n],
                [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16n]]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
                [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
              ]
            ],
            [
              sym("let"),
              [
                [sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]],
                [sym("cap2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16n]]
              ],
              [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 4n]],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1n, [sym("trunc"), sym("i32"), sym("nl")]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("<"), sym("nl"), 64n],
                  [sym("u<="), [sym("+"), [sym("+"), sym("u"), sym("need")], 8n], sym("cap2")]
                ],
                [
                  sym("let"),
                  [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                    [sym("k"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("nl")],
                    [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                  ]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]],
                  [sym("i64->ptr"), [sym("+"), sym("no"), 16n]],
                  sym("nl")
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("need")]],
              [sym("ret")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [
            sym("let*"),
            [
              [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2n]],
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
              [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), sym("ep"), 24n], 0n],
                [sym("u>="), sym("slen"), 4096n]
              ],
              [sym("progn"), [sym("call-void"), "rt_w2p_enc_str", sym("est"), sym("v")], [sym("ret")]]
            ],
            [
              sym("let"),
              [
                [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
                [sym("need"), sym("i64"), [sym("+"), 5n, sym("slen")]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("m"), 0n],
                  [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16n]]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                  [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]],
                  [sym("if"), [sym("=="), sym("m"), 0n], [sym("ret")]]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]],
                  [sym("src"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 2n], 16n]],
                  [sym("cap2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16n]]
                ],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n, [sym("trunc"), sym("i8"), 3n]],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("bp")],
                  1n,
                  [sym("trunc"), sym("i32"), sym("slen")]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("<"), sym("slen"), 64n],
                    [sym("u<="), [sym("+"), [sym("+"), sym("u"), sym("need")], 8n], sym("cap2")]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]]],
                      [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                      [sym("k"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("slen")],
                      [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                    ]
                  ],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("bp"), 5n]],
                    [sym("i64->ptr"), sym("src")],
                    sym("slen")
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8n, [sym("+"), sym("u"), sym("need")]],
                [sym("ret")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let*"),
            [
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 104n],
              [
                sym("let*"),
                [
                  [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
                  [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                  [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                  [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]],
                  [
                    sym("sb_fast"),
                    sym("b1"),
                    [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
                  ],
                  [sym("i"), sym("i64"), 0n]
                ],
                [
                  sym("if"),
                  [sym("u<="), [sym("+"), sym("u"), 5n], [sym("load"), sym("i64"), sym("ep"), 16n]],
                  [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                    [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), 6n]],
                    [sym("store"), sym("i32"), sym("bp"), 1n, [sym("trunc"), sym("i32"), sym("n")]],
                    [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 5n]]
                  ],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 6n],
                    [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                      [sym("ret")]
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("n")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("el"),
                        sym("val"),
                        [
                          sym("loadx"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                          sym("i"),
                          8n,
                          16n
                        ]
                      ],
                      [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]],
                      [sym("etg"), sym("i64"), [sym("and"), sym("ew"), 7n]],
                      [sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                      [sym("m2"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 0n]],
                      [sym("u2"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 8n]],
                      [sym("cap2"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 16n]],
                      [sym("done"), sym("i64"), 0n]
                    ],
                    [sym("if"), [sym("=="), sym("m2"), 0n], [sym("ret")]],
                    [
                      sym("if"),
                      sym("sb_fast"),
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("etg"), 0n], [sym("u<="), [sym("+"), sym("u2"), 9n], sym("cap2")]],
                        [
                          sym("let"),
                          [[sym("bp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m2"), 24n], sym("u2")]]]],
                          [sym("store"), sym("i8"), sym("bp2"), 0n, [sym("trunc"), sym("i8"), 1n]],
                          [sym("store"), sym("i64"), sym("bp2"), 1n, [sym("sar"), sym("ew"), 3n]],
                          [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("+"), sym("u2"), 9n]],
                          [sym("set!"), sym("done"), 1n]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("=="), sym("ew"), 7n], [sym("u<"), sym("u2"), sym("cap2")]],
                          [
                            sym("progn"),
                            [
                              sym("store"),
                              sym("i8"),
                              [sym("i64->ptr"), [sym("+"), sym("m2"), 24n]],
                              sym("u2"),
                              [sym("trunc"), sym("i8"), 0n]
                            ],
                            [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("+"), sym("u2"), 1n]],
                            [sym("set!"), sym("done"), 1n]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("etg"), 3n],
                            [
                              sym("let*"),
                              [
                                [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 3n]], 8n]],
                                [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ns")], 2n]],
                                [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8n]]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("u<="), sym("nl"), 56n],
                                  [sym("u<="), [sym("+"), [sym("+"), sym("u2"), 13n], sym("nl")], sym("cap2")]
                                ],
                                [
                                  sym("let"),
                                  [[sym("bp2"), sym("i64"), [sym("+"), [sym("+"), sym("m2"), 24n], sym("u2")]]],
                                  [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp2")], 0n, [sym("trunc"), sym("i8"), 4n]],
                                  [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp2")], 1n, [sym("trunc"), sym("i32"), sym("nl")]],
                                  [
                                    sym("let"),
                                    [
                                      [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp2"), 5n]]],
                                      [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16n]]],
                                      [sym("k"), sym("i64"), 0n]
                                    ],
                                    [
                                      sym("while"),
                                      [sym("<"), sym("k"), sym("nl")],
                                      [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("+"), [sym("+"), sym("u2"), 5n], sym("nl")]],
                                  [sym("set!"), sym("done"), 1n]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("etg"), 2n],
                              [
                                sym("let*"),
                                [
                                  [sym("so"), sym("i64"), [sym("-"), sym("ew"), 2n]],
                                  [sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("u<="), sym("sl"), 56n],
                                    [sym("u<="), [sym("+"), [sym("+"), sym("u2"), 13n], sym("sl")], sym("cap2")]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("bp2"), sym("i64"), [sym("+"), [sym("+"), sym("m2"), 24n], sym("u2")]]],
                                    [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp2")], 0n, [sym("trunc"), sym("i8"), 3n]],
                                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp2")], 1n, [sym("trunc"), sym("i32"), sym("sl")]],
                                    [
                                      sym("let"),
                                      [
                                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp2"), 5n]]],
                                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("so"), 16n]]],
                                        [sym("k"), sym("i64"), 0n]
                                      ],
                                      [
                                        sym("while"),
                                        [sym("<"), sym("k"), sym("sl")],
                                        [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
                                      ]
                                    ],
                                    [sym("store"), sym("i64"), sym("ep2"), 8n, [sym("+"), [sym("+"), sym("u2"), 5n], sym("sl")]],
                                    [sym("set!"), sym("done"), 1n]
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
                      [sym("=="), sym("done"), 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("el"), [sym("+"), sym("depth"), 1n]],
                        [
                          sym("if"),
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                          [sym("ret")]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 168n],
              [
                sym("let*"),
                [
                  [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
                  [
                    sym("root"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]
                  ],
                  [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                  [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                  [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("u<="), [sym("+"), sym("u"), 5n], [sym("load"), sym("i64"), sym("ep"), 16n]],
                  [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                    [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), 7n]],
                    [sym("store"), sym("i32"), sym("bp"), 1n, [sym("trunc"), sym("i32"), sym("cnt")]],
                    [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 5n]]
                  ],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 7n],
                    [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("cnt")],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                      [sym("ret")]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("root"), [sym("+"), sym("depth"), 1n]],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 72n], [sym("=="), sym("sub"), 216n]],
              [
                sym("let*"),
                [
                  [
                    sym("raw0"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]
                  ],
                  [sym("op"), sym("i64"), [sym("if"), [sym("=="), sym("sub"), 72n], 8n, 11n]],
                  [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                  [
                    sym("raw_v"),
                    sym("i64"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("sub"), 72n],
                        [sym("=="), [sym("load"), sym("i64"), sym("ep"), 24n], 1n],
                        [sym("=="), [sym("shr"), sym("raw0"), 32n], 0n]
                      ],
                      [
                        sym("or"),
                        sym("raw0"),
                        [
                          sym("shl"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n],
                          32n
                        ]
                      ],
                      sym("raw0")
                    ]
                  ],
                  [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0n]],
                  [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("u<="), [sym("+"), sym("u"), 9n], [sym("load"), sym("i64"), sym("ep"), 16n]],
                  [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 24n], sym("u")]]]],
                    [sym("store"), sym("i8"), sym("bp"), 0n, [sym("trunc"), sym("i8"), sym("op")]],
                    [sym("store"), sym("i64"), sym("bp"), 1n, sym("raw_v")],
                    [sym("store"), sym("i64"), sym("ep"), 8n, [sym("+"), sym("u"), 9n]],
                    [sym("ret")]
                  ]
                ],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), sym("op")],
                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("raw_v")],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 136n], [sym("=="), sym("sub"), 56n]],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]],
                [
                  sym("call-void"),
                  "rt_w2p_enc_u8",
                  sym("est"),
                  [sym("if"), [sym("=="), sym("sub"), 136n], 12n, 21n]
                ],
                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                [
                  sym("call-void"),
                  "rt_w2p_enc_bytes",
                  sym("est"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                  [sym("shl"), sym("n"), 3n]
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 88n], [sym("=="), sym("sub"), 184n]],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 88n], 16n, 17n]],
                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                [
                  sym("call-void"),
                  "rt_w2p_enc_bytes",
                  sym("est"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                  [sym("shl"), sym("n"), 2n]
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 248n],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 18n],
                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                [
                  sym("call-void"),
                  "rt_w2p_enc_bytes",
                  sym("est"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                  sym("n")
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
              [
                sym("let"),
                [
                  [sym("nf"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]],
                  [
                    sym("tval"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]
                  ]
                ],
                [
                  sym("call-void"),
                  "rt_w2p_enc_u8",
                  sym("est"),
                  [sym("if"), [sym("=="), sym("sub"), 120n], 13n, 14n]
                ],
                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nf")],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                  [sym("ret")]
                ],
                [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("tval"), [sym("+"), sym("depth"), 1n]],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                  [sym("ret")]
                ],
                [
                  sym("call-void"),
                  "rt_w2p_enc_bytes",
                  sym("est"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5n], 16n],
                  [sym("shl"), sym("nf"), 3n]
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 200n],
              [
                sym("let*"),
                [
                  [sym("op2"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]]],
                  [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("op2"), 8n]],
                  [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("op2"), 16n]],
                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("op2"), 24n]]
                ],
                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 15n],
                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("slen")],
                [
                  sym("call-void"),
                  "rt_w2p_enc_bytes",
                  sym("est"),
                  [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], 16n], sym("off")],
                  sym("slen")
                ],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 176n],
              [
                sym("let"),
                [[sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 24n]]],
                [
                  sym("if"),
                  [sym("=="), sym("is_rem"), 1n],
                  [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n], [sym("ret")]]
                ],
                [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9n],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                  [sym("ret")]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("pend"),
                      sym("i64"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]
                    ]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("pend"), 0n],
                      [sym("!="), sym("pend"), 1n],
                      [sym("!="), sym("pend"), 2n]
                    ],
                    [
                      sym("progn"),
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64n]], 0n, 1n],
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n],
                      [
                        sym("let"),
                        [[sym("m_cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n]]],
                        [
                          sym("if"),
                          [sym("!="), sym("m_cur"), 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("m_cur")],
                            16n,
                            [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m_cur")], 16n], [sym("shl"), 1n, 60n]]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("fslot"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]
                      ]
                    ],
                    [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 19n],
                    [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("pend")],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                      [sym("ret")]
                    ],
                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("fslot"), [sym("+"), sym("depth"), 1n]],
                    [sym("ret")]
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 6n],
          [
            sym("let*"),
            [
              [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6n]]],
              [sym("sign"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
              [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]]
            ],
            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 2n],
            [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("sign")],
            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nl")],
            [
              sym("call-void"),
              "rt_w2p_enc_bytes",
              sym("est"),
              [sym("+"), [sym("-"), sym("w"), 6n], 24n],
              [sym("shl"), sym("nl"), 2n]
            ],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 4n],
          [
            sym("let"),
            [[sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 24n]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("is_rem"), 1n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 48n], 0n]
              ],
              [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n], [sym("ret")]]
            ],
            [
              sym("let*"),
              [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 4n]]],
                [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]],
                [sym("ar"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 16n]],
                [sym("nenv"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24n]],
                [sym("sv"), sym("val"), [sym("load"), sym("val"), sym("cp"), 32n]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 20n],
              [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("fn_p")],
              [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("ar")],
              [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nenv")],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                [sym("ret")]
              ],
              [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("sv"), [sym("+"), sym("depth"), 1n]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                [sym("ret")]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nenv")],
                [
                  sym("let"),
                  [
                    [
                      sym("ev"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 4n]],
                        sym("i"),
                        8n,
                        40n
                      ]
                    ]
                  ],
                  [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("ev"), [sym("+"), sym("depth"), 1n]],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0n], 0n],
                    [sym("ret")]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret")]
            ]
          ]
        ],
        [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_encode_impl",
      [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("msg"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0n]]],
        [sym("if"), [sym("=="), sym("msg"), 0n], [sym("ret"), 0n, 2n]],
        [
          sym("let*"),
          [
            [sym("est"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56n]]],
            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]]
          ],
          [sym("store"), sym("i64"), sym("ep"), 0n, sym("msg")],
          [sym("store"), sym("i64"), sym("ep"), 8n, 0n],
          [
            sym("store"),
            sym("i64"),
            sym("ep"),
            16n,
            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8n], 24n]
          ],
          [sym("store"), sym("i64"), sym("ep"), 24n, [sym("and"), sym("is_remote"), 255n]],
          [sym("store"), sym("i64"), sym("ep"), 32n, 1n],
          [sym("store"), sym("i64"), sym("ep"), 40n, 0n],
          [sym("store"), sym("i64"), sym("ep"), 48n, [sym("shr"), sym("is_remote"), 8n]],
          [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("v"), 0n],
          [
            sym("let*"),
            [
              [sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
              [sym("fmsg"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 0n]],
              [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 8n]],
              [sym("ek"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 40n]]
            ],
            [sym("if"), [sym("=="), sym("fmsg"), 0n], [sym("ret"), 0n, sym("ek")]],
            [
              sym("let"),
              [[sym("old_fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fmsg")], 16n]]],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("fmsg")],
                16n,
                [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1n, 60n]], sym("used")]
              ],
              [sym("ret"), sym("fmsg"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wire_encode_status",
      [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
        [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
        [sym("ret"), sym("fmsg"), [sym("if"), [sym("!="), sym("fmsg"), 0n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_wire_encode",
      [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
        [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
        [sym("if"), [sym("!="), sym("fmsg"), 0n], [sym("ret"), sym("fmsg")]],
        [
          sym("if"),
          [sym("=="), sym("ek"), 1n],
          [sym("call-void"), "rt_prim_oob"],
          [
            sym("if"),
            [sym("=="), sym("ek"), 2n],
            [sym("call-void"), "rt_gc_oom"],
            [
              sym("if"),
              [sym("=="), sym("ek"), 3n],
              [sym("call-void"), "rt_sb_stack_err"],
              [
                sym("if"),
                [sym("=="), sym("ek"), 4n],
                [sym("call-void"), "rt_sandbox_fuel_err"],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_dec_fail",
      [[sym("cst"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]],
        [sym("store"), sym("i64"), sym("cp"), 16n, 0n],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24n], 0n],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_dec_val",
      [[sym("cst"), sym("i64")], [sym("depth"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym(">"), sym("depth"), 256n],
        [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
      ],
      [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], [sym("call-void"), "rt_w1s_sb_tick"]],
      [
        sym("let*"),
        [
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
          [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]],
          [sym("end"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]],
          [sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24n]]
        ],
        [
          sym("if"),
          [sym("u>="), sym("cur"), sym("end")],
          [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
        ],
        [
          sym("let"),
          [
            [
              sym("op"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cur")], 0n]]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]],
          [sym("store"), sym("i64"), sym("cp"), 0n, sym("cur")],
          [
            sym("if"),
            [sym("=="), sym("op"), 1n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
                [
                  sym("if"),
                  [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]]]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("op"), 0n], [sym("ret"), [null]]],
          [
            sym("if"),
            [sym("=="), sym("op"), 5n],
            [
              sym("let"),
              [
                [sym("rlst"), sym("val"), [null]],
                [sym("cont"), sym("i64"), 1n],
                [
                  sym("sb_fast"),
                  sym("b1"),
                  [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
                ]
              ],
              [
                sym("while"),
                [sym("!="), sym("cont"), 0n],
                [
                  sym("let"),
                  [
                    [sym("el"), sym("val"), [null]],
                    [sym("c0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n]],
                    [sym("e0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8n]],
                    [sym("fast"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
                    [
                      sym("let"),
                      [
                        [
                          sym("eop"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c0")], 0n]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("eop"), 0n],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 1n]],
                          [sym("set!"), sym("fast"), 1n]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("=="), sym("eop"), 1n], [sym("u<="), [sym("+"), sym("c0"), 9n], sym("e0")]],
                          [
                            sym("let"),
                            [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c0")], 1n]]],
                            [
                              sym("if"),
                              [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 9n]],
                                [sym("set!"), sym("el"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]]],
                                [sym("set!"), sym("fast"), 1n]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("eop"), 4n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                            [
                              sym("let"),
                              [
                                [
                                  sym("slen"),
                                  sym("i64"),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("c0")], 1n]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("c0"), 5n]]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("u<="), sym("slen"), 4096n],
                                  [sym("u<="), [sym("+"), sym("p0"), sym("slen")], sym("e0")]
                                ],
                                [
                                  sym("progn"),
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("p0"), sym("slen")]],
                                  [sym("set!"), sym("el"), [sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")]],
                                  [sym("set!"), sym("fast"), 1n]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("=="), sym("eop"), 3n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("slen"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("c0")], 1n]]
                                  ],
                                  [sym("p0"), sym("i64"), [sym("+"), sym("c0"), 5n]]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("u<="), sym("slen"), 67108864n],
                                    [sym("u<="), [sym("+"), sym("p0"), sym("slen")], sym("e0")]
                                  ],
                                  [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("p0"), sym("slen")]],
                                    [sym("set!"), sym("el"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]],
                                    [sym("set!"), sym("fast"), 1n]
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
                    sym("if"),
                    [sym("=="), sym("fast"), 0n],
                    [
                      sym("progn"),
                      [sym("set!"), sym("el"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                        [sym("ret"), [null]]
                      ]
                    ]
                  ],
                  [
                    sym("let*"),
                    [[sym("hp0"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 24n]]],
                    [
                      sym("if"),
                      [sym("and"), [sym("u>="), sym("nxt"), sym("hp0")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                      [
                        sym("let"),
                        [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
                        [sym("hp-set"), sym("nxt")],
                        [sym("store"), sym("i64"), sym("pp"), 0n, 6152n],
                        [sym("store"), sym("val"), sym("pp"), 8n, sym("el")],
                        [sym("store"), sym("val"), sym("pp"), 16n, sym("rlst")],
                        [sym("set!"), sym("rlst"), [sym("i64->val"), [sym("or"), sym("hp0"), 1n]]]
                      ],
                      [sym("set!"), sym("rlst"), [sym("call"), "rt_b_cons", sym("el"), sym("rlst")]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("nc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n]],
                    [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("u>="), sym("nc"), sym("ne")],
                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("nc")], 0n]],
                      5n
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("nc"), 1n]],
                    [sym("set!"), sym("cont"), 0n]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("tl"), sym("val"), [null]],
                  [sym("c1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n]],
                  [sym("e1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8n]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    sym("sb_fast"),
                    [sym("u<"), sym("c1"), sym("e1")],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c1")], 0n]],
                      0n
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c1"), 1n]],
                  [
                    sym("progn"),
                    [sym("set!"), sym("tl"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                      [sym("ret"), [null]]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("acc"), sym("val"), sym("tl")],
                    [sym("rc"), sym("val"), sym("rlst")],
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
                  ],
                  [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("rc")], 7n], 1n],
                    [
                      sym("let*"),
                      [
                        [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("rc")], 1n]],
                        [sym("nx"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16n]]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("u>="), sym("obj"), sym("ns")], [sym("u<"), sym("obj"), sym("ne")]],
                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("obj")], 16n, sym("acc")],
                        [sym("call-void"), "rt_rem_slot", [sym("+"), sym("obj"), 16n], [sym("val->i64"), sym("acc")]]
                      ],
                      [sym("set!"), sym("acc"), sym("rc")],
                      [sym("set!"), sym("rc"), sym("nx")]
                    ]
                  ],
                  [sym("ret"), sym("acc")]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 3n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("slen"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("slen"), 67108864n],
                    [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("slen")]],
                [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 4n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("slen"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("slen"), 4096n],
                    [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("slen")]],
                [sym("ret"), [sym("call"), "rt_intern_buf_ptr", sym("p0"), sym("slen")]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 6n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("cnt"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("cnt"), 33554432n],
                    [sym("u>"), sym("cnt"), [sym("-"), sym("end"), sym("p0")]]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, sym("p0")],
                [
                  sym("let"),
                  [
                    [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
                    [
                      sym("sb_fast"),
                      sym("b1"),
                      [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
                    ],
                    [sym("i"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                      sym("let"),
                      [
                        [sym("el"), sym("val"), [null]],
                        [sym("c0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n]],
                        [sym("e0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8n]],
                        [sym("fast"), sym("i64"), 0n]
                      ],
                      [
                        sym("if"),
                        [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
                        [
                          sym("let"),
                          [
                            [
                              sym("eop"),
                              sym("i64"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c0")], 0n]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("eop"), 0n],
                            [
                              sym("progn"),
                              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 1n]],
                              [sym("set!"), sym("fast"), 1n]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("=="), sym("eop"), 1n], [sym("u<="), [sym("+"), sym("c0"), 9n], sym("e0")]],
                              [
                                sym("let"),
                                [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c0")], 1n]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                                  [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 9n]],
                                    [sym("set!"), sym("el"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]]],
                                    [sym("set!"), sym("fast"), 1n]
                                  ]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("eop"), 4n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("slen"),
                                      sym("i64"),
                                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("c0")], 1n]]
                                    ],
                                    [sym("sp0"), sym("i64"), [sym("+"), sym("c0"), 5n]]
                                  ],
                                  [
                                    sym("if"),
                                    [
                                      sym("and"),
                                      [sym("u<="), sym("slen"), 4096n],
                                      [sym("u<="), [sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                                    ],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("sp0"), sym("slen")]],
                                      [sym("set!"), sym("el"), [sym("call"), "rt_intern_buf_ptr", sym("sp0"), sym("slen")]],
                                      [sym("set!"), sym("fast"), 2n]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("and"), [sym("=="), sym("eop"), 3n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("slen"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("c0")], 1n]]
                                      ],
                                      [sym("sp0"), sym("i64"), [sym("+"), sym("c0"), 5n]]
                                    ],
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym("u<="), sym("slen"), 67108864n],
                                        [sym("u<="), [sym("+"), sym("sp0"), sym("slen")], sym("e0")]
                                      ],
                                      [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("sp0"), sym("slen")]],
                                        [sym("set!"), sym("el"), [sym("call"), "rt_w1s_str_from_buf", sym("sp0"), sym("slen")]],
                                        [sym("set!"), sym("fast"), 2n]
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
                        sym("if"),
                        [sym("=="), sym("fast"), 1n],
                        [
                          sym("storex"),
                          sym("val"),
                          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("out")], 5n]],
                          sym("i"),
                          8n,
                          16n,
                          sym("el")
                        ],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("=="), sym("fast"), 0n],
                            [
                              sym("progn"),
                              [sym("set!"), sym("el"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                              [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                                [sym("ret"), [null]]
                              ]
                            ]
                          ],
                          [
                            sym("let"),
                            [
                              [sym("vobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 5n]],
                              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                              [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("u>="), sym("vobj"), sym("ns")], [sym("u<"), sym("vobj"), sym("ne")]],
                              [sym("storex"), sym("val"), [sym("i64->ptr"), sym("vobj")], sym("i"), 8n, 16n, sym("el")],
                              [
                                sym("call-void"),
                                "rt_rem_slot",
                                [sym("+"), sym("vobj"), [sym("+"), 16n, [sym("shl"), sym("i"), 3n]]],
                                [sym("val->i64"), sym("el")]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ],
                  [sym("ret"), sym("out")]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 7n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("cnt"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("cnt"), 16777216n],
                    [sym("u>"), [sym("shl"), sym("cnt"), 1n], [sym("-"), sym("end"), sym("p0")]]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, sym("p0")],
                [
                  sym("let"),
                  [
                    [sym("m"), sym("val"), [sym("call"), "rt_b_make_map"]],
                    [
                      sym("sb_fast"),
                      sym("b1"),
                      [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("<"), sym("depth"), 256n]]
                    ],
                    [sym("i"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                      sym("let"),
                      [
                        [sym("mk"), sym("val"), [null]],
                        [sym("c0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n]],
                        [sym("e0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8n]],
                        [sym("kfast"), sym("i64"), 0n]
                      ],
                      [
                        sym("if"),
                        [sym("and"), sym("sb_fast"), [sym("u<"), sym("c0"), sym("e0")]],
                        [
                          sym("let"),
                          [
                            [
                              sym("kop"),
                              sym("i64"),
                              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c0")], 0n]]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("kop"), 4n], [sym("u<="), [sym("+"), sym("c0"), 5n], sym("e0")]],
                            [
                              sym("let"),
                              [
                                [
                                  sym("slen"),
                                  sym("i64"),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("c0")], 1n]]
                                ],
                                [sym("kp0"), sym("i64"), [sym("+"), sym("c0"), 5n]]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("u<="), sym("slen"), 4096n],
                                  [sym("u<="), [sym("+"), sym("kp0"), sym("slen")], sym("e0")]
                                ],
                                [
                                  sym("progn"),
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("kp0"), sym("slen")]],
                                  [sym("set!"), sym("mk"), [sym("call"), "rt_intern_buf_ptr", sym("kp0"), sym("slen")]],
                                  [sym("set!"), sym("kfast"), 1n]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("=="), sym("kop"), 1n], [sym("u<="), [sym("+"), sym("c0"), 9n], sym("e0")]],
                              [
                                sym("let"),
                                [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c0")], 1n]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                                  [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c0"), 9n]],
                                    [sym("set!"), sym("mk"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]]],
                                    [sym("set!"), sym("kfast"), 1n]
                                  ]
                                ]
                              ]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("kfast"), 0n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("mk"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                          [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                            [sym("ret"), [null]]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [sym("mv"), sym("val"), [null]],
                          [sym("c1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n]],
                          [sym("e1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8n]],
                          [sym("vfast"), sym("i64"), 0n]
                        ],
                        [
                          sym("if"),
                          [sym("and"), sym("sb_fast"), [sym("u<"), sym("c1"), sym("e1")]],
                          [
                            sym("let"),
                            [
                              [
                                sym("vop"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c1")], 0n]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("vop"), 0n],
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c1"), 1n]],
                                [sym("set!"), sym("vfast"), 1n]
                              ],
                              [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("vop"), 1n], [sym("u<="), [sym("+"), sym("c1"), 9n], sym("e1")]],
                                [
                                  sym("let"),
                                  [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c1")], 1n]]],
                                  [
                                    sym("if"),
                                    [sym("=="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")],
                                    [
                                      sym("progn"),
                                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c1"), 9n]],
                                      [sym("set!"), sym("mv"), [sym("fix-word"), [sym("shl"), sym("xv"), 3n]]],
                                      [sym("set!"), sym("vfast"), 1n]
                                    ]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("and"), [sym("=="), sym("vop"), 3n], [sym("u<="), [sym("+"), sym("c1"), 5n], sym("e1")]],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("slen"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("c1")], 1n]]
                                      ],
                                      [sym("vp0"), sym("i64"), [sym("+"), sym("c1"), 5n]]
                                    ],
                                    [
                                      sym("if"),
                                      [
                                        sym("and"),
                                        [sym("u<="), sym("slen"), 67108864n],
                                        [sym("u<="), [sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                                      ],
                                      [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("vp0"), sym("slen")]],
                                        [sym("set!"), sym("mv"), [sym("call"), "rt_w1s_str_from_buf", sym("vp0"), sym("slen")]],
                                        [sym("set!"), sym("vfast"), 1n]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("vop"), 4n], [sym("u<="), [sym("+"), sym("c1"), 5n], sym("e1")]],
                                    [
                                      sym("let"),
                                      [
                                        [
                                          sym("slen"),
                                          sym("i64"),
                                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("c1")], 1n]]
                                        ],
                                        [sym("vp0"), sym("i64"), [sym("+"), sym("c1"), 5n]]
                                      ],
                                      [
                                        sym("if"),
                                        [
                                          sym("and"),
                                          [sym("u<="), sym("slen"), 4096n],
                                          [sym("u<="), [sym("+"), sym("vp0"), sym("slen")], sym("e1")]
                                        ],
                                        [
                                          sym("progn"),
                                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("vp0"), sym("slen")]],
                                          [sym("set!"), sym("mv"), [sym("call"), "rt_intern_buf_ptr", sym("vp0"), sym("slen")]],
                                          [sym("set!"), sym("vfast"), 1n]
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
                          sym("if"),
                          [sym("=="), sym("vfast"), 0n],
                          [
                            sym("progn"),
                            [sym("set!"), sym("mv"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]],
                            [
                              sym("if"),
                              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("m"), [sym("call"), "rt_fbip_map_put", sym("m"), sym("mk"), sym("mv")]]
                      ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ],
                  [sym("ret"), sym("m")]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 10n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("or"), [sym("!="), sym("is_rem"), 0n], [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")]],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let*"),
                [
                  [sym("sv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("m"), sym("i64"), [sym("-"), [sym("-"), sym("sv"), 2n], 16n]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_w2p_sbin_register", sym("m")], 0n],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("m"), 16n], 2n]]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("op"), 8n], [sym("=="), sym("op"), 11n]],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let*"),
                [
                  [sym("raw0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("hdr"), sym("i64"), [sym("if"), [sym("=="), sym("op"), 8n], 4168n, 4312n]],
                  [
                    sym("raw_v"),
                    sym("i64"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("op"), 8n],
                        [sym("!="), sym("is_rem"), 0n],
                        [sym("=="), [sym("shr"), sym("raw0"), 32n], 0n]
                      ],
                      [sym("or"), sym("raw0"), -4294967296n],
                      sym("raw0")
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
                [
                  sym("let"),
                  [[sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, sym("hdr")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("raw_v")],
                  [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 2n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 12n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let*"),
                [
                  [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [
                    sym("nl"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 8n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 12n]],
                  [sym("lbytes"), sym("i64"), [sym("shl"), sym("nl"), 2n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("and"), [sym("!="), sym("sign"), 1n], [sym("!="), sym("sign"), -1n]],
                    [sym("=="), sym("nl"), 0n],
                    [sym("u>"), sym("nl"), 65536n],
                    [sym("u>"), [sym("+"), sym("p0"), sym("lbytes")], sym("end")]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("p0")], [sym("-"), sym("nl"), 1n], 4n, 0n],
                    0n
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("lbytes")]],
                [
                  sym("let*"),
                  [
                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 24n, sym("lbytes")], 7n], -8n]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                  ],
                  [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 48n]],
                  [sym("store"), sym("i64"), sym("pp"), 8n, sym("sign")],
                  [sym("store"), sym("i64"), sym("pp"), 16n, sym("nl")],
                  [
                    sym("if"),
                    [sym(">"), sym("totb"), 24n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8n, 0n]
                  ],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("p"), 24n]],
                    [sym("i64->ptr"), sym("p0")],
                    sym("lbytes")
                  ],
                  [sym("ret"), [sym("call"), "rt_big_norm", [sym("i64->val"), [sym("or"), sym("p"), 6n]]]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("op"), 12n],
              [sym("=="), sym("op"), 21n],
              [sym("=="), sym("op"), 16n],
              [sym("=="), sym("op"), 17n],
              [sym("=="), sym("op"), 18n]
            ],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("cnt"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]],
                  [
                    sym("eb"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
                      8n,
                      [sym("if"), [sym("=="), sym("op"), 18n], 1n, 4n]
                    ]
                  ],
                  [
                    sym("maxc"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
                      33554430n,
                      [sym("if"), [sym("=="), sym("op"), 18n], 268435456n, 134217724n]
                    ]
                  ],
                  [
                    sym("sub"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("op"), 12n],
                      136n,
                      [
                        sym("if"),
                        [sym("=="), sym("op"), 21n],
                        56n,
                        [sym("if"), [sym("=="), sym("op"), 16n], 88n, [sym("if"), [sym("=="), sym("op"), 17n], 184n, 248n]]
                      ]
                    ]
                  ],
                  [sym("dbytes"), sym("i64"), [sym("*"), sym("cnt"), sym("eb")]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("cnt"), sym("maxc")],
                    [sym("u>"), [sym("+"), sym("p0"), sym("dbytes")], sym("end")]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("dbytes")]],
                [
                  sym("let*"),
                  [
                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("dbytes")], 7n], -8n]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("p")],
                    0n,
                    [sym("or"), [sym("shl"), sym("totb"), 8n], sym("sub")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("cnt")],
                  [
                    sym("if"),
                    [sym(">"), sym("totb"), 16n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8n, 0n]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("dbytes"), 0n],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
                      [sym("i64->ptr"), sym("p0")],
                      sym("dbytes")
                    ]
                  ],
                  [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("op"), 13n], [sym("=="), sym("op"), 14n]],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("nf"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ],
                  [sym("sub"), sym("i64"), [sym("if"), [sym("=="), sym("op"), 13n], 120n, 152n]]
                ],
                [
                  sym("if"),
                  [sym("u>"), sym("nf"), 33554432n],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 4n]],
                [
                  sym("let"),
                  [[sym("tval"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                    [sym("ret"), [null]]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("c2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n]],
                      [sym("e2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8n]],
                      [sym("dbytes"), sym("i64"), [sym("shl"), sym("nf"), 3n]]
                    ],
                    [
                      sym("if"),
                      [sym("u>"), [sym("+"), sym("c2"), sym("dbytes")], sym("e2")],
                      [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0n, [sym("+"), sym("c2"), sym("dbytes")]],
                    [
                      sym("let*"),
                      [
                        [sym("totb"), sym("i64"), [sym("+"), 16n, sym("dbytes")]],
                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("p")],
                        0n,
                        [sym("or"), [sym("shl"), sym("totb"), 8n], sym("sub")]
                      ],
                      [sym("store"), sym("val"), [sym("i64->ptr"), sym("p")], 8n, sym("tval")],
                      [
                        sym("if"),
                        [sym(">"), sym("dbytes"), 0n],
                        [
                          sym("memcpy"),
                          [sym("i64->ptr"), [sym("+"), sym("p"), 16n]],
                          [sym("i64->ptr"), sym("c2")],
                          sym("dbytes")
                        ]
                      ],
                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 15n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("slen"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("slen"), 67108864n],
                    [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("p0"), sym("slen")]],
                [
                  sym("let*"),
                  [
                    [sym("bstr"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]],
                    [sym("sp"), sym("i64"), [sym("call"), "rt_alloc", 32n]]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n, 8392n],
                  [sym("store"), sym("val"), [sym("i64->ptr"), sym("sp")], 8n, sym("bstr")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24n, sym("slen")],
                  [sym("ret"), [sym("i64->val"), [sym("or"), sym("sp"), 5n]]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 19n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("or"), [sym("!="), sym("is_rem"), 0n], [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")]],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [[sym("pend"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), sym("cur"), 8n]],
                [
                  sym("let"),
                  [
                    [
                      sym("fslot"),
                      sym("val"),
                      [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                    [sym("ret"), [null]]
                  ],
                  [
                    sym("let"),
                    [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24n]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, 6320n],
                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("fp")], 8n, sym("fslot")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16n, sym("pend")],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("pend"), 0n],
                        [sym("!="), sym("pend"), 1n],
                        [sym("!="), sym("pend"), 2n]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_w1s_fut_weak_reg", sym("fp"), sym("pend"), 0n], 0n],
                        [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n]
                      ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5n]]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("op"), 20n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("or"), [sym("!="), sym("is_rem"), 0n], [sym("u>"), [sym("+"), sym("cur"), 20n], sym("end")]],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
              ],
              [
                sym("let"),
                [
                  [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("ar"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                  [
                    sym("nenv"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 16n]]
                  ],
                  [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 20n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("nenv"), 65536n],
                    [sym("u>"), sym("nenv"), [sym("-"), sym("end"), sym("p0")]]
                  ],
                  [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0n, sym("p0")],
                [
                  sym("let"),
                  [[sym("sv"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                    [sym("ret"), [null]]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("clo"),
                        sym("val"),
                        [sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
                      ],
                      [sym("i"), sym("i64"), 0n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("i"), sym("nenv")],
                      [
                        sym("let"),
                        [[sym("ev"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1n]]]],
                        [
                          sym("if"),
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16n], 0n],
                          [sym("ret"), [null]]
                        ],
                        [
                          sym("let"),
                          [
                            [sym("cobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("clo")], 4n]],
                            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
                          ],
                          [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("cobj"), sym("ns")], [sym("u<"), sym("cobj"), sym("ne")]],
                            [sym("storex"), sym("val"), [sym("i64->ptr"), sym("cobj")], sym("i"), 8n, 40n, sym("ev")],
                            [
                              sym("call-void"),
                              "rt_rem_slot",
                              [sym("+"), sym("cobj"), [sym("+"), 40n, [sym("shl"), sym("i"), 3n]]],
                              [sym("val->i64"), sym("ev")]
                            ]
                          ]
                        ]
                      ],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ],
                    [sym("ret"), sym("clo")]
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wire_decode",
      [[sym("msg"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [
        sym("let*"),
        [
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
          [sym("fl"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 16n]],
          [sym("is_rem"), sym("i64"), [sym("and"), [sym("shr"), sym("fl"), 62n], 1n]],
          [sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295n]],
          [sym("beg"), sym("i64"), [sym("+"), sym("msg"), 24n]],
          [sym("end"), sym("i64"), [sym("+"), sym("beg"), sym("plen")]],
          [sym("cst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]
        ],
        [sym("store"), sym("i64"), sym("cp"), 0n, sym("beg")],
        [sym("store"), sym("i64"), sym("cp"), 8n, sym("end")],
        [sym("store"), sym("i64"), sym("cp"), 16n, 1n],
        [sym("store"), sym("i64"), sym("cp"), 24n, sym("is_rem")],
        [
          sym("let*"),
          [
            [sym("v"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), 0n]],
            [sym("cp2"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
            [sym("ok"), sym("i64"), [sym("load"), sym("i64"), sym("cp2"), 16n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("ok"), 0n],
              [sym("!="), sym("is_rem"), 0n],
              [sym("!="), [sym("load"), sym("i64"), sym("cp2"), 0n], [sym("load"), sym("i64"), sym("cp2"), 8n]]
            ],
            [sym("set!"), sym("ok"), 0n]
          ],
          [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0n], sym("v"), [null]], sym("ok")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_xheap_copy",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("msg"), sym("i64"), [sym("call"), "rt_wire_encode", sym("v"), 0n]]],
        [
          sym("let-mv"),
          [[sym("out"), sym("val")], [sym("ok"), sym("i64")]],
          [sym("call"), "rt_wire_decode", sym("msg")],
          [sym("call-void"), "rt_w2p_msg_free", sym("msg")],
          [
            sym("if"),
            [sym("=="), sym("ok"), 0n],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_zero_qwords",
      [[sym("base"), sym("i64")], [sym("nbytes"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("p"), sym("i64"), sym("base")],
          [sym("e"), sym("i64"), [sym("+"), sym("base"), sym("nbytes")]]
        ],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("let"),
              [[sym("z"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]]],
              [
                sym("while"),
                [sym("u<"), sym("p"), sym("e")],
                [
                  sym("let"),
                  [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 0n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 16n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 32n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 48n, sym("z")]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), 64n]]
              ]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("let"),
              [[sym("z"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]]],
              [
                sym("while"),
                [sym("u<"), sym("p"), sym("e")],
                [
                  sym("let"),
                  [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 0n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 16n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 32n, sym("z")],
                  [sym("vstore"), [sym("vec"), sym("i64"), 2n], sym("pp"), 48n, sym("z")]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), 64n]]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("while"),
              [sym("u<"), sym("p"), sym("e")],
              [
                sym("let"),
                [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                [sym("store"), sym("i64"), sym("pp"), 0n, 0n],
                [sym("store"), sym("i64"), sym("pp"), 8n, 0n],
                [sym("store"), sym("i64"), sym("pp"), 16n, 0n],
                [sym("store"), sym("i64"), sym("pp"), 24n, 0n],
                [sym("store"), sym("i64"), sym("pp"), 32n, 0n],
                [sym("store"), sym("i64"), sym("pp"), 40n, 0n],
                [sym("store"), sym("i64"), sym("pp"), 48n, 0n],
                [sym("store"), sym("i64"), sym("pp"), 56n, 0n]
              ],
              [sym("set!"), sym("p"), [sym("+"), sym("p"), 64n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_fields",
      [[sym("obj"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
          [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
          [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
          [sym("fs"), sym("i64"), 0n],
          [sym("fe"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 8n],
          [sym("progn"), [sym("set!"), sym("fs"), 8n], [sym("set!"), sym("fe"), 24n]],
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
            [sym("progn"), [sym("set!"), sym("fs"), 8n], [sym("set!"), sym("fe"), 16n]],
            [
              sym("if"),
              [sym("=="), sym("sub"), 32n],
              [sym("progn"), [sym("set!"), sym("fs"), 32n], [sym("set!"), sym("fe"), sym("totb")]],
              [
                sym("if"),
                [sym("=="), sym("sub"), 104n],
                [
                  sym("progn"),
                  [sym("set!"), sym("fs"), 16n],
                  [
                    sym("set!"),
                    sym("fe"),
                    [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n], 3n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 168n],
                  [sym("progn"), [sym("set!"), sym("fs"), 16n], [sym("set!"), sym("fe"), 24n]],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [sym("progn"), [sym("set!"), sym("fs"), 16n], [sym("set!"), sym("fe"), sym("totb")]]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("if"), [sym("u>"), sym("fe"), sym("totb")], [sym("set!"), sym("fe"), sym("totb")]],
        [sym("ret"), sym("fs"), sym("fe")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_blk_cls",
      [[sym("bytes"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("bytes"), 65536n], [sym("ret"), 0n]],
      [sym("if"), [sym("=="), sym("bytes"), 262144n], [sym("ret"), 1n]],
      [sym("if"), [sym("=="), sym("bytes"), 1048576n], [sym("ret"), 2n]],
      [sym("if"), [sym("=="), sym("bytes"), 4194304n], [sym("ret"), 3n]],
      [sym("if"), [sym("=="), sym("bytes"), 16777216n], [sym("ret"), 4n]],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_blk_get",
      [[sym("bytes"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cls"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_cls", sym("bytes")]]],
        [sym("if"), [sym("<"), sym("cls"), 0n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_xf_blk_lock"]],
            [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
            [sym("off"), sym("i64"), [sym("shl"), sym("cls"), 3n]],
            [
              sym("hd_a"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], sym("off")]]
            ],
            [
              sym("cnt_a"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], sym("off")]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n], 0n],
            [sym("call-void"), "rt_spin_lock", sym("lk")]
          ],
          [
            sym("let"),
            [[sym("b"), sym("i64"), [sym("load"), sym("i64"), sym("hd_a"), 0n]]],
            [
              sym("if"),
              [sym("!="), sym("b"), 0n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  sym("hd_a"),
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("cnt_a"),
                  0n,
                  [sym("-"), [sym("load"), sym("i64"), sym("cnt_a"), 0n], 1n]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
            [sym("ret"), sym("b")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_blk_release",
      [[sym("m"), sym("i64")], [sym("bytes"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cls"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_cls", sym("bytes")]]],
        [
          sym("if"),
          [sym(">="), sym("cls"), 0n],
          [
            sym("let*"),
            [
              [
                sym("cap"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("cls"), 0n],
                  32n,
                  [sym("if"), [sym("=="), sym("cls"), 3n], 8n, [sym("if"), [sym("=="), sym("cls"), 4n], 4n, 16n]]
                ]
              ],
              [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_xf_blk_lock"]],
              [sym("lkp"), sym("ptr"), [sym("i64->ptr"), sym("lk")]],
              [sym("off"), sym("i64"), [sym("shl"), sym("cls"), 3n]],
              [
                sym("hd_a"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], sym("off")]]
              ],
              [
                sym("cnt_a"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], sym("off")]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("xchg"), sym("i64"), sym("lkp"), 0n, 1n], 0n],
              [sym("call-void"), "rt_spin_lock", sym("lk")]
            ],
            [
              sym("let"),
              [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("cnt_a"), 0n]]],
              [
                sym("if"),
                [sym("<"), sym("cnt"), sym("cap")],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("m")],
                    0n,
                    [sym("load"), sym("i64"), sym("hd_a"), 0n]
                  ],
                  [sym("store"), sym("i64"), sym("hd_a"), 0n, sym("m")],
                  [sym("store"), sym("i64"), sym("cnt_a"), 0n, [sym("+"), sym("cnt"), 1n]],
                  [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n],
                  [sym("ret")]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lkp"), 0n, 0n]
          ]
        ]
      ],
      [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_reserve",
      [[sym("st"), sym("i64")], [sym("need"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16n]],
          [sym("total"), sym("i64"), [sym("+"), sym("used"), sym("need")]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 8n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("u<"), sym("total"), sym("used")], [sym("u>"), sym("total"), 536870912n]],
          [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 3n], [sym("ret"), 0n]]
        ],
        [sym("if"), [sym("u<="), [sym("+"), sym("total"), 48n], sym("cap")], [sym("ret"), 1n]],
        [
          sym("let*"),
          [
            [sym("ncap0"), sym("i64"), [sym("and"), [sym("+"), sym("total"), 4143n], -4096n]],
            [
              sym("grown"),
              sym("i64"),
              [
                sym("if"),
                [sym("u<"), sym("cap"), 16777216n],
                [sym("shl"), sym("cap"), 2n],
                [sym("shl"), sym("cap"), 1n]
              ]
            ],
            [sym("ncap1"), sym("i64"), [sym("if"), [sym("u>"), sym("grown"), 65536n], sym("grown"), 65536n]],
            [
              sym("ncap2"),
              sym("i64"),
              [sym("if"), [sym("u>"), sym("ncap1"), 536875008n], 536875008n, sym("ncap1")]
            ],
            [
              sym("ncap"),
              sym("i64"),
              [sym("if"), [sym("u>"), sym("ncap2"), sym("ncap0")], sym("ncap2"), sym("ncap0")]
            ]
          ],
          [
            sym("if"),
            [sym("u<="), sym("ncap"), 16777216n],
            [
              sym("if"),
              [sym("u<="), sym("ncap"), 65536n],
              [sym("set!"), sym("ncap"), 65536n],
              [
                sym("if"),
                [sym("u<="), sym("ncap"), 262144n],
                [sym("set!"), sym("ncap"), 262144n],
                [
                  sym("if"),
                  [sym("u<="), sym("ncap"), 1048576n],
                  [sym("set!"), sym("ncap"), 1048576n],
                  [
                    sym("if"),
                    [sym("u<="), sym("ncap"), 4194304n],
                    [sym("set!"), sym("ncap"), 4194304n],
                    [sym("set!"), sym("ncap"), 16777216n]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("nb0"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_get", sym("ncap")]],
              [
                sym("nb"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("nb0"), 0n],
                  sym("nb0"),
                  [sym("sys"), sym("mmap"), 0n, sym("ncap"), 3n, 34n, -1n, 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("nb"), 0n], [sym("u>"), sym("nb"), -4096n]],
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 2n], [sym("ret"), 0n]]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), sym("nb")],
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n]],
              [sym("+"), sym("used"), 48n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56n], 0n],
              [
                sym("call-void"),
                "rt_w2p_xf_blk_release",
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n],
                sym("cap")
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n, sym("nb")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 8n, sym("ncap")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 56n, 1n],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_htgrow",
      [[sym("st"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
          [sym("ht"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 24n]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 32n]],
          [
            sym("old_vals"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("cap"), 3n]]]
          ],
          [sym("old_keys"), sym("ptr"), [sym("i64->ptr"), sym("ht")]],
          [sym("ncap"), sym("i64"), 0n],
          [sym("nt"), sym("i64"), 0n],
          [sym("nt_mmap"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("cap"), 32n],
          [
            sym("progn"),
            [sym("set!"), sym("ncap"), 512n],
            [sym("set!"), sym("nt"), [sym("load"), sym("i64"), sym("stp"), 104n]],
            [sym("call-void"), "rt_w2p_zero_qwords", sym("nt"), 4096n]
          ],
          [
            sym("let*"),
            [
              [
                sym("ncap0"),
                sym("i64"),
                [sym("if"), [sym("u>"), [sym("shl"), sym("cap"), 2n], 4096n], [sym("shl"), sym("cap"), 2n], 4096n]
              ],
              [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap0"), 4n]],
              [sym("kbytes"), sym("i64"), [sym("shl"), sym("ncap0"), 3n]],
              [sym("nt0"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_get", sym("nbytes")]],
              [
                sym("nt1"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("nt0"), 0n],
                  sym("nt0"),
                  [sym("sys"), sym("mmap"), 0n, sym("nbytes"), 3n, 34n, -1n, 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("nt1"), 0n], [sym("u>"), sym("nt1"), -4096n]],
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 2n], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("nt0"), 0n],
              [sym("call-void"), "rt_w2p_zero_qwords", sym("nt1"), sym("kbytes")],
              [
                sym("let"),
                [[sym("poff"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("u<"), sym("poff"), sym("kbytes")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("nt1"), sym("poff")]], 0n, 0n],
                  [sym("set!"), sym("poff"), [sym("+"), sym("poff"), 4096n]]
                ]
              ]
            ],
            [sym("set!"), sym("ncap"), sym("ncap0")],
            [sym("set!"), sym("nt"), sym("nt1")],
            [sym("set!"), sym("nt_mmap"), 1n]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("mask"), sym("i64"), [sym("-"), sym("ncap"), 1n]],
            [sym("new_keys"), sym("ptr"), [sym("i64->ptr"), sym("nt")]],
            [
              sym("new_vals"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), sym("nt"), [sym("shl"), sym("ncap"), 3n]]]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cap")],
            [
              sym("let"),
              [[sym("k"), sym("i64"), [sym("loadx"), sym("i64"), sym("old_keys"), sym("i"), 8n, 0n]]],
              [
                sym("if"),
                [sym("!="), sym("k"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("j"),
                      sym("i64"),
                      [
                        sym("and"),
                        [sym("shr"), [sym("*"), [sym("shr"), sym("k"), 3n], -7046029254386353131n], 32n],
                        sym("mask")
                      ]
                    ]
                  ],
                  [
                    sym("while"),
                    [sym("!="), [sym("loadx"), sym("i64"), sym("new_keys"), sym("j"), 8n, 0n], 0n],
                    [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")]]
                  ],
                  [sym("storex"), sym("i64"), sym("new_keys"), sym("j"), 8n, 0n, sym("k")],
                  [
                    sym("storex"),
                    sym("i64"),
                    sym("new_vals"),
                    sym("j"),
                    8n,
                    0n,
                    [sym("loadx"), sym("i64"), sym("old_vals"), sym("i"), 8n, 0n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 64n], 0n],
          [sym("call-void"), "rt_w2p_xf_blk_release", sym("ht"), [sym("shl"), sym("cap"), 4n]]
        ],
        [
          sym("let"),
          [[sym("stp2"), sym("ptr"), [sym("i64->ptr"), sym("st")]]],
          [sym("store"), sym("i64"), sym("stp2"), 24n, sym("nt")],
          [sym("store"), sym("i64"), sym("stp2"), 32n, sym("ncap")],
          [sym("store"), sym("i64"), sym("stp2"), 64n, sym("nt_mmap")],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_addref",
      [[sym("st"), sym("i64")], [sym("r"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 88n]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 80n]]
        ],
        [
          sym("if"),
          [sym(">="), sym("n"), sym("cap")],
          [
            sym("let*"),
            [
              [
                sym("ncap"),
                sym("i64"),
                [sym("if"), [sym("u>"), [sym("shl"), sym("cap"), 1n], 512n], [sym("shl"), sym("cap"), 1n], 512n]
              ],
              [
                sym("nr"),
                sym("i64"),
                [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("ncap"), 3n], 3n, 34n, -1n, 0n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("nr"), 0n], [sym("u>"), sym("nr"), -4096n]],
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 2n], [sym("ret"), 0n]]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), sym("nr")],
              [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72n]],
              [sym("shl"), sym("n"), 3n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 96n], 0n],
              [
                sym("sys-void"),
                sym("munmap"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72n],
                [sym("shl"), sym("cap"), 3n]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 72n, sym("nr")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 80n, sym("ncap")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 96n, 1n]
          ]
        ],
        [
          sym("storex"),
          sym("i64"),
          [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72n]],
          sym("n"),
          8n,
          0n,
          sym("r")
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 88n, [sym("+"), sym("n"), 1n]],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_release_refs",
      [[sym("refs"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let*"),
            [
              [sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("refs")], sym("i"), 8n, 0n]],
              [sym("k"), sym("i64"), [sym("and"), sym("e"), 7n]],
              [sym("p"), sym("i64"), [sym("-"), sym("e"), sym("k")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("k"), 1n],
              [
                sym("if"),
                [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, -1n], 1n],
                [
                  sym("sys-void"),
                  sym("munmap"),
                  sym("p"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]
                ]
              ],
              [sym("if"), [sym("=="), sym("k"), 2n], [sym("call-void"), "rt_w2p_fut_release_blk", sym("p")]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_val_slow",
      [[sym("st"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 7n], [sym("=="), sym("tg"), 3n]],
          [sym("ret"), sym("w")]
        ],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("w"), sym("tg")]],
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
            [sym("is_sbin"), sym("b1"), [sym("and"), [sym("=="), sym("tg"), 2n], [sym("=="), sym("sub"), 144n]]]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 40n],
            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 1n], [sym("ret"), 0n]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("not"), sym("is_sbin")], [sym("!="), [sym("and"), sym("hdr"), 1799n], 0n]],
            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 4n], [sym("ret"), 0n]]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let*"),
              [
                [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
                [sym("ht"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 24n]],
                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 32n]],
                [sym("keys"), sym("ptr"), [sym("i64->ptr"), sym("ht")]],
                [sym("vals"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("cap"), 3n]]]],
                [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1n]],
                [
                  sym("j"),
                  sym("i64"),
                  [
                    sym("and"),
                    [sym("shr"), [sym("*"), [sym("shr"), sym("obj"), 3n], -7046029254386353131n], 32n],
                    sym("mask")
                  ]
                ],
                [sym("k"), sym("i64"), [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]]
              ],
              [
                sym("while"),
                [sym("and"), [sym("!="), sym("k"), 0n], [sym("!="), sym("k"), sym("obj")]],
                [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")]],
                [sym("set!"), sym("k"), [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("k"), sym("obj")],
                [sym("ret"), [sym("loadx"), sym("i64"), sym("vals"), sym("j"), 8n, 0n]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  sym("is_sbin"),
                  [
                    sym("u<="),
                    [sym("shl"), [sym("+"), [sym("load"), sym("i64"), sym("stp"), 40n], 1n], 1n],
                    sym("cap")
                  ]
                ],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [sym("call"), "rt_w2p_xf_addref", sym("st"), [sym("or"), [sym("-"), sym("obj"), 16n], 1n]],
                      0n
                    ],
                    [sym("ret"), 0n]
                  ],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16n]], 8n, 1n],
                  [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("obj")],
                  [sym("storex"), sym("i64"), sym("vals"), sym("j"), 8n, 0n, sym("w")],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("st")],
                    40n,
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 40n], 1n]
                  ],
                  [sym("ret"), sym("w")]
                ]
              ],
              [
                sym("if"),
                [
                  sym("u<="),
                  [sym("shl"), [sym("+"), [sym("load"), sym("i64"), sym("stp"), 40n], 1n], 1n],
                  sym("cap")
                ],
                [
                  sym("let"),
                  [[sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]],
                  [
                    sym("if"),
                    [sym("u<"), sym("totb"), 16n],
                    [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n, 4n], [sym("ret"), 0n]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w2p_xf_reserve", sym("st"), sym("totb")], 0n],
                    [sym("ret"), 0n]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("stp2"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
                      [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("stp2"), 16n]],
                      [sym("ref"), sym("i64"), [sym("or"), [sym("or"), sym("off"), sym("tg")], -9223372036854775808n]]
                    ],
                    [
                      sym("memcpy"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), [sym("+"), [sym("load"), sym("i64"), sym("stp2"), 0n], 48n], sym("off")]
                      ],
                      [sym("i64->ptr"), sym("obj")],
                      sym("totb")
                    ],
                    [sym("store"), sym("i64"), sym("stp2"), 16n, [sym("+"), sym("off"), sym("totb")]],
                    [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("obj")],
                    [sym("storex"), sym("i64"), sym("vals"), sym("j"), 8n, 0n, sym("ref")],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("stp2"),
                      40n,
                      [sym("+"), [sym("load"), sym("i64"), sym("stp2"), 40n], 1n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 176n],
                      [
                        sym("let"),
                        [[sym("pend"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]]],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym("!="), sym("pend"), 0n],
                            [sym("!="), sym("pend"), 1n],
                            [sym("!="), sym("pend"), 2n]
                          ],
                          [
                            sym("progn"),
                            [
                              sym("if"),
                              [sym("=="), [sym("call"), "rt_w2p_xf_addref", sym("st"), [sym("or"), sym("pend"), 2n]], 0n],
                              [sym("ret"), 0n]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64n]], 0n, 1n],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n]
                          ]
                        ]
                      ]
                    ],
                    [sym("ret"), sym("ref")]
                  ]
                ]
              ],
              [sym("if"), [sym("=="), [sym("call"), "rt_w2p_xf_htgrow", sym("st")], 0n], [sym("ret"), 0n]]
            ]
          ],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_val",
      [[sym("st"), sym("i64")], [sym("w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), [sym("and"), sym("w"), 7n], 0n],
          [sym("=="), [sym("and"), sym("w"), 3n], 3n]
        ],
        [sym("ret"), sym("w")]
      ],
      [
        sym("let*"),
        [
          [sym("obj"), sym("i64"), [sym("and"), sym("w"), -8n]],
          [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
          [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("sub"), 40n],
            [sym("=="), sym("sub"), 144n],
            [sym("=="), sym("sub"), 176n],
            [sym("!="), [sym("and"), sym("hdr"), 1799n], 0n]
          ],
          [sym("tailcall"), "rt_w2p_xf_val_slow", sym("st"), sym("w")]
        ],
        [
          sym("let*"),
          [
            [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
            [sym("keys"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("stp"), 24n]]],
            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 32n]],
            [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1n]],
            [
              sym("j"),
              sym("i64"),
              [
                sym("and"),
                [sym("shr"), [sym("*"), [sym("shr"), sym("obj"), 3n], -7046029254386353131n], 32n],
                sym("mask")
              ]
            ],
            [sym("k"), sym("i64"), [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]]
          ],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("k"), 0n], [sym("!="), sym("k"), sym("obj")]],
            [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")]],
            [sym("set!"), sym("k"), [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("k"), sym("obj")],
            [sym("ret"), [sym("loadx"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n]]
          ],
          [
            sym("let*"),
            [
              [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 40n]],
              [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
              [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 16n]],
              [sym("bcap"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 8n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>="), sym("cnt"), [sym("shr"), sym("cap"), 1n]],
                [sym("u<"), sym("totb"), 16n],
                [sym("u>"), sym("totb"), 64n],
                [sym("u>"), [sym("+"), [sym("+"), sym("used"), sym("totb")], 48n], sym("bcap")]
              ],
              [sym("tailcall"), "rt_w2p_xf_val_slow", sym("st"), sym("w")]
            ],
            [
              sym("let*"),
              [
                [
                  sym("dst"),
                  sym("ptr"),
                  [
                    sym("i64->ptr"),
                    [sym("+"), [sym("+"), [sym("load"), sym("i64"), sym("stp"), 0n], 48n], sym("used")]
                  ]
                ],
                [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                [
                  sym("ref"),
                  sym("i64"),
                  [sym("or"), [sym("or"), sym("used"), [sym("and"), sym("w"), 7n]], -9223372036854775808n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("totb"), 24n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
                  [sym("store"), sym("i64"), sym("dst"), 8n, [sym("load"), sym("i64"), sym("src"), 8n]],
                  [sym("store"), sym("i64"), sym("dst"), 16n, [sym("load"), sym("i64"), sym("src"), 16n]]
                ],
                [
                  sym("let"),
                  [[sym("off"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("u<"), sym("off"), sym("totb")],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("dst"),
                      sym("off"),
                      [sym("load"), sym("i64"), sym("src"), sym("off")]
                    ],
                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), sym("stp"), 16n, [sym("+"), sym("used"), sym("totb")]],
              [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("obj")],
              [sym("storex"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n, sym("ref")],
              [sym("store"), sym("i64"), sym("stp"), 40n, [sym("+"), sym("cnt"), 1n]],
              [sym("ret"), sym("ref")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_pack_loop",
      [[sym("st"), sym("i64")], [sym("scan_in"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
          [sym("buf_base"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), sym("stp"), 0n], 48n]],
          [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 16n]],
          [sym("keys"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("stp"), 24n]]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 32n]],
          [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("stp"), 40n]],
          [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1n]],
          [sym("scan"), sym("i64"), sym("scan_in")]
        ],
        [
          sym("while"),
          [sym("u<"), sym("scan"), sym("used")],
          [
            sym("let*"),
            [
              [sym("obj_p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("buf_base"), sym("scan")]]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("obj_p"), 0n]],
              [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
              [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
              [sym("fs"), sym("i64"), 0n],
              [sym("fe"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 8n],
              [sym("progn"), [sym("set!"), sym("fs"), 8n], [sym("set!"), sym("fe"), 24n]],
              [
                sym("if"),
                [sym("=="), sym("sub"), 16n],
                [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 104n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("fs"), 16n],
                    [
                      sym("set!"),
                      sym("fe"),
                      [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), sym("obj_p"), 8n], 3n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [sym("progn"), [sym("set!"), sym("fs"), 16n], [sym("set!"), sym("fe"), sym("totb")]],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 168n],
                      [sym("progn"), [sym("set!"), sym("fs"), 16n], [sym("set!"), sym("fe"), 24n]],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 32n],
                        [sym("progn"), [sym("set!"), sym("fs"), 32n], [sym("set!"), sym("fe"), sym("totb")]],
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
                          [sym("progn"), [sym("set!"), sym("fs"), 8n], [sym("set!"), sym("fe"), 16n]],
                          [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("u>"), sym("fe"), sym("totb")], [sym("set!"), sym("fe"), sym("totb")]],
            [
              sym("let"),
              [[sym("f"), sym("i64"), sym("fs")]],
              [
                sym("while"),
                [sym("u<"), sym("f"), sym("fe")],
                [
                  sym("let"),
                  [[sym("fw"), sym("i64"), [sym("load"), sym("i64"), sym("obj_p"), sym("f")]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym(">"), sym("fw"), 0n],
                      [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
                      [sym("!="), [sym("and"), sym("fw"), 3n], 3n]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("cobj"), sym("i64"), [sym("and"), sym("fw"), -8n]],
                        [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cobj")], 0n]],
                        [sym("csub"), sym("i64"), [sym("and"), sym("chdr"), 248n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("=="), sym("csub"), 40n],
                          [sym("=="), sym("csub"), 144n],
                          [sym("=="), sym("csub"), 176n],
                          [sym("!="), [sym("and"), sym("chdr"), 1799n], 0n]
                        ],
                        [
                          sym("progn"),
                          [sym("store"), sym("i64"), sym("stp"), 16n, sym("used")],
                          [sym("store"), sym("i64"), sym("stp"), 40n, sym("cnt")],
                          [sym("ret"), sym("scan")]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("j"),
                            sym("i64"),
                            [
                              sym("and"),
                              [sym("shr"), [sym("*"), [sym("shr"), sym("cobj"), 3n], -7046029254386353131n], 32n],
                              sym("mask")
                            ]
                          ],
                          [sym("k"), sym("i64"), 0n]
                        ],
                        [sym("set!"), sym("k"), [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]],
                        [
                          sym("while"),
                          [sym("and"), [sym("!="), sym("k"), 0n], [sym("!="), sym("k"), sym("cobj")]],
                          [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1n], sym("mask")]],
                          [sym("set!"), sym("k"), [sym("loadx"), sym("i64"), sym("keys"), sym("j"), 8n, 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("k"), sym("cobj")],
                          [
                            sym("store"),
                            sym("i64"),
                            sym("obj_p"),
                            sym("f"),
                            [sym("loadx"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n]
                          ],
                          [
                            sym("let"),
                            [[sym("ctotb"), sym("i64"), [sym("shr"), sym("chdr"), 8n]]],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u>="), sym("cnt"), [sym("shr"), sym("cap"), 1n]],
                                [sym("u<"), sym("ctotb"), 16n],
                                [sym("u>"), sym("ctotb"), 64n],
                                [
                                  sym("u>"),
                                  [sym("+"), [sym("+"), sym("used"), sym("ctotb")], 48n],
                                  [sym("load"), sym("i64"), sym("stp"), 8n]
                                ]
                              ],
                              [
                                sym("progn"),
                                [sym("store"), sym("i64"), sym("stp"), 16n, sym("used")],
                                [sym("store"), sym("i64"), sym("stp"), 40n, sym("cnt")],
                                [sym("ret"), sym("scan")]
                              ]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("buf_base"), sym("used")]]],
                                [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("cobj")]],
                                [
                                  sym("ref"),
                                  sym("i64"),
                                  [sym("or"), [sym("or"), sym("used"), [sym("and"), sym("fw"), 7n]], -9223372036854775808n]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("ctotb"), 24n],
                                [
                                  sym("progn"),
                                  [sym("store"), sym("i64"), sym("dst"), 0n, [sym("load"), sym("i64"), sym("src"), 0n]],
                                  [sym("store"), sym("i64"), sym("dst"), 8n, [sym("load"), sym("i64"), sym("src"), 8n]],
                                  [sym("store"), sym("i64"), sym("dst"), 16n, [sym("load"), sym("i64"), sym("src"), 16n]]
                                ],
                                [
                                  sym("let"),
                                  [[sym("off"), sym("i64"), 0n]],
                                  [
                                    sym("while"),
                                    [sym("u<"), sym("off"), sym("ctotb")],
                                    [
                                      sym("store"),
                                      sym("i64"),
                                      sym("dst"),
                                      sym("off"),
                                      [sym("load"), sym("i64"), sym("src"), sym("off")]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), 8n]]
                                  ]
                                ]
                              ],
                              [sym("storex"), sym("i64"), sym("keys"), sym("j"), 8n, 0n, sym("cobj")],
                              [sym("storex"), sym("i64"), sym("keys"), [sym("+"), sym("j"), sym("cap")], 8n, 0n, sym("ref")],
                              [sym("store"), sym("i64"), sym("obj_p"), sym("f"), sym("ref")],
                              [sym("set!"), sym("used"), [sym("+"), sym("used"), sym("ctotb")]],
                              [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("f"), [sym("+"), sym("f"), 8n]]
              ]
            ],
            [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
          ]
        ],
        [sym("store"), sym("i64"), sym("stp"), 16n, sym("used")],
        [sym("store"), sym("i64"), sym("stp"), 40n, sym("cnt")],
        [sym("ret"), sym("scan")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_smsg_alloc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("sc"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("sc"), 0n], [sym("tailcall"), "rt_w2p_msg_alloc", 232n]],
        [
          sym("let*"),
          [
            [sym("slk"), sym("i64"), [sym("+"), sym("sc"), 2128n]],
            [sym("slkp"), sym("ptr"), [sym("i64->ptr"), sym("slk")]],
            [sym("shd_a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136n]]],
            [sym("stot_a"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2144n]]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n], 0n],
            [sym("call-void"), "rt_spin_lock", sym("slk")]
          ],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("shd_a"), 0n]]],
            [
              sym("if"),
              [sym("!="), sym("n"), 0n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  sym("shd_a"),
                  0n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n]
                ],
                [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8n, 256n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 16n, 0n],
                [sym("ret"), sym("n")]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("tot"), sym("i64"), [sym("load"), sym("i64"), sym("stot_a"), 0n]]],
            [
              sym("if"),
              [sym(">="), sym("tot"), 4096n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
                [sym("tailcall"), "rt_w2p_msg_alloc", 232n]
              ]
            ],
            [sym("store"), sym("i64"), sym("stot_a"), 0n, [sym("+"), sym("tot"), 64n]],
            [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n]
          ],
          [
            sym("let"),
            [[sym("bm"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 16384n, 3n, 34n, -1n, 0n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("bm"), 0n], [sym("u>"), sym("bm"), -4096n]],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n], 0n],
                  [sym("call-void"), "rt_spin_lock", sym("slk")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("stot_a"),
                  0n,
                  [sym("-"), [sym("load"), sym("i64"), sym("stot_a"), 0n], 64n]
                ],
                [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("let"),
              [[sym("k"), sym("i64"), 1n]],
              [
                sym("while"),
                [sym("<"), sym("k"), 63n],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("bm"), [sym("shl"), sym("k"), 8n]]],
                  0n,
                  [sym("+"), sym("bm"), [sym("shl"), [sym("+"), sym("k"), 1n], 8n]]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("xchg"), sym("i64"), sym("slkp"), 0n, 1n], 0n],
              [sym("call-void"), "rt_spin_lock", sym("slk")]
            ],
            [
              sym("let"),
              [
                [
                  sym("ci"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("<"), sym("ci"), 64n],
                [
                  sym("progn"),
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("sc"), 2160n], [sym("shl"), sym("ci"), 3n]]],
                    0n,
                    sym("bm")
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]],
                    0n,
                    [sym("+"), sym("ci"), 1n]
                  ]
                ]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("bm"), 16128n]],
              0n,
              [sym("load"), sym("i64"), sym("shd_a"), 0n]
            ],
            [sym("store"), sym("i64"), sym("shd_a"), 0n, [sym("+"), sym("bm"), 256n]],
            [sym("store-rel"), sym("i64"), sym("slkp"), 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bm")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bm")], 8n, 256n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bm")], 16n, 0n],
            [sym("ret"), sym("bm")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_pack_opt",
      [[sym("v"), sym("val")], [sym("allow_small"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("vtg"), sym("i64"), [sym("and"), sym("vw"), 7n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("vtg"), 0n], [sym("=="), [sym("and"), sym("vtg"), 3n], 3n]],
          [
            sym("let"),
            [
              [
                sym("msg0"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("allow_small"), 0n],
                  [sym("call"), "rt_w2p_smsg_alloc"],
                  [sym("call"), "rt_w2p_msg_alloc", 24n]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("msg0"), 0n], [sym("ret"), 0n, 2n]],
            [
              sym("let"),
              [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg0")]]],
              [sym("store"), sym("i64"), sym("mp"), 16n, 24n],
              [sym("store"), sym("i64"), sym("mp"), 24n, sym("vw")],
              [sym("store"), sym("i64"), sym("mp"), 32n, 0n],
              [sym("store"), sym("i64"), sym("mp"), 40n, 0n],
              [sym("ret"), sym("msg0"), 0n]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("vobj"), sym("i64"), [sym("-"), sym("vw"), sym("vtg")]],
            [sym("vhdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 0n]],
            [sym("vsub"), sym("i64"), [sym("and"), sym("vhdr"), 248n]],
            [sym("vtotb"), sym("i64"), [sym("shr"), sym("vhdr"), 8n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("and"), sym("vhdr"), 1799n], 0n],
              [sym("u>="), sym("vtotb"), 16n],
              [sym("u<="), sym("vtotb"), 4048n],
              [
                sym("or"),
                [sym("=="), sym("vsub"), 16n],
                [sym("=="), sym("vsub"), 72n],
                [sym("=="), sym("vsub"), 216n],
                [sym("=="), sym("vsub"), 48n],
                [sym("=="), sym("vsub"), 56n],
                [sym("=="), sym("vsub"), 88n],
                [sym("=="), sym("vsub"), 136n],
                [sym("=="), sym("vsub"), 184n],
                [sym("=="), sym("vsub"), 248n]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("msg1"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("allow_small"), 0n], [sym("u<="), sym("vtotb"), 208n]],
                    [sym("call"), "rt_w2p_smsg_alloc"],
                    [sym("call"), "rt_w2p_msg_alloc", [sym("+"), 24n, sym("vtotb")]]
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("msg1"), 0n], [sym("ret"), 0n, 2n]],
              [
                sym("let"),
                [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg1")]]],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("msg1"), 48n]],
                  [sym("i64->ptr"), sym("vobj")],
                  sym("vtotb")
                ],
                [sym("store"), sym("i64"), sym("mp"), 16n, [sym("+"), 24n, sym("vtotb")]],
                [sym("store"), sym("i64"), sym("mp"), 24n, [sym("or"), sym("vtg"), -9223372036854775808n]],
                [sym("store"), sym("i64"), sym("mp"), 32n, sym("vtotb")],
                [sym("store"), sym("i64"), sym("mp"), 40n, 0n],
                [sym("ret"), sym("msg1"), 0n]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("vtg"), 5n],
              [sym("=="), sym("vsub"), 104n],
              [sym("=="), [sym("and"), sym("vhdr"), 1799n], 0n],
              [sym("u>="), sym("vtotb"), 16n],
              [sym("u<="), sym("vtotb"), 4048n]
            ],
            [
              sym("let*"),
              [
                [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], 8n]],
                [sym("fe"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("vlen"), 3n]]]
              ],
              [
                sym("if"),
                [sym("u<="), sym("fe"), sym("vtotb")],
                [
                  sym("let"),
                  [[sym("f"), sym("i64"), 16n], [sym("all_imm"), sym("i64"), 1n]],
                  [
                    sym("while"),
                    [sym("u<"), sym("f"), sym("fe")],
                    [
                      sym("let"),
                      [[sym("el"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("vobj")], sym("f")]]],
                      [
                        sym("if"),
                        [
                          sym("not"),
                          [
                            sym("or"),
                            [sym("=="), [sym("and"), sym("el"), 7n], 0n],
                            [sym("and"), [sym(">="), sym("el"), 0n], [sym("=="), [sym("and"), sym("el"), 3n], 3n]]
                          ]
                        ],
                        [sym("progn"), [sym("set!"), sym("all_imm"), 0n], [sym("break")]]
                      ]
                    ],
                    [sym("set!"), sym("f"), [sym("+"), sym("f"), 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("all_imm"), 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("msg2"),
                          sym("i64"),
                          [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("allow_small"), 0n], [sym("u<="), sym("vtotb"), 208n]],
                            [sym("call"), "rt_w2p_smsg_alloc"],
                            [sym("call"), "rt_w2p_msg_alloc", [sym("+"), 24n, sym("vtotb")]]
                          ]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("msg2"), 0n], [sym("ret"), 0n, 2n]],
                      [
                        sym("let"),
                        [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg2")]]],
                        [
                          sym("memcpy"),
                          [sym("i64->ptr"), [sym("+"), sym("msg2"), 48n]],
                          [sym("i64->ptr"), sym("vobj")],
                          sym("vtotb")
                        ],
                        [sym("store"), sym("i64"), sym("mp"), 16n, [sym("+"), 24n, sym("vtotb")]],
                        [sym("store"), sym("i64"), sym("mp"), 24n, [sym("or"), sym("vtg"), -9223372036854775808n]],
                        [sym("store"), sym("i64"), sym("mp"), 32n, sym("vtotb")],
                        [sym("store"), sym("i64"), sym("mp"), 40n, 0n],
                        [sym("ret"), sym("msg2"), 0n]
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
        sym("let*"),
        [
          [sym("st"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 112n]]],
          [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("sht0"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
          [sym("sht1"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8192n]]],
          [sym("sref"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 256n]]],
          [sym("stp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
          [sym("root"), sym("i64"), 0n],
          [sym("scan"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), sym("stp"), 0n, sym("sbuf")],
        [sym("store"), sym("i64"), sym("stp"), 8n, 4096n],
        [sym("store"), sym("i64"), sym("stp"), 16n, 0n],
        [sym("store"), sym("i64"), sym("stp"), 24n, sym("sht0")],
        [sym("store"), sym("i64"), sym("stp"), 32n, 32n],
        [sym("store"), sym("i64"), sym("stp"), 40n, 0n],
        [sym("store"), sym("i64"), sym("stp"), 48n, 0n],
        [sym("store"), sym("i64"), sym("stp"), 56n, 0n],
        [sym("store"), sym("i64"), sym("stp"), 64n, 0n],
        [sym("store"), sym("i64"), sym("stp"), 72n, sym("sref")],
        [sym("store"), sym("i64"), sym("stp"), 80n, 32n],
        [sym("store"), sym("i64"), sym("stp"), 88n, 0n],
        [sym("store"), sym("i64"), sym("stp"), 96n, 0n],
        [sym("store"), sym("i64"), sym("stp"), 104n, sym("sht1")],
        [sym("call-void"), "rt_w2p_zero_qwords", sym("sht0"), 256n],
        [sym("set!"), sym("root"), [sym("call"), "rt_w2p_xf_val", sym("st"), [sym("val->i64"), sym("v")]]],
        [
          sym("while"),
          [
            sym("and"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n], 0n],
            [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16n]]
          ],
          [sym("set!"), sym("scan"), [sym("call"), "rt_w2p_xf_pack_loop", sym("st"), sym("scan")]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n], 0n],
              [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16n]]
            ],
            [
              sym("let*"),
              [
                [
                  sym("obj_p"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n],
                    sym("scan")
                  ]
                ],
                [
                  sym("totb"),
                  sym("i64"),
                  [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj_p")], 0n], 8n]
                ]
              ],
              [
                sym("let-mv"),
                [[sym("fs"), sym("i64")], [sym("fe"), sym("i64")]],
                [sym("call"), "rt_w2p_xf_fields", sym("obj_p")],
                [
                  sym("let"),
                  [[sym("f"), sym("i64"), sym("fs")]],
                  [
                    sym("while"),
                    [
                      sym("and"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n], 0n],
                      [sym("u<"), sym("f"), sym("fe")]
                    ],
                    [
                      sym("let*"),
                      [
                        [
                          sym("fa"),
                          sym("i64"),
                          [
                            sym("+"),
                            [
                              sym("+"),
                              [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n],
                              sym("scan")
                            ],
                            sym("f")
                          ]
                        ],
                        [sym("fw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fa")], 0n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [sym(">"), sym("fw"), 0n],
                          [sym("!="), [sym("and"), sym("fw"), 7n], 0n],
                          [sym("!="), [sym("and"), sym("fw"), 3n], 3n]
                        ],
                        [
                          sym("let"),
                          [[sym("nw"), sym("i64"), [sym("call"), "rt_w2p_xf_val", sym("st"), sym("fw")]]],
                          [
                            sym("store"),
                            sym("i64"),
                            [
                              sym("i64->ptr"),
                              [
                                sym("+"),
                                [
                                  sym("+"),
                                  [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n],
                                  sym("scan")
                                ],
                                sym("f")
                              ]
                            ],
                            0n,
                            sym("nw")
                          ]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("f"), [sym("+"), sym("f"), 8n]]
                  ]
                ]
              ],
              [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n], 0n],
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56n], 0n]
          ],
          [
            sym("call"),
            "rt_w2p_xf_reserve",
            sym("st"),
            [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 88n], 3n]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("status"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48n]],
            [sym("used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16n]],
            [sym("nref"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 88n]],
            [sym("plen"), sym("i64"), [sym("+"), [sym("+"), 24n, sym("used")], [sym("shl"), sym("nref"), 3n]]],
            [sym("need"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119n], -4096n]],
            [sym("msg"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("status"), 0n],
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56n], 0n]
            ],
            [
              sym("let"),
              [[sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 8n]]],
              [sym("set!"), sym("msg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 56n, 0n],
              [
                sym("let"),
                [
                  [
                    sym("keep"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), [sym("arch-id")], 1n],
                      [sym("and"), [sym("+"), sym("need"), 16383n], -16384n],
                      sym("need")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("<"), [sym("call"), "rt_w2p_xf_blk_cls", sym("cap")], 0n],
                    [sym(">="), [sym("-"), sym("cap"), sym("keep")], 65536n]
                  ],
                  [
                    sym("progn"),
                    [
                      sym("sys-void"),
                      sym("munmap"),
                      [sym("+"), sym("msg"), sym("keep")],
                      [sym("-"), sym("cap"), sym("keep")]
                    ],
                    [sym("set!"), sym("cap"), sym("keep")]
                  ]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8n, sym("cap")]
            ],
            [
              sym("if"),
              [sym("=="), sym("status"), 0n],
              [
                sym("progn"),
                [
                  sym("set!"),
                  sym("msg"),
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("allow_small"), 0n], [sym("u<="), sym("plen"), 232n]],
                    [sym("call"), "rt_w2p_smsg_alloc"],
                    [sym("call"), "rt_w2p_msg_alloc", sym("plen")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("msg"), 0n],
                  [sym("set!"), sym("status"), 2n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym(">"), sym("need"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8n, sym("need")]
                      ]
                    ],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), [sym("+"), sym("msg"), 48n]],
                      [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n], 48n]],
                      sym("used")
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("status"), 0n],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("msg")],
                16n,
                [sym("if"), [sym(">"), sym("nref"), 0n], [sym("or"), sym("plen"), 288230376151711744n], sym("plen")]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 24n, sym("root")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32n, sym("used")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 40n, sym("nref")],
              [
                sym("if"),
                [sym(">"), sym("nref"), 0n],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), [sym("+"), sym("msg"), 48n], sym("used")]],
                  [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72n]],
                  [sym("shl"), sym("nref"), 3n]
                ]
              ]
            ],
            [
              sym("call-void"),
              "rt_w2p_xf_release_refs",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72n],
              sym("nref")
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56n], 0n],
            [
              sym("call-void"),
              "rt_w2p_xf_blk_release",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 64n], 0n],
            [
              sym("call-void"),
              "rt_w2p_xf_blk_release",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 24n],
              [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 32n], 4n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 96n], 0n],
            [
              sym("sys-void"),
              sym("munmap"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72n],
              [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 80n], 3n]
            ]
          ],
          [sym("ret"), sym("msg"), sym("status")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_pack",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w2p_xfer_pack_opt", sym("v"), 0n]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_fail_msg",
      [[sym("status"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("status"), 3n], [sym("ret"), [sym("data"), "rt_d_w2p_msg_xfer_big"]]],
      [sym("if"), [sym("=="), sym("status"), 1n], [sym("ret"), [sym("data"), "rt_d_w2p_msg_xfer_cell"]]],
      [sym("ret"), [sym("data"), "rt_d_w2p_msg_xfer_bad"]]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_raise",
      [[sym("status"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("if"), [sym("=="), sym("status"), 2n], [sym("call-void"), "rt_gc_oom"]],
      [
        sym("let"),
        [[sym("m"), sym("val"), [sym("call"), "rt_w2p_xfer_fail_msg", sym("status")]]],
        [sym("tailcall"), "rt_fatal_str", sym("m")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xf_reloc_range",
      [[sym("dst"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("p"), sym("i64"), sym("dst")],
          [sym("end"), sym("i64"), [sym("+"), sym("dst"), sym("n")]],
          [sym("bias"), sym("i64"), [sym("xor"), sym("dst"), -9223372036854775808n]],
          [sym("has_fut"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("u<"), sym("p"), sym("end")],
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
                sym("let"),
                [
                  [sym("w0"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]],
                  [sym("w1"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("<"), sym("w0"), 0n], [sym("!="), [sym("and"), sym("w0"), 7n], 0n]],
                  [sym("store"), sym("i64"), sym("pp"), 8n, [sym("+"), sym("w0"), sym("bias")]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("<"), sym("w1"), 0n], [sym("!="), [sym("and"), sym("w1"), 7n], 0n]],
                  [sym("store"), sym("i64"), sym("pp"), 16n, [sym("+"), sym("w1"), sym("bias")]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("sub"), 16n],
                [
                  sym("if"),
                  [sym("=="), sym("sub"), 104n],
                  [
                    sym("let*"),
                    [
                      [
                        sym("fe0"),
                        sym("i64"),
                        [sym("+"), 16n, [sym("shl"), [sym("load"), sym("i64"), sym("pp"), 8n], 3n]]
                      ],
                      [sym("fe"), sym("i64"), [sym("if"), [sym("u>"), sym("fe0"), sym("totb")], sym("totb"), sym("fe0")]],
                      [sym("f"), sym("i64"), 16n]
                    ],
                    [
                      sym("while"),
                      [sym("u<"), sym("f"), sym("fe")],
                      [
                        sym("let"),
                        [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), sym("f")]]],
                        [
                          sym("if"),
                          [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                          [sym("store"), sym("i64"), sym("pp"), sym("f"), [sym("+"), sym("w"), sym("bias")]]
                        ]
                      ],
                      [sym("set!"), sym("f"), [sym("+"), sym("f"), 8n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("sub"), 232n],
                    [
                      sym("let"),
                      [[sym("f"), sym("i64"), 16n]],
                      [
                        sym("while"),
                        [sym("u<"), sym("f"), sym("totb")],
                        [
                          sym("let"),
                          [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), sym("f")]]],
                          [
                            sym("if"),
                            [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                            [sym("store"), sym("i64"), sym("pp"), sym("f"), [sym("+"), sym("w"), sym("bias")]]
                          ]
                        ],
                        [sym("set!"), sym("f"), [sym("+"), sym("f"), 8n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 168n],
                      [
                        sym("let"),
                        [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]]],
                        [
                          sym("if"),
                          [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                          [sym("store"), sym("i64"), sym("pp"), 16n, [sym("+"), sym("w"), sym("bias")]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 32n],
                        [
                          sym("let"),
                          [[sym("f"), sym("i64"), 32n]],
                          [
                            sym("while"),
                            [sym("u<"), sym("f"), sym("totb")],
                            [
                              sym("let"),
                              [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), sym("f")]]],
                              [
                                sym("if"),
                                [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                                [sym("store"), sym("i64"), sym("pp"), sym("f"), [sym("+"), sym("w"), sym("bias")]]
                              ]
                            ],
                            [sym("set!"), sym("f"), [sym("+"), sym("f"), 8n]]
                          ]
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
                            [
                              sym("let"),
                              [[sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]]],
                              [
                                sym("if"),
                                [sym("and"), [sym("<"), sym("w"), 0n], [sym("!="), [sym("and"), sym("w"), 7n], 0n]],
                                [sym("store"), sym("i64"), sym("pp"), 8n, [sym("+"), sym("w"), sym("bias")]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("sub"), 176n],
                              [
                                sym("let"),
                                [[sym("pend"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]]],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("!="), sym("pend"), 0n],
                                    [sym("!="), sym("pend"), 1n],
                                    [sym("!="), sym("pend"), 2n]
                                  ],
                                  [sym("set!"), sym("has_fut"), 1n]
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
            [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("totb")]]
          ]
        ],
        [sym("ret"), sym("has_fut")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_xfer_unpack",
      [[sym("msg"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), sym("msg"), 0n],
        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
          [sym("root"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 24n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 32n]],
          [sym("nref"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 40n]],
          [
            sym("dst"),
            sym("i64"),
            [sym("if"), [sym("=="), sym("n"), 0n], 0n, [sym("call"), "rt_alloc", sym("n")]]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("nref")],
          [
            sym("let"),
            [
              [
                sym("e"),
                sym("i64"),
                [
                  sym("loadx"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), [sym("+"), sym("msg"), 48n], sym("n")]],
                  sym("i"),
                  8n,
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("e"), 7n], 1n],
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w2p_sbin_register", [sym("-"), sym("e"), 1n]], 0n],
                [sym("call-void"), "rt_gc_oom"]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("i64->val"), sym("root")]]],
        [
          sym("memcpy"),
          [sym("i64->ptr"), sym("dst")],
          [sym("i64->ptr"), [sym("+"), sym("msg"), 48n]],
          sym("n")
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_w2p_xf_reloc_range", sym("dst"), sym("n")], 0n],
          [
            sym("let"),
            [[sym("p"), sym("i64"), sym("dst")], [sym("end"), sym("i64"), [sym("+"), sym("dst"), sym("n")]]],
            [
              sym("while"),
              [sym("u<"), sym("p"), sym("end")],
              [
                sym("let"),
                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]]],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), sym("hdr"), 248n], 176n],
                  [
                    sym("let"),
                    [[sym("pend"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16n]]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("pend"), 0n],
                        [sym("!="), sym("pend"), 1n],
                        [sym("!="), sym("pend"), 2n]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_w1s_fut_weak_reg", sym("p"), sym("pend"), 0n], 0n],
                        [sym("call-void"), "rt_gc_oom"],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56n]], 0n, 1n]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), [sym("shr"), sym("hdr"), 8n]]]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("<"), sym("root"), 0n], [sym("!="), [sym("and"), sym("root"), 7n], 0n]],
          [
            sym("ret"),
            [sym("i64->val"), [sym("+"), sym("root"), [sym("xor"), sym("dst"), -9223372036854775808n]]]
          ]
        ],
        [sym("ret"), [sym("i64->val"), sym("root")]]
      ]
    ]
  ];
}

/**
 * Alien-S let* bindings for t = w & 0x7f.. and out = the i64 variable w with every ASCII A-Z byte lane folded to
 * a-z: the lane test ((t + 0x3f..) ^ (t + 0x25..)) & ~(w | 0x7f..) is branch-free and exact for all 256 byte
 * values (lanes >= 0x80 never fold), matching rt_w2p_copy_lower and rt_d_w2p_lc256.
 */
export function xaAirRtW2pLcBinds(w: unknown, tv: unknown, out: unknown): unknown {
  return [
    [tv, sym("i64"), [sym("and"), w, 9187201950435737471n]],
    [
      out,
      sym("i64"),
      [
        sym("or"),
        w,
        [
          sym("shr"),
          [
            sym("and"),
            [sym("xor"), [sym("+"), tv, 4557430888798830399n], [sym("+"), tv, 2676586395008836901n]],
            [sym("xor"), [sym("or"), w, 9187201950435737471n], -1n]
          ],
          2n
        ]
      ]
    ]
  ];
}

/**
 * Alien-S let* bindings of the 2..4-byte class word lw: without fold, raw little-endian bytes (using a masked i32
 * load for k=3 when str-safe guarantees an Alien string with NUL terminator); with fold, SWAR-lowercased in place.
 */
export function xaAirRtW2pClsBinds(fold: unknown, strSafe: unknown, k: unknown): unknown {
  const rawExpr = ((k === 2n) ? [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("bp"), 0n]] : ((k === 3n) ? (
    al_truthy(strSafe)
      ? [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0n]], 16777215n]
      : [
        sym("or"),
        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("bp"), 0n]],
        [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 2n]], 16n]
      ]
  ) : [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0n]]));
  if (al_truthy(fold)) {
    return cons([sym("w"), sym("i64"), rawExpr], xaAirRtW2pLcBinds(sym("w"), sym("t1"), sym("lw")));
  } else {
    return [[sym("lw"), sym("i64"), rawExpr]];
  }
}

/**
 * Alien-S statements probing the symbol table with hash h bound by the enclosing let*: load the bucket head (plain
 * indexed load on x86-64, whose loads already have acquire order; load-acq elsewhere), walk the chain checking the
 * exact name predicate `match` directly (no redundant [cur+16]==h compare for <=16B classes). Probe the head
 * before entering the chain loop, so a first-hit lookup falls through instead of jumping into a loop header.
 */
export function xaAirRtW2pSymProbe(match: unknown, miss: unknown): unknown {
  const probe = [
    sym("let"),
    [
      [
        sym("nvp"),
        sym("ptr"),
        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
      ]
    ],
    [sym("if"), match, [sym("ret"), [sym("i64->val"), [sym("+"), sym("cur"), 3n]]]]
  ];
  const next = [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]];
  return [
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("set!"),
          sym("cur"),
          [
            sym("loadx"),
            sym("i64"),
            [
              sym("i64->ptr"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
            ],
            [sym("and"), sym("h"), 16383n],
            8n,
            0n
          ]
        ]
      ],
      [
        sym("portable"),
        [
          sym("set!"),
          sym("cur"),
          [
            sym("load-acq"),
            sym("i64"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
                [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]
              ]
            ],
            0n
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("!="), sym("cur"), 0n],
      [sym("progn"), probe, next, [sym("while"), [sym("!="), sym("cur"), 0n], probe, next]]
    ],
    miss
  ];
}

/**
 * Miss statement of a class lookup: the case-folding lookups (fold) insert through rt_intern_buf_miss with length nlen;
 * the raw lookups retry the name in their folding twin `twin` (rt_w2p_intern_fold or rt_w2p_intern_long_fold).
 */
export function xaAirRtW2pClsMiss(fold: unknown, nlen: unknown, twin: unknown): unknown {
  if (al_truthy(fold)) {
    return [
      sym("tailcall"),
      "rt_intern_buf_miss",
      [sym("ptr->i64"), sym("bp")],
      nlen,
      [sym("and"), sym("h"), 16383n],
      sym("h")
    ];
  } else {
    return [sym("tailcall"), twin, [sym("ptr->i64"), sym("bp")], sym("n")];
  }
}

/**
 * One 1-imul keyed bijective lookup for 0..4B classes (where input fits in 32 bits and multiplier y is independent
 * of input bytes, so m = (x_expr ^ seed) * (y_expr | 1), h = m ^ (m >> 32) achieves full SAC avalanche across all
 * bucket/HAMT bits without 128-bit mul/umulh), then probes the bucket for `match` or runs `miss`.
 */
export function xaAirRtW2pSymLookupShort(binds: unknown, xExpr: unknown, yExpr: unknown, match: unknown, miss: unknown): unknown {
  return cons(
    sym("let*"),
    cons(
      xaAirRtW2pAppend(binds, [
        [
          sym("seed"),
          sym("i64"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
        ],
        [sym("hm"), sym("i64"), [sym("*"), [sym("xor"), xExpr, sym("seed")], [sym("or"), yExpr, 1n]]],
        [sym("h"), sym("i64"), [sym("xor"), sym("hm"), [sym("shr"), sym("hm"), 32n]]],
        [sym("cur"), sym("i64"), 0n]
      ]),
      xaAirRtW2pSymProbe(match, miss)
    )
  );
}

/**
 * One 128-bit wymix lookup for 5..16B names (64-bit packed inputs needing full 128-bit product mixing):
 * m = wymix(lw ^ seed, y), h = m ^ (m >> 32), then probes the bucket for `match` or runs `miss`.
 */
export function xaAirRtW2pSymLookup(binds: unknown, y: unknown, match: unknown, miss: unknown): unknown {
  return cons(
    sym("let*"),
    cons(
      xaAirRtW2pAppend(binds, [
        [
          sym("seed"),
          sym("i64"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
        ],
        [sym("x"), sym("i64"), [sym("xor"), sym("lw"), sym("seed")]],
        [sym("y"), sym("i64"), y],
        [
          sym("hm"),
          sym("i64"),
          [sym("xor"), [sym("*"), sym("x"), sym("y")], [sym("umulh"), sym("x"), sym("y")]]
        ],
        [sym("h"), sym("i64"), [sym("xor"), sym("hm"), [sym("shr"), sym("hm"), 32n]]],
        [sym("cur"), sym("i64"), 0n]
      ]),
      xaAirRtW2pSymProbe(match, miss)
    )
  );
}

/** Match test of the 1..4-byte classes: the stored name has length nlen and its word `sword` equals lw. */
export function xaAirRtW2pSymMatch(nlen: unknown, sword: unknown): unknown {
  return [
    sym("and"),
    [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6n], nlen],
    [sym("=="), sword, sym("lw")]
  ];
}

/**
 * Alien-S dispatch over length classes 0..7 for bp and n < 8 (when long-opt is non-nil, n >= 8 branches to long-opt).
 * 0..4B hashes lw with 1-imul keyed mix; 5..7B packs the overlapping u32 halves into 64-bit lw and hashes with
 * 128-bit wymix(lw ^ seed, seed + K + n) for unbiased SAC across all bits; fold=t SWAR-lowercases first.
 */
export function xaAirRtW2pInternShortClasses(fold: unknown, strSafe: unknown, longOpt: unknown): unknown {
  const cls47 = [
    sym("if"),
    [sym("=="), sym("n"), 4n],
    xaAirRtW2pSymLookupShort(xaAirRtW2pClsBinds(fold, strSafe, 4n), sym("lw"), [sym("+"), sym("seed"), 2135587865n], xaAirRtW2pSymMatch(4n, [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14n]]), xaAirRtW2pClsMiss(fold, 4n, "rt_w2p_intern_fold")),
    xaAirRtW2pSymLookup((
      al_truthy(fold)
        ? cons(
          [
            sym("w0"),
            sym("i64"),
            [
              sym("or"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0n]],
              [
                sym("shl"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("ptr+"), sym("bp"), sym("n")], -4n]],
                32n
              ]
            ]
          ],
          xaAirRtW2pLcBinds(sym("w0"), sym("t1"), sym("lw"))
        )
        : [
          [
            sym("lw"),
            sym("i64"),
            [
              sym("or"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0n]],
              [
                sym("shl"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("ptr+"), sym("bp"), sym("n")], -4n]],
                32n
              ]
            ]
          ]
        ]
    ), [sym("+"), [sym("+"), sym("seed"), sym("n")], 2135587861n], [
      sym("and"),
      [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6n], sym("n")],
      [
        sym("=="),
        [
          sym("or"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14n]],
          [
            sym("shl"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("ptr+"), sym("nvp"), sym("n")], 10n]],
            32n
          ]
        ],
        sym("lw")
      ]
    ], xaAirRtW2pClsMiss(fold, sym("n"), "rt_w2p_intern_fold"))
  ];
  return [
    sym("if"),
    [sym("u<"), sym("n"), 4n],
    [
      sym("if"),
      [sym("=="), sym("n"), 3n],
      xaAirRtW2pSymLookupShort(xaAirRtW2pClsBinds(fold, strSafe, 3n), sym("lw"), [sym("+"), sym("seed"), 2135587864n], xaAirRtW2pSymMatch(3n, [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14n]]), xaAirRtW2pClsMiss(fold, 3n, "rt_w2p_intern_fold")),
      [
        sym("if"),
        [sym("=="), sym("n"), 2n],
        xaAirRtW2pSymLookupShort(xaAirRtW2pClsBinds(fold, strSafe, 2n), sym("lw"), [sym("+"), sym("seed"), 2135587863n], xaAirRtW2pSymMatch(2n, [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14n]], 65535n]), xaAirRtW2pClsMiss(fold, 2n, "rt_w2p_intern_fold")),
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [sym("tailcall"), "rt_w2p_intern_empty", [sym("ptr->i64"), sym("bp")]],
          [
            sym("let"),
            [
              [
                sym("lw"),
                sym("i64"),
                (
                  al_truthy(fold)
                    ? [
                      sym("zext"),
                      sym("i64"),
                      [
                        sym("loadx"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_lc256"]]],
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 0n]],
                        1n,
                        0n
                      ]
                    ]
                    : [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 0n]]
                )
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("lw"), 116n],
              [
                sym("let"),
                [[sym("tv"), sym("i64"), [sym("val->i64"), [sym("true")]]]],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("tv"), 0n], [sym("!="), sym("tv"), 7n]],
                  [sym("ret"), [sym("i64->val"), sym("tv")]]
                ]
              ]
            ],
            xaAirRtW2pSymLookupShort(null, sym("lw"), [sym("+"), sym("seed"), 2135587862n], xaAirRtW2pSymMatch(1n, [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("nvp"), 14n]]), xaAirRtW2pClsMiss(fold, 1n, "rt_w2p_intern_fold"))
          ]
        ]
      ]
    ],
    ((longOpt === null) ? cls47 : [sym("if"), [sym("u>="), sym("n"), 8n], longOpt, cls47])
  ];
}

/**
 * rt_w2p_intern_ptr_core (fold nil), the lock-free bucket-table lookup behind arbitrary-buffer interning, and its
 * case-folding twin rt_w2p_intern_fold (fold t): n >= 8 routes to rt_intern_buf_long / rt_w2p_intern_long_fold.
 */
export function xaAirRtW2pInternPtrRoutine(fold: unknown): unknown {
  return [
    sym("routine"),
    (al_truthy(fold) ? "rt_w2p_intern_fold" : "rt_w2p_intern_ptr_core"),
    [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]]],
      xaAirRtW2pInternShortClasses(fold, null, [
        sym("tailcall"),
        (al_truthy(fold) ? "rt_w2p_intern_long_fold" : "rt_intern_buf_long"),
        [sym("ptr->i64"), sym("bp")],
        sym("n")
      ])
    ]
  ];
}

/**
 * rt_w2p_intern_str_short: frameless n < 8 bucket-table lookup for known Alien string buffers (miss path of
 * rt_str_range_to_sym); omits n >= 8 and uses a masked 32-bit load for n == 3 (in-bounds via NUL terminator).
 */
export function xaAirRtW2pInternStrShortRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w2p_intern_str_short",
    [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]]],
      xaAirRtW2pInternShortClasses(null, true, null)
    ]
  ];
}

/**
 * rt_str_range_to_sym, the fused (sym (slice s i j)) entry (overrides W1): frameless tag/bounds checks, then
 * epoch-guarded 1..7B cache probe (TC+81920, 1024x16B) and direct tailcall to rt_intern_buf_long for 8..512B.
 * That path probes the 8..16B cache (TC+98304, 512x32B); both 16 KiB tables are touched only on cache use.
 */
export function xaAirRtW2pSrsymRoutine(): unknown {
  return [
    sym("routine"),
    "rt_str_range_to_sym",
    [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("p"), sym("i64"), [sym("+"), [sym("val->i64"), sym("s")], 14n]],
        [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
        [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("or"), sym("p"), [sym("or"), sym("wi"), sym("wj")]], 7n], 0n],
        [
          sym("tailcall"),
          "rt_w2p_srsym_slow",
          [sym("i64->val"), [sym("-"), sym("p"), 14n]],
          [sym("i64->val"), sym("wi")],
          [sym("i64->val"), sym("wj")]
        ]
      ],
      [
        sym("let"),
        [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], -8n]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("wi"), sym("wj")],
            [sym("u>"), sym("wj"), [sym("shl"), sym("slen"), 3n]]
          ],
          [
            sym("tailcall"),
            "rt_w2p_srsym_slow",
            [sym("i64->val"), [sym("-"), sym("p"), 14n]],
            [sym("i64->val"), sym("wi")],
            [sym("i64->val"), sym("wj")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("n"), sym("i64"), [sym("sar"), [sym("-"), sym("wj"), sym("wi")], 3n]]
          ],
          [
            sym("let"),
            [[sym("buf"), sym("i64"), [sym("+"), sym("p"), sym("si")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("u<"), [sym("-"), sym("n"), 1n], 7n],
                [sym("u<="), [sym("+"), sym("si"), 8n], sym("slen")]
              ],
              [
                sym("let*"),
                [
                  [sym("raw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("buf")], 0n]],
                  [
                    sym("mask"),
                    sym("i64"),
                    [
                      sym("loadx"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_mask8"]]],
                      sym("n"),
                      8n,
                      0n
                    ]
                  ],
                  [
                    sym("key"),
                    sym("i64"),
                    [sym("or"), [sym("and"), sym("raw"), sym("mask")], [sym("shl"), sym("n"), 56n]]
                  ],
                  [
                    sym("off"),
                    sym("i64"),
                    [sym("and"), [sym("shr"), [sym("*"), sym("key"), -7046029254386353131n], 50n], 16368n]
                  ],
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [
                    sym("ep"),
                    sym("i64"),
                    [
                      sym("+"),
                      [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                      1n
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73712n]], 0n],
                    sym("ep")
                  ],
                  [
                    sym("let"),
                    [[sym("ent"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 81920n], sym("off")]]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), sym("ent"), 0n], sym("key")],
                      [sym("ret"), [sym("load"), sym("val"), sym("ent"), 8n]]
                    ]
                  ]
                ],
                [sym("tailcall"), "rt_w2p_sym_c1_miss", sym("buf"), sym("n"), sym("key"), sym("off")]
              ]
            ],
            [
              sym("if"),
              [sym("u<"), sym("n"), 8n],
              [sym("tailcall"), "rt_w2p_intern_str_short", sym("buf"), sym("n")]
            ],
            [
              sym("if"),
              [sym("u>"), sym("n"), 512n],
              [
                sym("tailcall"),
                "rt_w2p_srsym_slow",
                [sym("i64->val"), [sym("-"), sym("p"), 14n]],
                [sym("i64->val"), sym("wi")],
                [sym("i64->val"), sym("wj")]
              ]
            ],
            [sym("tailcall"), "rt_intern_buf_long", sym("buf"), sym("n")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * rt_w2p_intern_long_core (fold nil) and its case-folding twin rt_w2p_intern_long_fold (fold t), the 8..16-byte
 * bucket-table lookups (n >= 17: rt_w2p_intern_xlong, resp. its twin): qwords lw = q[0], b = q[n-8] hash as m =
 * wymix(lw ^ seed, b ^ (seed + K + n)), h = m ^ (m >> 32); the twin inserts on a miss, the raw lookup retries folded.
 */
export function xaAirRtW2pInternLongRoutine(fold: unknown): unknown {
  return [
    sym("routine"),
    (al_truthy(fold) ? "rt_w2p_intern_long_fold" : "rt_w2p_intern_long_core"),
    [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]]],
      [
        sym("if"),
        [sym("u>"), sym("n"), 16n],
        [
          sym("tailcall"),
          (al_truthy(fold) ? "rt_w2p_intern_xlong_fold" : "rt_w2p_intern_xlong"),
          [sym("ptr->i64"), sym("bp")],
          sym("n")
        ]
      ],
      xaAirRtW2pSymLookup((
        al_truthy(fold)
          ? cons(
            [sym("wa"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0n]],
            xaAirRtW2pAppend(xaAirRtW2pLcBinds(sym("wa"), sym("ta"), sym("lw")), cons(
              [sym("wb"), sym("i64"), [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8n]],
              xaAirRtW2pLcBinds(sym("wb"), sym("tb"), sym("b"))
            ))
          )
          : [
            [sym("lw"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0n]],
            [sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8n]]
          ]
      ), [sym("xor"), sym("b"), [sym("+"), [sym("+"), sym("seed"), sym("n")], 2135587861n]], [
        sym("and"),
        [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6n], sym("n")],
        [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 14n], sym("lw")],
        [sym("=="), [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], 6n], sym("b")]
      ], xaAirRtW2pClsMiss(fold, sym("n"), "rt_w2p_intern_long_fold"))
    ]
  ];
}

/** Final let* bindings of the n >= 17-byte hash, from the last two qwords la and lb and the absorbed acc. */
export function xaAirRtW2pSymHashTail(): unknown {
  return [
    [sym("xa"), sym("i64"), [sym("xor"), sym("la"), sym("seed")]],
    [sym("yb"), sym("i64"), [sym("xor"), sym("lb"), sym("acc")]],
    [
      sym("hm"),
      sym("i64"),
      [sym("xor"), [sym("*"), sym("xa"), sym("yb")], [sym("umulh"), sym("xa"), sym("yb")]]
    ],
    [sym("h"), sym("i64"), [sym("xor"), sym("hm"), [sym("shr"), sym("hm"), 32n]]]
  ];
}

/**
 * Alien-S let* binding h, the keyed wymix hash of the n >= 17-byte name at buf, around `body`: acc = seed + K + n
 * absorbs each prefix qword before the last 16 bytes via keyed 128-bit wymix(acc, q ^ seed), then finishes with
 * 128-bit keyed wymix(q[n-16] ^ seed, q[n-8] ^ acc), h = m ^ (m >> 32).
 */
export function xaAirRtW2pSymHashLet(fold: unknown, body: unknown): unknown {
  return [
    sym("let*"),
    [
      [
        sym("seed"),
        sym("i64"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
      ],
      [sym("acc"), sym("i64"), [sym("+"), [sym("+"), sym("seed"), sym("n")], 2135587861n]],
      [sym("p"), sym("i64"), sym("buf")],
      [sym("e"), sym("i64"), [sym("+"), sym("buf"), [sym("-"), sym("n"), 16n]]]
    ],
    [
      sym("while"),
      [sym("u<"), sym("p"), sym("e")],
      [
        sym("let*"),
        (
          al_truthy(fold)
            ? cons(
              [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
              xaAirRtW2pAppend(xaAirRtW2pLcBinds(sym("w"), sym("t1"), sym("lw")), [[sym("x"), sym("i64"), [sym("xor"), sym("lw"), sym("seed")]]])
            )
            : [
              [
                sym("x"),
                sym("i64"),
                [sym("xor"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n], sym("seed")]
              ]
            ]
        ),
        [
          sym("set!"),
          sym("acc"),
          [sym("xor"), [sym("*"), sym("acc"), sym("x")], [sym("umulh"), sym("acc"), sym("x")]]
        ],
        [sym("set!"), sym("p"), [sym("+"), sym("p"), 8n]]
      ]
    ],
    cons(
      sym("let*"),
      cons(
        (
          al_truthy(fold)
            ? cons(
              [sym("wa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n]],
              xaAirRtW2pAppend(xaAirRtW2pLcBinds(sym("wa"), sym("ta"), sym("la")), cons(
                [sym("wb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8n]],
                xaAirRtW2pAppend(xaAirRtW2pLcBinds(sym("wb"), sym("tb"), sym("lb")), xaAirRtW2pSymHashTail())
              ))
            )
            : cons(
              [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0n]],
              cons(
                [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8n]],
                xaAirRtW2pSymHashTail()
              )
            )
        ),
        body
      )
    )
  ];
}

/** rt_w2p_sym_hash, the case-folding n >= 17-byte name hash (rt_w2p_intern_xlong_fold and the cold string->symbol path). */
export function xaAirRtW2pSymHashRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w2p_sym_hash",
    [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    xaAirRtW2pSymHashLet(true, [[sym("ret"), sym("h")]])
  ];
}

/**
 * rt_w2p_intern_xlong, the frameless n >= 17 lookup: zero-loop 3-qword fast path for 17..24B (q0, q[n-16], q[n-8]
 * loaded once and compared directly in registers), and general loop for n >= 25B; misses retry folded.
 */
export function xaAirRtW2pInternXlongRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w2p_intern_xlong",
    [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("u>"), sym("n"), 1024n],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_w2p_sb_sym_cap"]
      ]
    ],
    [
      sym("if"),
      [sym("u<="), sym("n"), 24n],
      [
        sym("let*"),
        [
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]],
          [
            sym("seed"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
          ],
          [sym("q0"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0n]],
          [sym("e"), sym("ptr"), [sym("ptr+"), sym("bp"), [sym("-"), sym("n"), 16n]]],
          [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("e"), 0n]],
          [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("e"), 8n]],
          [sym("acc0"), sym("i64"), [sym("+"), [sym("+"), sym("seed"), sym("n")], 2135587861n]],
          [sym("x0"), sym("i64"), [sym("xor"), sym("q0"), sym("seed")]],
          [
            sym("acc"),
            sym("i64"),
            [sym("xor"), [sym("*"), sym("acc0"), sym("x0")], [sym("umulh"), sym("acc0"), sym("x0")]]
          ],
          [sym("xa"), sym("i64"), [sym("xor"), sym("la"), sym("seed")]],
          [sym("yb"), sym("i64"), [sym("xor"), sym("lb"), sym("acc")]],
          [
            sym("hm"),
            sym("i64"),
            [sym("xor"), [sym("*"), sym("xa"), sym("yb")], [sym("umulh"), sym("xa"), sym("yb")]]
          ],
          [sym("h"), sym("i64"), [sym("xor"), sym("hm"), [sym("shr"), sym("hm"), 32n]]],
          [sym("cur"), sym("i64"), 0n]
        ],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("set!"),
              sym("cur"),
              [
                sym("loadx"),
                sym("i64"),
                [
                  sym("i64->ptr"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                ],
                [sym("and"), sym("h"), 16383n],
                8n,
                0n
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("set!"),
              sym("cur"),
              [
                sym("load-acq"),
                sym("i64"),
                [
                  sym("i64->ptr"),
                  [
                    sym("+"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
                    [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]
                  ]
                ],
                0n
              ]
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
                sym("nvp"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6n], sym("n")],
                [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 14n], sym("q0")],
                [sym("=="), [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], -2n], sym("la")],
                [sym("=="), [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], 6n], sym("lb")]
              ],
              [sym("ret"), [sym("i64->val"), [sym("+"), sym("cur"), 3n]]]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
        ],
        [sym("tailcall"), "rt_w2p_intern_xlong_fold", [sym("ptr->i64"), sym("bp")], sym("n")]
      ],
      xaAirRtW2pSymHashLet(null, [
        [
          sym("let"),
          [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]], [sym("cur"), sym("i64"), 0n]],
          [
            sym("impl"),
            [
              sym("x86-64"),
              [
                sym("set!"),
                sym("cur"),
                [
                  sym("loadx"),
                  sym("i64"),
                  [
                    sym("i64->ptr"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                  ],
                  [sym("and"), sym("h"), 16383n],
                  8n,
                  0n
                ]
              ]
            ],
            [
              sym("portable"),
              [
                sym("set!"),
                sym("cur"),
                [
                  sym("load-acq"),
                  sym("i64"),
                  [
                    sym("i64->ptr"),
                    [
                      sym("+"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
                      [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]
                    ]
                  ],
                  0n
                ]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("h")],
              [
                sym("let"),
                [
                  [
                    sym("nvp"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6n], sym("n")],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], -2n], sym("la")],
                      [sym("=="), [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], 6n], sym("lb")]
                    ],
                    [
                      sym("let"),
                      [[sym("j"), sym("i64"), 0n], [sym("jn"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 9n], 3n]]],
                      [
                        sym("while"),
                        [sym("<"), sym("j"), sym("jn")],
                        [
                          sym("if"),
                          [
                            sym("!="),
                            [sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8n, 0n],
                            [sym("loadx"), sym("i64"), sym("nvp"), sym("j"), 8n, 14n]
                          ],
                          [sym("tailcall"), "rt_w2p_intern_xlong_fold", [sym("ptr->i64"), sym("bp")], sym("n")]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                      ],
                      [sym("ret"), [sym("i64->val"), [sym("+"), sym("cur"), 3n]]]
                    ],
                    [sym("tailcall"), "rt_w2p_intern_xlong_fold", [sym("ptr->i64"), sym("bp")], sym("n")]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
          ],
          [sym("tailcall"), "rt_w2p_intern_xlong_fold", [sym("ptr->i64"), sym("bp")], sym("n")]
        ]
      ])
    ]
  ];
}

/**
 * Case-folding n >= 17 lookup (rt_w2p_intern_xlong's retry): hashes via rt_w2p_sym_hash, then compares each
 * qword SWAR-lowercased so mixed-case long symbols hit directly without deferring to rt_w2p_intern_ci.
 */
export function xaAirRtW2pInternXlongFoldRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w2p_intern_xlong_fold",
    [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("h"), sym("i64"), [sym("call"), "rt_w2p_sym_hash", sym("buf"), sym("n")]],
        [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]],
        [sym("cur"), sym("i64"), 0n]
      ],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("set!"),
            sym("cur"),
            [
              sym("loadx"),
              sym("i64"),
              [
                sym("i64->ptr"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
              ],
              [sym("and"), sym("h"), 16383n],
              8n,
              0n
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("set!"),
            sym("cur"),
            [
              sym("load-acq"),
              sym("i64"),
              [
                sym("i64->ptr"),
                [
                  sym("+"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
                  [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]
                ]
              ],
              0n
            ]
          ]
        ]
      ],
      [
        sym("while"),
        [sym("!="), sym("cur"), 0n],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("h")],
          [
            sym("let"),
            [
              [
                sym("nvp"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6n], sym("n")],
              [
                sym("let"),
                [[sym("j"), sym("i64"), 0n], [sym("jn"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1n], 3n]]],
                [
                  sym("while"),
                  [sym("<"), sym("j"), sym("jn")],
                  [
                    sym("let*"),
                    cons(
                      [sym("w"), sym("i64"), [sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8n, 0n]],
                      xaAirRtW2pLcBinds(sym("w"), sym("t1"), sym("lw"))
                    ),
                    [
                      sym("if"),
                      [sym("!="), sym("lw"), [sym("loadx"), sym("i64"), sym("nvp"), sym("j"), 8n, 14n]],
                      [sym("tailcall"), "rt_w2p_intern_ci", [sym("ptr->i64"), sym("bp")], sym("n"), sym("h")]
                    ]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                ],
                [
                  sym("let*"),
                  cons(
                    [sym("wt"), sym("i64"), [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8n]],
                    xaAirRtW2pLcBinds(sym("wt"), sym("tt"), sym("lwt"))
                  ),
                  [
                    sym("if"),
                    [sym("=="), sym("lwt"), [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], 6n]],
                    [sym("ret"), [sym("i64->val"), [sym("+"), sym("cur"), 3n]]]
                  ],
                  [sym("tailcall"), "rt_w2p_intern_ci", [sym("ptr->i64"), sym("bp")], sym("n"), sym("h")]
                ]
              ]
            ]
          ]
        ],
        [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
      ],
      [
        sym("tailcall"),
        "rt_intern_buf_miss",
        [sym("ptr->i64"), sym("bp")],
        sym("n"),
        [sym("and"), sym("h"), 16383n],
        sym("h")
      ]
    ]
  ];
}

/**
 * Returns the symbol interning fast paths: rt_intern_buf_ptr, rt_w2p_intern_str_short, rt_intern_buf_long,
 * rt_w2p_intern_xlong with case-folding twins, rt_w2p_intern_empty, rt_intern_buf, string->symbol, and
 * the fused (sym (slice ...)) entry rt_str_range_to_sym with its slow path.
 */
export function xaAirRtW2pSymRoutines(): unknown {
  return cons(
    xaAirRtW2pSymHashRoutine(),
    xaAirRtW2pAppend([
      [
        sym("routine"),
        "rt_w2p_intern_ci",
        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("h"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [
              sym("found"),
              sym("val"),
              [
                sym("call"),
                "rt_w2p_sym_find_bucket",
                [sym("and"), sym("h"), 16383n],
                sym("buf"),
                sym("n"),
                sym("h"),
                1n
              ]
            ]
          ],
          [sym("if"), [sym("!="), [sym("val->i64"), sym("found")], 7n], [sym("ret"), sym("found")]],
          [
            sym("tailcall"),
            "rt_intern_buf_miss",
            sym("buf"),
            sym("n"),
            [sym("and"), sym("h"), 16383n],
            sym("h")
          ]
        ]
      ],
      xaAirRtW2pInternXlongFoldRoutine()
    ], cons(
      [
        sym("routine"),
        "rt_w2p_intern_empty",
        [[sym("buf"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]], [sym("lw"), sym("i64"), 0n]],
          xaAirRtW2pSymLookupShort(null, sym("lw"), [sym("+"), sym("seed"), 2135587861n], [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6n], 0n], xaAirRtW2pClsMiss(true, 0n, null))
        ]
      ],
      cons(
        xaAirRtW2pInternXlongRoutine(),
        cons(
          xaAirRtW2pInternLongRoutine(true),
          cons(
            xaAirRtW2pInternLongRoutine(null),
            cons(
              xaAirRtW2pInternStrShortRoutine(),
              cons(
                xaAirRtW2pInternPtrRoutine(true),
                cons(
                  xaAirRtW2pInternPtrRoutine(null),
                  cons(
                    xaAirRtW2pSrsymRoutine(),
                    [
                      [
                        sym("routine"),
                        "rt_w2p_sym_c1_miss",
                        [
                          [sym("buf"), sym("i64")],
                          [sym("n"), sym("i64")],
                          [sym("key"), sym("i64")],
                          [sym("off"), sym("i64")]
                        ],
                        sym("->"),
                        [sym("val")],
                        [
                          sym("let"),
                          [[sym("res"), sym("val"), [sym("call"), "rt_w2p_intern_str_short", sym("buf"), sym("n")]]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), [sym("val->i64"), sym("res")], 7n], 3n],
                              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                              [sym("!="), [sym("tc-load"), sym("non-main")], 1n],
                              [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n],
                                0n
                              ]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [
                                  sym("ep"),
                                  sym("i64"),
                                  [
                                    sym("+"),
                                    [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                    1n
                                  ]
                                ],
                                [
                                  sym("cur_ep"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73712n]], 0n]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("!="), sym("cur_ep"), sym("ep")],
                                [
                                  sym("progn"),
                                  [
                                    sym("if"),
                                    [sym("!="), sym("cur_ep"), 0n],
                                    [
                                      sym("memset"),
                                      [sym("i64->ptr"), [sym("+"), sym("tc"), 81920n]],
                                      [sym("trunc"), sym("i8"), 0n],
                                      16384n
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73712n]], 0n, sym("ep")]
                                ]
                              ],
                              [
                                sym("let"),
                                [[sym("ent"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 81920n], sym("off")]]]],
                                [sym("store"), sym("i64"), sym("ent"), 0n, sym("key")],
                                [sym("store"), sym("val"), sym("ent"), 8n, sym("res")]
                              ]
                            ]
                          ],
                          [sym("ret"), sym("res")]
                        ]
                      ],
                      [
                        sym("routine"),
                        "rt_w2p_sym_c1_ptr_miss",
                        [
                          [sym("buf"), sym("i64")],
                          [sym("n"), sym("i64")],
                          [sym("key"), sym("i64")],
                          [sym("off"), sym("i64")]
                        ],
                        sym("->"),
                        [sym("val")],
                        [
                          sym("let"),
                          [[sym("res"), sym("val"), [sym("call"), "rt_w2p_intern_ptr_core", sym("buf"), sym("n")]]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), [sym("val->i64"), sym("res")], 7n], 3n],
                              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                              [sym("!="), [sym("tc-load"), sym("non-main")], 1n],
                              [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n],
                                0n
                              ]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [
                                  sym("ep"),
                                  sym("i64"),
                                  [
                                    sym("+"),
                                    [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                    1n
                                  ]
                                ],
                                [
                                  sym("cur_ep"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73712n]], 0n]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("!="), sym("cur_ep"), sym("ep")],
                                [
                                  sym("progn"),
                                  [
                                    sym("if"),
                                    [sym("!="), sym("cur_ep"), 0n],
                                    [
                                      sym("memset"),
                                      [sym("i64->ptr"), [sym("+"), sym("tc"), 81920n]],
                                      [sym("trunc"), sym("i8"), 0n],
                                      16384n
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73712n]], 0n, sym("ep")]
                                ]
                              ],
                              [
                                sym("let"),
                                [[sym("ent"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 81920n], sym("off")]]]],
                                [sym("store"), sym("i64"), sym("ent"), 0n, sym("key")],
                                [sym("store"), sym("val"), sym("ent"), 8n, sym("res")]
                              ]
                            ]
                          ],
                          [sym("ret"), sym("res")]
                        ]
                      ],
                      [
                        sym("routine"),
                        "rt_w2p_sym_c2_miss",
                        [
                          [sym("buf"), sym("i64")],
                          [sym("n"), sym("i64")],
                          [sym("q0"), sym("i64")],
                          [sym("q1"), sym("i64")],
                          [sym("off"), sym("i64")]
                        ],
                        sym("->"),
                        [sym("val")],
                        [
                          sym("let"),
                          [[sym("res"), sym("val"), [sym("call"), "rt_w2p_intern_long_core", sym("buf"), sym("n")]]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("and"), [sym("val->i64"), sym("res")], 7n], 3n],
                              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                              [sym("!="), [sym("tc-load"), sym("non-main")], 1n],
                              [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n],
                                0n
                              ]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [
                                  sym("ep"),
                                  sym("i64"),
                                  [
                                    sym("+"),
                                    [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                    1n
                                  ]
                                ],
                                [
                                  sym("cur_ep"),
                                  sym("i64"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73720n]], 0n]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("!="), sym("cur_ep"), sym("ep")],
                                [
                                  sym("progn"),
                                  [
                                    sym("if"),
                                    [sym("!="), sym("cur_ep"), 0n],
                                    [
                                      sym("memset"),
                                      [sym("i64->ptr"), [sym("+"), sym("tc"), 98304n]],
                                      [sym("trunc"), sym("i8"), 0n],
                                      16384n
                                    ]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73720n]], 0n, sym("ep")]
                                ]
                              ],
                              [
                                sym("let"),
                                [[sym("ent"), sym("i64"), [sym("+"), [sym("+"), sym("tc"), 98304n], sym("off")]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n, sym("q0")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8n, sym("q1")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n, sym("n")],
                                [sym("store"), sym("val"), [sym("i64->ptr"), sym("ent")], 24n, sym("res")]
                              ]
                            ]
                          ],
                          [sym("ret"), sym("res")]
                        ]
                      ],
                      [
                        sym("routine"),
                        "rt_intern_buf_long",
                        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                        sym("->"),
                        [sym("val")],
                        [sym("attrs"), sym("noguard")],
                        [
                          sym("if"),
                          [sym("u>"), sym("n"), 16n],
                          [sym("tailcall"), "rt_w2p_intern_xlong", sym("buf"), sym("n")]
                        ],
                        [
                          sym("let*"),
                          [
                            [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]],
                            [sym("q0"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0n]],
                            [sym("q1"), sym("i64"), [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8n]],
                            [
                              sym("off"),
                              sym("i64"),
                              [
                                sym("and"),
                                [
                                  sym("shr"),
                                  [
                                    sym("*"),
                                    [sym("xor"), [sym("xor"), sym("q0"), [sym("shl"), sym("q1"), 5n]], sym("n")],
                                    -7046029254386353131n
                                  ],
                                  50n
                                ],
                                16352n
                              ]
                            ],
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [
                              sym("ep"),
                              sym("i64"),
                              [
                                sym("+"),
                                [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                1n
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [
                              sym("=="),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73720n]], 0n],
                              sym("ep")
                            ],
                            [
                              sym("let"),
                              [[sym("ent"), sym("i64"), [sym("+"), [sym("+"), sym("tc"), 98304n], sym("off")]]],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n], sym("n")],
                                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0n], sym("q0")],
                                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8n], sym("q1")]
                                ],
                                [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("ent")], 24n]]
                              ]
                            ]
                          ],
                          [sym("tailcall"), "rt_w2p_sym_c2_miss", sym("buf"), sym("n"), sym("q0"), sym("q1"), sym("off")]
                        ]
                      ],
                      [
                        sym("routine"),
                        "rt_intern_buf_ptr",
                        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                        sym("->"),
                        [sym("val")],
                        [sym("attrs"), sym("noguard")],
                        [
                          sym("if"),
                          [sym("u>="), sym("n"), 8n],
                          [sym("tailcall"), "rt_intern_buf_long", sym("buf"), sym("n")]
                        ],
                        [sym("if"), [sym("=="), sym("n"), 0n], [sym("tailcall"), "rt_w2p_intern_empty", sym("buf")]],
                        [
                          sym("let"),
                          [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]], [sym("raw"), sym("i64"), 0n]],
                          [
                            sym("if"),
                            [sym("u<"), sym("n"), 4n],
                            [
                              sym("if"),
                              [sym("=="), sym("n"), 3n],
                              [
                                sym("set!"),
                                sym("raw"),
                                [
                                  sym("or"),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("bp"), 0n]],
                                  [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 2n]], 16n]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("=="), sym("n"), 2n],
                                [sym("set!"), sym("raw"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("bp"), 0n]]],
                                [sym("set!"), sym("raw"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 0n]]]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("n"), 4n],
                              [sym("set!"), sym("raw"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0n]]],
                              [
                                sym("set!"),
                                sym("raw"),
                                [
                                  sym("or"),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0n]],
                                  [
                                    sym("shl"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("ptr+"), sym("bp"), sym("n")], -4n]],
                                    [sym("shl"), [sym("-"), sym("n"), 4n], 3n]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            sym("let*"),
                            [
                              [sym("key"), sym("i64"), [sym("or"), sym("raw"), [sym("shl"), sym("n"), 56n]]],
                              [
                                sym("off"),
                                sym("i64"),
                                [sym("and"), [sym("shr"), [sym("*"), sym("key"), -7046029254386353131n], 50n], 16368n]
                              ],
                              [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                              [
                                sym("ep"),
                                sym("i64"),
                                [
                                  sym("+"),
                                  [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                  1n
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("=="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73712n]], 0n],
                                sym("ep")
                              ],
                              [
                                sym("let"),
                                [[sym("ent"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 81920n], sym("off")]]]],
                                [
                                  sym("if"),
                                  [sym("=="), [sym("load"), sym("i64"), sym("ent"), 0n], sym("key")],
                                  [sym("ret"), [sym("load"), sym("val"), sym("ent"), 8n]]
                                ]
                              ]
                            ],
                            [sym("tailcall"), "rt_w2p_sym_c1_ptr_miss", sym("buf"), sym("n"), sym("key"), sym("off")]
                          ]
                        ]
                      ],
                      [
                        sym("routine"),
                        "rt_intern_buf",
                        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                        sym("->"),
                        [sym("val")],
                        [sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
                      ],
                      [
                        sym("routine"),
                        "rt_b_string_to_symbol",
                        [[sym("s"), sym("val")]],
                        sym("->"),
                        [sym("val")],
                        [sym("attrs"), sym("noguard")],
                        [
                          sym("let"),
                          [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                          [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7n], 2n], [sym("tailcall"), "rt_w2p_s2sym_bad"]],
                          [
                            sym("let"),
                            [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6n]]],
                            [
                              sym("if"),
                              [sym("u<"), sym("slen"), 8n],
                              [sym("tailcall"), "rt_intern_buf_ptr", [sym("+"), sym("ws"), 14n], sym("slen")]
                            ],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u<="), sym("slen"), 512n],
                                [
                                  sym("!="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
                                  0n
                                ],
                                [sym(">"), [sym("tc-load"), sym("arena-depth")], 0n]
                              ],
                              [sym("tailcall"), "rt_intern_buf_long", [sym("+"), sym("ws"), 14n], sym("slen")]
                            ],
                            [sym("tailcall"), "rt_w2p_s2sym_cold", sym("s"), sym("slen")]
                          ]
                        ]
                      ],
                      [
                        sym("routine"),
                        "rt_w2p_s2sym_bad",
                        null,
                        sym("->"),
                        [sym("val")],
                        [sym("call-void"), "rt_err_not_str"],
                        [sym("ret"), [null]]
                      ],
                      [
                        sym("routine"),
                        "rt_w2p_sb_sym_cap",
                        null,
                        sym("->"),
                        [sym("val")],
                        [sym("attrs"), sym("noguard"), sym("noreturn")],
                        [sym("call-void"), "rt_sandbox_mem_err"],
                        [sym("ret"), [null]]
                      ],
                      [
                        sym("routine"),
                        "rt_w2p_s2sym_cold",
                        [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                        sym("->"),
                        [sym("val")],
                        [
                          sym("if"),
                          [sym("u>"), sym("slen"), 1024n],
                          [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                            [sym("tailcall"), "rt_w2p_sb_sym_cap"]
                          ]
                        ],
                        [
                          sym("let*"),
                          [
                            [
                              sym("h"),
                              sym("i64"),
                              [sym("call"), "rt_w2p_sym_hash", [sym("+"), [sym("val->i64"), sym("s")], 14n], sym("slen")]
                            ],
                            [sym("bkt"), sym("i64"), [sym("and"), sym("h"), 16383n]],
                            [
                              sym("found"),
                              sym("val"),
                              [
                                sym("call"),
                                "rt_w2p_sym_find_bucket",
                                sym("bkt"),
                                [sym("+"), [sym("val->i64"), sym("s")], 14n],
                                sym("slen"),
                                sym("h"),
                                1n
                              ]
                            ]
                          ],
                          [sym("if"), [sym("!="), [sym("val->i64"), sym("found")], 7n], [sym("ret"), sym("found")]],
                          [
                            sym("let*"),
                            [
                              [sym("nm"), sym("val"), [sym("call"), "rt_b_string_downcase", sym("s")]],
                              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
                              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                              [
                                sym("slot_a"),
                                sym("i64"),
                                [
                                  sym("+"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
                                  [sym("shl"), sym("bkt"), 3n]
                                ]
                              ],
                              [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]]
                            ],
                            [sym("store"), sym("i64"), sym("pp"), 0n, 8216n],
                            [sym("store"), sym("val"), sym("pp"), 8n, sym("nm")],
                            [sym("store"), sym("i64"), sym("pp"), 16n, sym("h")],
                            [sym("store"), sym("i64"), sym("pp"), 24n, sym("head")],
                            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), 8n], [sym("val->i64"), sym("nm")]],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("p")],
                            [sym("tc-store"), sym("weak-sym-dirty"), [sym("or"), [sym("tc-load"), sym("weak-sym-dirty")], 1n]],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3n]]]
                          ]
                        ]
                      ],
                      [
                        sym("routine"),
                        "rt_w2p_srsym_slow",
                        [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
                        sym("->"),
                        [sym("val")],
                        [
                          sym("let"),
                          [
                            [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
                            [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
                              [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
                          ],
                          [
                            sym("let*"),
                            [
                              [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
                              [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
                              [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                              [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
                              [sym("slen"), sym("i64"), 0n],
                              [sym("is_slice"), sym("i64"), 0n]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("ts"), 2n],
                              [
                                sym("set!"),
                                sym("slen"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
                              ],
                              [
                                sym("if"),
                                [
                                  sym("and"),
                                  [sym("=="), sym("ts"), 5n],
                                  [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                                    200n
                                  ]
                                ],
                                [
                                  sym("progn"),
                                  [
                                    sym("set!"),
                                    sym("slen"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 24n]
                                  ],
                                  [sym("set!"), sym("is_slice"), 1n]
                                ],
                                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
                              ]
                            ],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("<"), sym("si"), 0n],
                                [sym(">"), sym("si"), sym("sj")],
                                [sym(">"), sym("sj"), sym("slen")]
                              ],
                              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
                            ],
                            [
                              sym("let"),
                              [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
                              [
                                sym("if"),
                                [sym("<="), sym("rlen"), 512n],
                                [
                                  sym("let"),
                                  [[sym("src"), sym("i64"), 0n]],
                                  [
                                    sym("if"),
                                    [sym("=="), sym("is_slice"), 0n],
                                    [
                                      sym("set!"),
                                      sym("src"),
                                      [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n], sym("si")]
                                    ],
                                    [
                                      sym("let*"),
                                      [
                                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 5n]]],
                                        [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8n]],
                                        [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]]
                                      ],
                                      [
                                        sym("set!"),
                                        sym("src"),
                                        [
                                          sym("+"),
                                          [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                                          sym("si")
                                        ]
                                      ]
                                    ]
                                  ],
                                  [sym("tailcall"), "rt_intern_buf_ptr", sym("src"), sym("rlen")]
                                ],
                                [
                                  sym("let"),
                                  [[sym("tmp"), sym("val"), [sym("call"), "rt_str_range_to_str", sym("s"), sym("i"), sym("j")]]],
                                  [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
                                ]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  )
                )
              )
            )
          )
        )
      )
    ))
  );
}

/**
 * Returns Wave 2 Parallel work-stealing thread pool, task/future execution with catch barriers,
 * parallel combinators (pmap, pmap-vec, pfold, par-run), and future/force routines.
 */
export function xaAirRtW2pPoolRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_in_jit_call_p",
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
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("node"), 0n],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352n]], 0n],
              2n
            ],
            [sym("ret"), 1n]
          ],
          [
            sym("set!"),
            sym("node"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_run_fresh_arena",
      [[sym("th"), sym("val")], [sym("direct"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("d"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
        [
          sym("if"),
          [sym("=="), sym("d"), 0n],
          [
            sym("ret"),
            [
              sym("if"),
              [sym("!="), sym("direct"), 0n],
              [sym("call"), "rt_w2p_call_clo_barrier", sym("th"), 0n, 0n],
              [sym("call-rt"), "rt_b_xa_try", sym("th")]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("cd"), sym("i64"), [sym("if"), [sym("u>"), sym("d"), 64n], 64n, sym("d")]],
            [sym("nb"), sym("i64"), [sym("shl"), sym("cd"), 5n]],
            [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2048n]]],
            [sym("abase"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
            [
              sym("ep0"),
              sym("i64"),
              [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]]
            ]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("sbuf")],
            [sym("i64->ptr"), [sym("+"), sym("tc"), 63424n]],
            sym("nb")
          ],
          [sym("tc-store"), sym("arena-depth"), 0n],
          [sym("tc-store"), sym("arena-base"), 0n],
          [
            sym("let"),
            [
              [
                sym("res"),
                sym("val"),
                [
                  sym("if"),
                  [sym("!="), sym("direct"), 0n],
                  [sym("call"), "rt_w2p_call_clo_barrier", sym("th"), 0n, 0n],
                  [sym("call-rt"), "rt_b_xa_try", sym("th")]
                ]
              ]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 63424n]],
              [sym("i64->ptr"), sym("sbuf")],
              sym("nb")
            ],
            [sym("tc-store"), sym("arena-depth"), sym("cd")],
            [
              sym("if"),
              [
                sym("!="),
                [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                sym("ep0")
              ],
              [
                sym("let"),
                [[sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]], [sym("i"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("cd")],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), sym("i"), 5n]]],
                    0n,
                    sym("ns")
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [sym("tc-store"), sym("arena-base"), sym("ns")]
              ],
              [sym("tc-store"), sym("arena-base"), sym("abase")]
            ],
            [
              sym("let"),
              [
                [
                  sym("top"),
                  sym("i64"),
                  [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), [sym("-"), sym("cd"), 1n], 5n]]
                ]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("top")],
                16n,
                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("top")], 16n], 1n]
              ]
            ],
            [sym("ret"), sym("res")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_try_fresh_arena",
      [[sym("th"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w2p_run_fresh_arena", sym("th"), 0n]
    ],
    [
      sym("routine"),
      "rt_w2p_task_fresh_arena",
      [[sym("th"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 0n],
        [sym("tailcall"), "rt_w2p_run_fresh_arena", sym("th"), 1n]
      ],
      [
        sym("let*"),
        [
          [sym("res"), sym("val"), [sym("call"), "rt_w2p_run_fresh_arena", sym("th"), 0n]],
          [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5n]]],
          [sym("tag"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
          [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0n],
          [sym("ret"), sym("payload")]
        ],
        [sym("call-void"), "rt_fatal_str", sym("payload")],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_task_vec_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]]],
          [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40n]],
          [sym("av"), sym("val"), [sym("load"), sym("val"), sym("sp"), 48n]]
        ],
        [sym("ret"), [sym("call-rt"), "rt_call_clo_vec", sym("fn"), sym("av")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_task_fresh_p",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n], [sym("ret"), 0n]],
      [
        sym("let"),
        [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
        [
          sym("ret"),
          [sym("if"), [sym("or"), [sym("=="), sym("sb"), 0n], [sym("=="), sym("sb"), 3n]], 1n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_call_clo_task",
      [[sym("clo"), sym("val")], [sym("argc"), sym("i64")], [sym("argv_i"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("and"), [sym("=="), sym("argc"), 0n], [sym("!="), [sym("call"), "rt_w2p_task_fresh_p"], 0n]],
        [sym("tailcall"), "rt_w2p_task_fresh_arena", sym("clo")]
      ],
      [sym("tailcall"), "rt_w2p_call_clo_barrier", sym("clo"), sym("argc"), sym("argv_i")]
    ],
    [
      sym("routine"),
      "rt_w2p_call_clo_barrier",
      [[sym("clo"), sym("val")], [sym("argc"), sym("i64")], [sym("argv_i"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("saved_ct"), sym("i64"), [sym("tc-load"), sym("catch-top")]]],
        [
          sym("if"),
          [sym("=="), sym("saved_ct"), 0n],
          [sym("ret"), [sym("call-rt"), "rt_call_clo", sym("clo"), sym("argc"), sym("argv_i")]]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("rec"), sym("i64"), [sym("+"), sym("saved_ct"), 32n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("rec"), [sym("+"), sym("tc"), 63392n]],
            [sym("set!"), sym("rec"), [sym("+"), sym("tc"), 66624n]],
            [
              sym("if"),
              [sym("u>="), sym("rec"), [sym("+"), sym("tc"), 69632n]],
              [sym("progn"), [sym("call-void"), "rt_err_catch_depth"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("let"),
            [[sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rec")]]],
            [sym("store"), sym("i64"), sym("rp"), 0n, sym("saved_ct")],
            [sym("store"), sym("i64"), sym("rp"), 8n, [sym("fp-get")]],
            [sym("store"), sym("i64"), sym("rp"), 16n, [sym("ptr->i64"), [sym("alloca"), 8n]]],
            [sym("store"), sym("i64"), sym("rp"), 24n, [sym("sym-addr"), "rt_bad_ret"]],
            [sym("tc-store"), sym("catch-top"), sym("rec")],
            [
              sym("let"),
              [[sym("res"), sym("val"), [sym("call-rt"), "rt_call_clo", sym("clo"), sym("argc"), sym("argv_i")]]],
              [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_call_clo_task_vec",
      [[sym("clo"), sym("val")], [sym("args_vec"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_w2p_task_fresh_p"], 0n],
        [
          sym("let"),
          [
            [
              sym("th"),
              sym("val"),
              [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_task_vec_entry"], 0n, 2n, [null]]
            ]
          ],
          [
            sym("store"),
            sym("val"),
            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("th")], 4n]],
            40n,
            sym("clo")
          ],
          [
            sym("store"),
            sym("val"),
            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("th")], 4n]],
            48n,
            sym("args_vec")
          ],
          [sym("tailcall"), "rt_w2p_task_fresh_arena", sym("th")]
        ]
      ],
      [
        sym("let"),
        [[sym("saved_ct"), sym("i64"), [sym("tc-load"), sym("catch-top")]]],
        [
          sym("if"),
          [sym("=="), sym("saved_ct"), 0n],
          [sym("ret"), [sym("call-rt"), "rt_call_clo_vec", sym("clo"), sym("args_vec")]]
        ],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("rec"), sym("i64"), [sym("+"), sym("saved_ct"), 32n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("rec"), [sym("+"), sym("tc"), 63392n]],
            [sym("set!"), sym("rec"), [sym("+"), sym("tc"), 66624n]],
            [
              sym("if"),
              [sym("u>="), sym("rec"), [sym("+"), sym("tc"), 69632n]],
              [sym("progn"), [sym("call-void"), "rt_err_catch_depth"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("let"),
            [[sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rec")]]],
            [sym("store"), sym("i64"), sym("rp"), 0n, sym("saved_ct")],
            [sym("store"), sym("i64"), sym("rp"), 8n, [sym("fp-get")]],
            [sym("store"), sym("i64"), sym("rp"), 16n, [sym("ptr->i64"), [sym("alloca"), 8n]]],
            [sym("store"), sym("i64"), sym("rp"), 24n, [sym("sym-addr"), "rt_bad_ret"]],
            [sym("tc-store"), sym("catch-top"), sym("rec")],
            [
              sym("let"),
              [[sym("res"), sym("val"), [sym("call-rt"), "rt_call_clo_vec", sym("clo"), sym("args_vec")]]],
              [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_apply1_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]]],
          [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40n]],
          [sym("arg"), sym("val"), [sym("load"), sym("val"), sym("sp"), 48n]]
        ],
        [sym("ret"), [sym("call-clo"), sym("fn"), sym("arg")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_reclaim_heap",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_w2p_pool_reset_scratch"],
      [sym("tc-store"), sym("is-major"), 0n],
      [
        sym("if"),
        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n], 0n],
        [
          sym("let"),
          [
            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
            [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
            [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
            [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
            [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
            [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
          ],
          [sym("tc-store"), sym("old-start"), 0n],
          [sym("tc-store"), sym("old-end"), 0n],
          [sym("tc-store"), sym("old-bump"), 0n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("alt_s"), 0n],
              [sym("!="), sym("alt_s"), sym("os")],
              [sym("!="), sym("alt_s"), sym("ns")],
              [sym("u>"), sym("alt_e"), sym("alt_s")]
            ],
            [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
          ],
          [sym("tc-store"), sym("old-alt-start"), 0n],
          [sym("tc-store"), sym("old-alt-end"), 0n],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("rb"), 0n], [sym(">"), sym("rc"), 0n]],
            [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3n]]
          ],
          [sym("tc-store"), sym("remset-buf"), 0n],
          [sym("tc-store"), sym("remset-count"), 0n],
          [sym("tc-store"), sym("remset-cap"), 0n],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("ns"), 0n],
              [sym("u>"), sym("ne"), sym("ns")],
              [sym("u>"), [sym("-"), sym("ne"), sym("ns")], 65536n]
            ],
            [
              sym("let"),
              [[sym("nend"), sym("i64"), [sym("+"), sym("ns"), 65536n]]],
              [sym("sys-void"), sym("munmap"), sym("nend"), [sym("-"), sym("ne"), sym("nend")]],
              [sym("tc-store"), sym("nursery-end"), sym("nend")],
              [sym("tc-store"), sym("nursery-size"), 65536n],
              [sym("hl-set"), sym("nend")]
            ]
          ],
          [sym("tc-store"), sym("semi-size"), 65536n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_catch",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n]
          ],
          [
            sym("sv"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("act"), 0n],
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 96n],
              0n
            ]
          ],
          [sym("cur_msg"), sym("val"), sym("msg")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63392n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n, 0n],
        [
          sym("if"),
          [sym("=="), sym("sv"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
            [sym("call-void"), "rt_write_cstr", 2n, sym("cur_msg")],
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
            [sym("sys-void"), sym("exit_group"), 1n],
            [sym("ret")]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 344n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 352n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 8n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 360n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 16n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 376n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 24n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 384n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 32n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 392n]],
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 40n]
        ],
        [
          sym("while"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n], 0n],
          [sym("call-void"), "rt_sb_unlock_locks", sym("cur_msg")],
          [
            sym("let*"),
            [
              [
                sym("sb_ptr"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n]
              ],
              [sym("is_n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb_ptr")], 2376n]],
              [sym("in_sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]],
              [sym("out_sblim"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb_ptr")], 216n]],
              [sym("mw"), sym("i64"), [sym("val->i64"), sym("cur_msg")]],
              [sym("mobj"), sym("i64"), [sym("and"), sym("mw"), -8n]],
              [sym("ns0"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
              [sym("ne0"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
              [sym("os0"), sym("i64"), [sym("tc-load"), sym("old-start")]],
              [sym("oe0"), sym("i64"), [sym("tc-load"), sym("old-end")]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("in_sblim"), 0n], [sym("!="), sym("in_sblim"), sym("out_sblim")]],
              [
                sym("progn"),
                [sym("tc-store"), sym("sb-stack-limit"), 0n],
                [sym("sys-void"), sym("munmap"), [sym("-"), sym("in_sblim"), 131072n], 16777216n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [
                  sym("and"),
                  [sym("!="), sym("ns0"), 0n],
                  [sym("u>="), sym("mobj"), sym("ns0")],
                  [sym("u<"), sym("mobj"), sym("ne0")]
                ],
                [
                  sym("and"),
                  [sym("!="), sym("os0"), 0n],
                  [sym("u>="), sym("mobj"), sym("os0")],
                  [sym("u<"), sym("mobj"), sym("oe0")]
                ]
              ],
              [sym("set!"), sym("cur_msg"), [sym("data"), "rt_d_msg_user"]]
            ],
            [
              sym("if"),
              [sym("=="), sym("is_n"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("j0"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("j0"), 0n],
                  [
                    sym("let"),
                    [
                      [sym("jn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 8n]],
                      [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                      ],
                      [sym("done_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]]]
                    ],
                    [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("j0")], 16n, sym("jn")],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [
                        sym("let"),
                        [[sym("d"), sym("i64"), [sym("load-acq"), sym("i64"), sym("done_p"), 0n]]],
                        [sym("if"), [sym("u>="), sym("d"), sym("nw")], [sym("break")]],
                        [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l0_done"], 128n, sym("d"), 0n, 0n, 0n]
                      ]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0n, 0n],
                    [
                      sym("let"),
                      [
                        [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 40n]],
                        [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 48n]],
                        [sym("k"), sym("i64"), 0n]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("out_a"), 0n],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("jn")],
                          [
                            sym("let"),
                            [
                              [
                                sym("e"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_a")], sym("k"), 8n, 0n]
                              ]
                            ],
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
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("mbytes"), 0n],
                        [sym("sys-void"), sym("munmap"), sym("j0"), sym("mbytes")]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("j1"),
                    sym("i64"),
                    [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("j1"), 0n],
                  [
                    sym("xchg"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("j1")],
                    16n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1")], 8n]
                  ]
                ],
                [
                  sym("while"),
                  [sym("=="), 1n, 1n],
                  [
                    sym("let"),
                    [
                      [
                        sym("h"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0n]
                      ]
                    ],
                    [sym("if"), [sym("=="), sym("h"), 0n], [sym("break")]],
                    [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_helpers"], 128n, sym("h"), 0n, 0n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("j1"), 0n],
                  [
                    sym("let"),
                    [
                      [sym("jn1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1")], 8n]],
                      [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1")], 40n]],
                      [sym("k"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("out_a"), 0n],
                      [
                        sym("while"),
                        [sym("<"), sym("k"), sym("jn1")],
                        [
                          sym("let"),
                          [
                            [
                              sym("e"),
                              sym("i64"),
                              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_a")], sym("k"), 8n, 0n]
                            ]
                          ],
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
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_w2p_pool_exit_steal", sym("sb_ptr")]
          ]
        ],
        [sym("call-void"), "rt_sb_unlock_locks", sym("cur_msg")],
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
            [sym("if"), [sym("=="), sym("node"), 0n], [sym("break")]],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 400n]],
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424n]], 0n]
            ],
            [sym("sys-void"), sym("munmap"), sym("node"), 33554432n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488n]], 0n, 0n],
        [
          sym("let"),
          [[sym("sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]]],
          [
            sym("if"),
            [sym("!="), sym("sblim"), 0n],
            [
              sym("progn"),
              [sym("tc-store"), sym("sb-stack-limit"), 0n],
              [sym("sys-void"), sym("munmap"), [sym("-"), sym("sblim"), 131072n], 16777216n]
            ]
          ]
        ],
        [sym("call-void"), "rt_w2p_actor_reclaim_heap", sym("tc")],
        [sym("call-void"), "rt_sb_longjmp", [null]],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_apply_list_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 264n]], 0n]
          ],
          [sym("sv"), sym("ptr"), [sym("alloca"), 48n]]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          0n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 344n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          8n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 352n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          16n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 360n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          24n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 376n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          32n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 384n]], 0n]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("sv"),
          40n,
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 392n]], 0n]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 96n, [sym("ptr->i64"), sym("sv")]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc0"), 63392n]],
          0n,
          [sym("sym-addr"), "rt_w2p_actor_catch"]
        ],
        [sym("tc-store"), sym("sandbox"), 0n],
        [
          sym("let*"),
          [
            [sym("fn"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("act")], 80n]],
            [sym("amsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n]]
          ],
          [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 80n, [null]],
          [
            sym("let"),
            [[sym("args"), sym("val"), [null]]],
            [
              sym("if"),
              [sym("!="), sym("amsg"), 0n],
              [
                sym("let-mv"),
                [[sym("dec"), sym("val")], [sym("ok"), sym("i64")]],
                [sym("call"), "rt_wire_decode", sym("amsg")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n, 0n],
                [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                [sym("if"), [sym("!="), sym("ok"), 0n], [sym("set!"), sym("args"), sym("dec")]]
              ]
            ],
            [
              sym("let"),
              [[sym("_ign"), sym("val"), [sym("call-rt"), "rt_apply_list", sym("fn"), sym("args")]]],
              [
                sym("let*"),
                [
                  [sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [
                    sym("act1"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 264n]], 0n]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 63392n]], 0n, 0n],
                [
                  sym("if"),
                  [sym("!="), sym("act1"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act1")], 96n, 0n]
                ],
                [sym("call-void"), "rt_w2p_actor_reclaim_heap", sym("tc1")]
              ],
              [sym("ret"), [null]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pmap_chunk_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]]],
          [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40n]],
          [sym("v"), sym("val"), [sym("load"), sym("val"), sym("sp"), 48n]],
          [
            sym("lo"),
            sym("i64"),
            [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 56n]], 3n]
          ],
          [
            sym("hi"),
            sym("i64"),
            [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 64n]], 3n]
          ],
          [sym("cnt"), sym("i64"), [sym("-"), sym("hi"), sym("lo")]],
          [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let*"),
            [
              [
                sym("el"),
                sym("val"),
                [
                  sym("loadx"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                  [sym("+"), sym("lo"), sym("i")],
                  8n,
                  16n
                ]
              ],
              [sym("res"), sym("val"), [sym("call-clo"), sym("fn"), sym("el")]],
              [sym("oobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 5n]],
              [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
              [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("u>="), sym("oobj"), sym("ns")], [sym("u<"), sym("oobj"), sym("ne")]],
              [sym("storex"), sym("val"), [sym("i64->ptr"), sym("oobj")], sym("i"), 8n, 16n, sym("res")],
              [
                sym("call-void"),
                "rt_rem_slot",
                [sym("+"), sym("oobj"), [sym("+"), 16n, [sym("shl"), sym("i"), 3n]]],
                [sym("val->i64"), sym("res")]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_coll_elem",
      [[sym("coll"), sym("val")], [sym("idx"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("coll")]],
          [
            sym("sub"),
            sym("i64"),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
          ],
          [sym("iv"), sym("val"), [sym("fix-word"), [sym("shl"), sym("idx"), 3n]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 104n],
          [
            sym("ret"),
            [sym("loadx"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], sym("idx"), 8n, 16n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 136n],
          [sym("ret"), [sym("call"), "rt_b_i64_vec_ref", sym("coll"), sym("iv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 56n],
          [sym("ret"), [sym("call"), "rt_b_f64_vec_ref", sym("coll"), sym("iv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 88n],
          [sym("ret"), [sym("call"), "rt_b_f32_vec_ref", sym("coll"), sym("iv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 184n],
          [sym("ret"), [sym("call"), "rt_b_i32_vec_ref", sym("coll"), sym("iv")]]
        ],
        [sym("ret"), [sym("call"), "rt_b_u8_vec_ref", sym("coll"), sym("iv")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pfold_chunk_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]]],
          [sym("map_fn"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40n]],
          [sym("comb"), sym("val"), [sym("load"), sym("val"), sym("sp"), 48n]],
          [sym("acc"), sym("val"), [sym("load"), sym("val"), sym("sp"), 56n]],
          [sym("xs"), sym("val"), [sym("load"), sym("val"), sym("sp"), 64n]],
          [
            sym("lo"),
            sym("i64"),
            [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 72n]], 3n]
          ],
          [
            sym("hi"),
            sym("i64"),
            [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 80n]], 3n]
          ],
          [
            sym("sub"),
            sym("i64"),
            [
              sym("and"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 5n]], 0n],
              248n
            ]
          ],
          [sym("i"), sym("i64"), sym("lo")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("sub"), 104n],
            [
              sym("=="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("comb")], 4n]], 8n],
              [sym("sym-addr"), "rt_b_add"]
            ]
          ],
          [
            sym("progn"),
            [
              sym("while"),
              [sym("<"), sym("i"), sym("hi")],
              [
                sym("let*"),
                [
                  [
                    sym("el"),
                    sym("val"),
                    [
                      sym("loadx"),
                      sym("val"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 5n]],
                      sym("i"),
                      8n,
                      16n
                    ]
                  ],
                  [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]],
                  [sym("aw"), sym("i64"), [sym("val->i64"), sym("acc")]],
                  [sym("mw"), sym("i64"), [sym("val->i64"), sym("mv")]]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("and"), [sym("or"), sym("aw"), sym("mw")], 7n], 0n],
                  [
                    sym("let-mv"),
                    [[sym("sw"), sym("i64")], [sym("ov"), sym("b1")]],
                    [sym("add-ovf"), sym("aw"), sym("mw")],
                    [
                      sym("if"),
                      sym("ov"),
                      [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]],
                      [sym("set!"), sym("acc"), [sym("i64->val"), sym("sw")]]
                    ]
                  ],
                  [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("ret"), sym("acc")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("sub"), 104n],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("hi")],
            [
              sym("let*"),
              [
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 5n]],
                    sym("i"),
                    8n,
                    16n
                  ]
                ],
                [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]]
              ],
              [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("sub"), 136n],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("hi")],
              [
                sym("let*"),
                [
                  [
                    sym("raw"),
                    sym("i64"),
                    [
                      sym("loadx"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 5n]],
                      sym("i"),
                      8n,
                      16n
                    ]
                  ],
                  [
                    sym("el"),
                    sym("val"),
                    [
                      sym("if"),
                      [sym("=="), [sym("sar"), [sym("shl"), sym("raw"), 3n], 3n], sym("raw")],
                      [sym("fix-word"), [sym("shl"), sym("raw"), 3n]],
                      [sym("call"), "rt_i64_to_val", sym("raw")]
                    ]
                  ],
                  [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]]
                ],
                [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sub"), 248n],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("hi")],
                [
                  sym("let*"),
                  [
                    [
                      sym("el"),
                      sym("val"),
                      [
                        sym("fix-word"),
                        [
                          sym("shl"),
                          [
                            sym("zext"),
                            sym("i64"),
                            [
                              sym("load"),
                              sym("i8"),
                              [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("xs")], 5n], 16n]],
                              sym("i")
                            ]
                          ],
                          3n
                        ]
                      ]
                    ],
                    [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]]
                  ],
                  [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("sub"), 184n],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("hi")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("el"),
                        sym("val"),
                        [
                          sym("fix-word"),
                          [
                            sym("shl"),
                            [
                              sym("sext"),
                              sym("i64"),
                              [
                                sym("loadx"),
                                sym("i32"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 5n]],
                                sym("i"),
                                4n,
                                16n
                              ]
                            ],
                            3n
                          ]
                        ]
                      ],
                      [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]]
                    ],
                    [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("hi")],
                  [
                    sym("let*"),
                    [
                      [sym("el"), sym("val"), [sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("i")]],
                      [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]]
                    ],
                    [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_alloc_vec_nil",
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 33554432n]],
        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("*"), sym("n"), 8n]]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [sym("i"), sym("i64"), 0n]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 104n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [sym("storex"), sym("val"), sym("pp"), sym("i"), 8n, 16n, [null]],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_count_allowed_cpus",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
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
              [sym("val->i64"), [sym("data"), "rt_d_w2p_thread_status"]],
              0n,
              0n
            ]
          ]
        ],
        [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("buf"), sym("ptr"), [sym("alloca"), 4096n]],
            [sym("nr"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), [sym("ptr->i64"), sym("buf")], 4096n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [sym("sys-void"), sym("close"), sym("fd")],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 13n], sym("nr")],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("ptr+"), sym("buf"), sym("i")]]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), sym("p"), 0n], 7812726516167831619n],
                  [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8n]], 1684371311n],
                  [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 12n]], 58n]
                ],
                [
                  sym("let"),
                  [[sym("cnt"), sym("i64"), 0n]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 13n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("nr")],
                    [
                      sym("let*"),
                      [
                        [sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]]],
                        [sym("lc"), sym("i64"), [sym("or"), sym("c"), 32n]]
                      ],
                      [sym("if"), [sym("=="), sym("c"), 10n], [sym("ret"), sym("cnt")]],
                      [
                        sym("if"),
                        [sym("and"), [sym(">="), sym("c"), 48n], [sym("<="), sym("c"), 57n]],
                        [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), [sym("popcnt"), [sym("-"), sym("c"), 48n]]]],
                        [
                          sym("if"),
                          [sym("and"), [sym(">="), sym("lc"), 97n], [sym("<="), sym("lc"), 102n]],
                          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), [sym("popcnt"), [sym("-"), sym("lc"), 87n]]]],
                          [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("c"), 44n], [sym("!="), sym("c"), 9n], [sym("!="), sym("c"), 32n]],
                            [sym("ret"), 0n]
                          ]
                        ]
                      ],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ]
                  ],
                  [sym("ret"), 0n]
                ]
              ]
            ],
            [
              sym("while"),
              [
                sym("and"),
                [sym("<"), sym("i"), sym("nr")],
                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 10n]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_count_online_cpus",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("fd"),
            sym("i64"),
            [sym("sys"), sym("openat"), -100n, [sym("val->i64"), [sym("data"), "rt_d_w2p_cpu_online"]], 0n, 0n]
          ]
        ],
        [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), 4n]],
        [
          sym("let*"),
          [
            [sym("buf"), sym("ptr"), [sym("alloca"), 128n]],
            [sym("nr"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), [sym("ptr->i64"), sym("buf")], 127n]]
          ],
          [sym("sys-void"), sym("close"), sym("fd")],
          [sym("if"), [sym("<="), sym("nr"), 0n], [sym("ret"), 4n]],
          [
            sym("let"),
            [[sym("cnt"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("nr")],
              [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]]]],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("c"), 48n], [sym("<="), sym("c"), 57n]],
                  [
                    sym("let"),
                    [[sym("a"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [
                        sym("and"),
                        [sym("<"), sym("i"), sym("nr")],
                        [sym(">="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48n],
                        [sym("<="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 57n]
                      ],
                      [
                        sym("set!"),
                        sym("a"),
                        [
                          sym("+"),
                          [sym("*"), sym("a"), 10n],
                          [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48n]
                        ]
                      ],
                      [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("<"), sym("i"), sym("nr")],
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 45n]
                      ],
                      [
                        sym("let"),
                        [[sym("b"), sym("i64"), 0n]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
                        [
                          sym("while"),
                          [
                            sym("and"),
                            [sym("<"), sym("i"), sym("nr")],
                            [sym(">="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48n],
                            [sym("<="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 57n]
                          ],
                          [
                            sym("set!"),
                            sym("b"),
                            [
                              sym("+"),
                              [sym("*"), sym("b"), 10n],
                              [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48n]
                            ]
                          ],
                          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                        ],
                        [
                          sym("if"),
                          [sym(">="), sym("b"), sym("a")],
                          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), [sym("+"), [sym("-"), sym("b"), sym("a")], 1n]]]
                        ]
                      ],
                      [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]]
                    ]
                  ],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ]
            ],
            [sym("ret"), [sym("if"), [sym(">"), sym("cnt"), 0n], sym("cnt"), 4n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_worker_count",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ncpu"), sym("i64"), [sym("call"), "rt_w2p_count_allowed_cpus"]]],
        [
          sym("if"),
          [sym("<="), sym("ncpu"), 0n],
          [sym("set!"), sym("ncpu"), [sym("call"), "rt_w2p_count_online_cpus"]]
        ],
        [sym("ret"), [sym("call"), "rt_w2p_pool_cap_of", sym("ncpu")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_nursery_sz",
      null,
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("semi"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]],
          [sym("wsz"), sym("i64"), [sym("if"), [sym("u>"), sym("semi"), 16777216n], 16777216n, sym("semi")]]
        ],
        [sym("if"), [sym("u<"), sym("semi"), 16777216n], [sym("ret"), sym("wsz"), 34n]],
        [
          sym("if"),
          [
            sym("and"),
            [
              sym("=="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
              0n
            ],
            [sym("!="), [sym("call"), "rt_w1s_rlim_inf", 9n], 0n],
            [sym("!="), [sym("call"), "rt_w1s_rlim_inf", 2n], 0n]
          ],
          [sym("ret"), sym("wsz"), 16418n]
        ],
        [sym("ret"), sym("wsz"), 34n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_alloc_scratch",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sc"), sym("i64"), [sym("call"), "rt_perm_alloc", 2672n]]],
        [sym("if"), [sym("=="), sym("sc"), 0n], [sym("ret"), 0n]],
        [
          sym("let-mv"),
          [[sym("ssz0"), sym("i64")], [sym("mfl0"), sym("i64")]],
          [sym("call"), "rt_w2p_pool_nursery_sz"],
          [
            sym("let*"),
            [
              [sym("ssz"), sym("i64"), sym("ssz0")],
              [sym("mfl"), sym("i64"), sym("mfl0")],
              [sym("ns"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("ssz"), 3n, sym("mfl"), -1n, 0n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                [sym("!="), sym("mfl"), 34n]
              ],
              [
                sym("progn"),
                [sym("set!"), sym("ssz"), 16777216n],
                [sym("set!"), sym("mfl"), 34n],
                [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0n, sym("ssz"), 3n, 34n, -1n, 0n]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
              [sym("ret"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("mfl"), 16418n],
              [sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("ssz"), 0n]
            ],
            [
              sym("let"),
              [[sym("os"), sym("i64"), 0n], [sym("oe"), sym("i64"), 0n]],
              [
                sym("if"),
                [sym("=="), sym("mfl"), 16418n],
                [
                  sym("let*"),
                  [
                    [sym("osz"), sym("i64"), [sym("shl"), sym("ssz"), 1n]],
                    [sym("om"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("osz"), 3n, 16418n, -1n, 0n]]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("om"), 0n], [sym("u<="), sym("om"), -4096n]],
                    [
                      sym("progn"),
                      [sym("set!"), sym("os"), sym("om")],
                      [sym("set!"), sym("oe"), [sym("+"), sym("om"), sym("osz")]]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sc")]]],
                [sym("store"), sym("i64"), sym("sp"), 0n, sym("ns")],
                [sym("store"), sym("i64"), sym("sp"), 8n, [sym("+"), sym("ns"), sym("ssz")]],
                [sym("store"), sym("i64"), sym("sp"), 16n, sym("ssz")],
                [sym("store"), sym("i64"), sym("sp"), 24n, sym("os")],
                [sym("store"), sym("i64"), sym("sp"), 32n, sym("oe")],
                [sym("store"), sym("i64"), sym("sp"), 40n, sym("os")],
                [sym("store"), sym("i64"), sym("sp"), 48n, 0n],
                [sym("store"), sym("i64"), sym("sp"), 56n, 0n],
                [sym("store"), sym("i64"), sym("sp"), 64n, sym("ssz")],
                [sym("store"), sym("i64"), sym("sp"), 72n, [sym("+"), sym("sc"), 80n]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2128n]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136n]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2144n]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]], 0n, 0n],
                [sym("ret"), sym("sc")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_reset_scratch",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("sc"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), sym("sc"), 0n], 0n],
          [sym("call-void"), "rt_w2p_sbin_release_all", 0n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("sc"), 56n, 0n],
            [sym("store"), sym("i64"), sym("sc"), 64n, 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), sym("sc"), 72n], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
            [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")]
          ]
        ],
        [sym("store"), sym("i64"), sym("sc"), 104n, 0n],
        [sym("store"), sym("i64"), sym("sc"), 112n, 0n],
        [sym("store"), sym("i64"), sym("sc"), 120n, 0n],
        [sym("store"), sym("i64"), sym("sc"), 128n, 0n],
        [sym("store"), sym("i64"), sym("sc"), 136n, 0n],
        [sym("store"), sym("i64"), sym("sc"), 144n, 0n]
      ],
      [
        sym("let"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
        ],
        [sym("hp-set"), sym("ns")],
        [sym("hl-set"), sym("ne")],
        [sym("tc-store"), sym("old-bump"), sym("os")],
        [sym("tc-store"), sym("remset-count"), 0n],
        [sym("tc-store"), sym("arena-depth"), 0n],
        [sym("tc-store"), sym("arena-base"), 0n],
        [sym("tc-store"), sym("mv-count"), 0n],
        [sym("tc-store"), sym("mv-marker"), 0n],
        [sym("tc-store"), sym("catch-top"), 0n],
        [sym("tc-store"), sym("mv-roots"), 0n, [null]],
        [sym("tc-store"), sym("mv-roots"), 1n, [null]],
        [sym("tc-store"), sym("mv-roots"), 2n, [null]],
        [sym("tc-store"), sym("mv-roots"), 3n, [null]],
        [sym("tc-store"), sym("root-stash"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_enter_steal",
      [[sym("save_buf"), sym("i64")], [sym("is_nest"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sc"), sym("i64"), 0n], [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [
          sym("if"),
          [sym("=="), sym("is_nest"), 0n],
          [
            sym("let"),
            [
              [
                sym("sc0"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [sym("set!"), sym("sc"), sym("sc0")],
            [
              sym("if"),
              [sym("=="), sym("sc"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("sc"), [sym("call"), "rt_w2p_pool_alloc_scratch"]],
                [
                  sym("if"),
                  [sym("=="), sym("sc"), 0n],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
                ],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]],
                  0n,
                  sym("sc")
                ]
              ]
            ]
          ],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("sc"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640n]], 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("sc"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("sc"), [sym("call"), "rt_w2p_pool_alloc_scratch"]],
                [
                  sym("if"),
                  [sym("=="), sym("sc"), 0n],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640n]], 0n, sym("sc")]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("sb"), sym("ptr"), [sym("i64->ptr"), sym("save_buf")]]],
          [sym("store"), sym("i64"), sym("sb"), 0n, [sym("hp-get")]],
          [sym("store"), sym("i64"), sym("sb"), 8n, [sym("hl-get")]],
          [sym("store"), sym("i64"), sym("sb"), 16n, [sym("tc-load"), sym("nursery-start")]],
          [sym("store"), sym("i64"), sym("sb"), 24n, [sym("tc-load"), sym("nursery-end")]],
          [sym("store"), sym("i64"), sym("sb"), 32n, [sym("tc-load"), sym("nursery-size")]],
          [sym("store"), sym("i64"), sym("sb"), 40n, [sym("tc-load"), sym("old-start")]],
          [sym("store"), sym("i64"), sym("sb"), 48n, [sym("tc-load"), sym("old-end")]],
          [sym("store"), sym("i64"), sym("sb"), 56n, [sym("tc-load"), sym("old-bump")]],
          [sym("store"), sym("i64"), sym("sb"), 64n, [sym("tc-load"), sym("old-alt-start")]],
          [sym("store"), sym("i64"), sym("sb"), 72n, [sym("tc-load"), sym("old-alt-end")]],
          [sym("store"), sym("i64"), sym("sb"), 80n, [sym("tc-load"), sym("semi-size")]],
          [sym("store"), sym("i64"), sym("sb"), 88n, [sym("tc-load"), sym("remset-buf")]],
          [sym("store"), sym("i64"), sym("sb"), 96n, [sym("tc-load"), sym("remset-count")]],
          [sym("store"), sym("i64"), sym("sb"), 104n, [sym("tc-load"), sym("remset-cap")]],
          [sym("store"), sym("i64"), sym("sb"), 112n, [sym("tc-load"), sym("arena-base")]],
          [sym("store"), sym("i64"), sym("sb"), 120n, [sym("tc-load"), sym("arena-depth")]],
          [sym("store"), sym("i64"), sym("sb"), 128n, [sym("tc-load"), sym("non-main")]],
          [sym("store"), sym("val"), sym("sb"), 136n, [sym("tc-load"), sym("mv-roots"), 0n]],
          [sym("store"), sym("val"), sym("sb"), 144n, [sym("tc-load"), sym("mv-roots"), 1n]],
          [sym("store"), sym("val"), sym("sb"), 152n, [sym("tc-load"), sym("mv-roots"), 2n]],
          [sym("store"), sym("val"), sym("sb"), 160n, [sym("tc-load"), sym("mv-roots"), 3n]],
          [sym("store"), sym("val"), sym("sb"), 168n, [sym("tc-load"), sym("root-stash")]],
          [sym("store"), sym("i64"), sym("sb"), 176n, [sym("tc-load"), sym("catch-top")]],
          [sym("store"), sym("i64"), sym("sb"), 184n, [sym("tc-load"), sym("mv-count")]],
          [sym("store"), sym("i64"), sym("sb"), 192n, [sym("tc-load"), sym("mv-marker")]],
          [sym("store"), sym("i64"), sym("sb"), 200n, sym("sc")],
          [sym("store"), sym("i64"), sym("sb"), 208n, [sym("tc-load"), sym("sandbox")]],
          [sym("store"), sym("i64"), sym("sb"), 216n, [sym("tc-load"), sym("sb-stack-limit")]],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            224n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            232n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            240n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            248n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2304n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2312n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2320n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2328n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2336n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2344n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2352n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2360n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784n]], 0n]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("sb"),
            2368n,
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792n]], 0n]
          ],
          [sym("store"), sym("i64"), sym("sb"), 2376n, sym("is_nest")],
          [
            sym("let"),
            [[sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
            [
              sym("if"),
              [sym(">"), sym("ad"), 0n],
              [
                sym("let"),
                [[sym("cad"), sym("i64"), [sym("if"), [sym(">"), sym("ad"), 64n], 64n, sym("ad")]]],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("save_buf"), 256n]],
                  [sym("i64->ptr"), [sym("+"), sym("tc"), 63424n]],
                  [sym("shl"), sym("cad"), 5n]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("scp"), sym("ptr"), [sym("i64->ptr"), sym("sc")]]],
            [sym("hp-set"), [sym("load"), sym("i64"), sym("scp"), 0n]],
            [sym("hl-set"), [sym("load"), sym("i64"), sym("scp"), 8n]],
            [sym("tc-store"), sym("nursery-start"), [sym("load"), sym("i64"), sym("scp"), 0n]],
            [sym("tc-store"), sym("nursery-end"), [sym("load"), sym("i64"), sym("scp"), 8n]],
            [sym("tc-store"), sym("nursery-size"), [sym("load"), sym("i64"), sym("scp"), 16n]],
            [sym("tc-store"), sym("old-start"), [sym("load"), sym("i64"), sym("scp"), 24n]],
            [sym("tc-store"), sym("old-end"), [sym("load"), sym("i64"), sym("scp"), 32n]],
            [sym("tc-store"), sym("old-bump"), [sym("load"), sym("i64"), sym("scp"), 40n]],
            [sym("tc-store"), sym("old-alt-start"), 0n],
            [sym("tc-store"), sym("old-alt-end"), 0n],
            [sym("tc-store"), sym("remset-buf"), [sym("load"), sym("i64"), sym("scp"), 48n]],
            [sym("tc-store"), sym("remset-count"), 0n],
            [sym("tc-store"), sym("remset-cap"), [sym("load"), sym("i64"), sym("scp"), 56n]],
            [sym("tc-store"), sym("semi-size"), [sym("load"), sym("i64"), sym("scp"), 64n]],
            [sym("tc-store"), sym("arena-base"), 0n],
            [sym("tc-store"), sym("arena-depth"), 0n],
            [sym("tc-store"), sym("non-main"), 2n],
            [sym("tc-store"), sym("sandbox"), 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n, sym("save_buf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792n]], 0n, 0n],
            [sym("tc-store"), sym("catch-top"), 0n],
            [sym("tc-store"), sym("mv-count"), 0n],
            [sym("tc-store"), sym("mv-marker"), 0n],
            [sym("tc-store"), sym("mv-roots"), 0n, [null]],
            [sym("tc-store"), sym("mv-roots"), 1n, [null]],
            [sym("tc-store"), sym("mv-roots"), 2n, [null]],
            [sym("tc-store"), sym("mv-roots"), 3n, [null]],
            [sym("tc-store"), sym("root-stash"), [null]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_exit_steal",
      [[sym("save_buf"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("sb"), sym("ptr"), [sym("i64->ptr"), sym("save_buf")]],
          [sym("sc"), sym("i64"), [sym("load"), sym("i64"), sym("sb"), 200n]],
          [sym("scp"), sym("ptr"), [sym("i64->ptr"), sym("sc")]],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]], 0n], 0n],
          [sym("call-void"), "rt_w2p_sbin_release_all", 1n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]], 0n, 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]], 0n], 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
            [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
            [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")]
          ]
        ],
        [sym("store"), sym("i64"), sym("scp"), 0n, [sym("tc-load"), sym("nursery-start")]],
        [sym("store"), sym("i64"), sym("scp"), 8n, [sym("tc-load"), sym("nursery-end")]],
        [sym("store"), sym("i64"), sym("scp"), 16n, [sym("tc-load"), sym("nursery-size")]],
        [sym("store"), sym("i64"), sym("scp"), 24n, [sym("tc-load"), sym("old-start")]],
        [sym("store"), sym("i64"), sym("scp"), 32n, [sym("tc-load"), sym("old-end")]],
        [sym("store"), sym("i64"), sym("scp"), 40n, [sym("tc-load"), sym("old-start")]],
        [sym("store"), sym("i64"), sym("scp"), 48n, [sym("tc-load"), sym("remset-buf")]],
        [sym("store"), sym("i64"), sym("scp"), 56n, [sym("tc-load"), sym("remset-cap")]],
        [sym("store"), sym("i64"), sym("scp"), 64n, [sym("tc-load"), sym("semi-size")]],
        [
          sym("let"),
          [
            [sym("sa"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
            [sym("se"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("sa"), 0n],
              [sym("u>"), sym("se"), sym("sa")],
              [sym("!="), sym("sa"), [sym("tc-load"), sym("nursery-start")]],
              [sym("!="), sym("sa"), [sym("tc-load"), sym("old-start")]]
            ],
            [sym("sys-void"), sym("munmap"), sym("sa"), [sym("-"), sym("se"), sym("sa")]]
          ]
        ],
        [sym("hp-set"), [sym("load"), sym("i64"), sym("sb"), 0n]],
        [sym("hl-set"), [sym("load"), sym("i64"), sym("sb"), 8n]],
        [sym("tc-store"), sym("nursery-start"), [sym("load"), sym("i64"), sym("sb"), 16n]],
        [sym("tc-store"), sym("nursery-end"), [sym("load"), sym("i64"), sym("sb"), 24n]],
        [sym("tc-store"), sym("nursery-size"), [sym("load"), sym("i64"), sym("sb"), 32n]],
        [sym("tc-store"), sym("old-start"), [sym("load"), sym("i64"), sym("sb"), 40n]],
        [sym("tc-store"), sym("old-end"), [sym("load"), sym("i64"), sym("sb"), 48n]],
        [sym("tc-store"), sym("old-bump"), [sym("load"), sym("i64"), sym("sb"), 56n]],
        [sym("tc-store"), sym("old-alt-start"), [sym("load"), sym("i64"), sym("sb"), 64n]],
        [sym("tc-store"), sym("old-alt-end"), [sym("load"), sym("i64"), sym("sb"), 72n]],
        [sym("tc-store"), sym("semi-size"), [sym("load"), sym("i64"), sym("sb"), 80n]],
        [sym("tc-store"), sym("remset-buf"), [sym("load"), sym("i64"), sym("sb"), 88n]],
        [sym("tc-store"), sym("remset-count"), [sym("load"), sym("i64"), sym("sb"), 96n]],
        [sym("tc-store"), sym("remset-cap"), [sym("load"), sym("i64"), sym("sb"), 104n]],
        [sym("tc-store"), sym("arena-base"), [sym("load"), sym("i64"), sym("sb"), 112n]],
        [
          sym("let"),
          [[sym("ad"), sym("i64"), [sym("load"), sym("i64"), sym("sb"), 120n]]],
          [sym("tc-store"), sym("arena-depth"), sym("ad")],
          [
            sym("if"),
            [sym(">"), sym("ad"), 0n],
            [
              sym("let"),
              [[sym("cad"), sym("i64"), [sym("if"), [sym(">"), sym("ad"), 64n], 64n, sym("ad")]]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 63424n]],
                [sym("i64->ptr"), [sym("+"), sym("save_buf"), 256n]],
                [sym("shl"), sym("cad"), 5n]
              ]
            ]
          ]
        ],
        [sym("tc-store"), sym("non-main"), [sym("load"), sym("i64"), sym("sb"), 128n]],
        [sym("tc-store"), sym("mv-roots"), 0n, [sym("load"), sym("val"), sym("sb"), 136n]],
        [sym("tc-store"), sym("mv-roots"), 1n, [sym("load"), sym("val"), sym("sb"), 144n]],
        [sym("tc-store"), sym("mv-roots"), 2n, [sym("load"), sym("val"), sym("sb"), 152n]],
        [sym("tc-store"), sym("mv-roots"), 3n, [sym("load"), sym("val"), sym("sb"), 160n]],
        [sym("tc-store"), sym("root-stash"), [sym("load"), sym("val"), sym("sb"), 168n]],
        [sym("tc-store"), sym("catch-top"), [sym("load"), sym("i64"), sym("sb"), 176n]],
        [sym("tc-store"), sym("mv-count"), [sym("load"), sym("i64"), sym("sb"), 184n]],
        [sym("tc-store"), sym("mv-marker"), [sym("load"), sym("i64"), sym("sb"), 192n]],
        [sym("tc-store"), sym("sandbox"), [sym("load"), sym("i64"), sym("sb"), 208n]],
        [sym("tc-store"), sym("sb-stack-limit"), [sym("load"), sym("i64"), sym("sb"), 216n]],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 224n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 432n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 232n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69648n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 240n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69696n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 248n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69704n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2304n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69712n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2312n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69720n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2320n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69752n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2328n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69760n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2336n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69768n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2344n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69776n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2352n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69784n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2360n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("+"), sym("tc"), 69792n]],
          0n,
          [sym("load"), sym("i64"), sym("sb"), 2368n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_enc_out",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), [sym("and"), sym("w"), 7n], 0n], [sym("=="), sym("w"), 7n]],
          [sym("ret"), sym("w")]
        ],
        [
          sym("let-mv"),
          [[sym("m"), sym("i64")], [sym("st"), sym("i64")]],
          [sym("call"), "rt_w2p_xfer_pack", sym("v")],
          [sym("if"), [sym("=="), sym("m"), 0n], [sym("call-void"), "rt_w2p_xfer_raise", sym("st")]],
          [sym("ret"), [sym("or"), sym("m"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_dec_out",
      [[sym("enc"), sym("i64")], [sym("keep"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("or"), [sym("=="), [sym("and"), sym("enc"), 7n], 0n], [sym("=="), sym("enc"), 7n]],
        [sym("ret"), [sym("i64->val"), sym("enc")]]
      ],
      [
        sym("let*"),
        [
          [sym("msg"), sym("i64"), [sym("and"), sym("enc"), -8n]],
          [sym("v"), sym("val"), [sym("call"), "rt_w2p_xfer_unpack", sym("msg")]]
        ],
        [sym("if"), [sym("=="), sym("keep"), 0n], [sym("call-void"), "rt_w2p_msg_free", sym("msg")]],
        [sym("ret"), sym("v")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_check_traps",
      [
        [sym("out_arr"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("free_job"), sym("i64")],
        [sym("job"), sym("i64")],
        [sym("lock_addr"), sym("i64")]
      ],
      sym("->"),
      null,
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("found"), sym("i64"), -1n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let"),
            [
              [
                sym("e"),
                sym("i64"),
                [
                  sym("load-acq"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("out_arr"), [sym("shl"), sym("i"), 3n]]],
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("e"), 7n], 3n],
              [sym("progn"), [sym("set!"), sym("found"), sym("i")], [sym("break")]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("if"), [sym("<"), sym("found"), 0n], [sym("ret")]],
        [
          sym("let"),
          [
            [
              sym("err_enc"),
              sym("i64"),
              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_arr")], sym("found"), 8n, 0n]
            ],
            [sym("j"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("n")],
            [
              sym("if"),
              [sym("!="), sym("j"), sym("found")],
              [
                sym("let"),
                [
                  [
                    sym("e"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_arr")], sym("j"), 8n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), [sym("and"), sym("e"), 7n], 1n],
                    [sym("=="), [sym("and"), sym("e"), 7n], 3n]
                  ],
                  [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("e"), -8n]]
                ]
              ]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("free_job"), 0n],
            [
              sym("sys-void"),
              sym("munmap"),
              sym("job"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("lock_addr"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2p_tc_lock_clr", 12n],
              [sym("call-void"), "rt_spin_unlock", sym("lock_addr")]
            ]
          ],
          [
            sym("let"),
            [
              [sym("one"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("tcr"), sym("i64"), [sym("tc-load"), sym("base")]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("one")], 0n, sym("err_enc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69656n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69664n]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69672n]], 0n, sym("one")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69680n]], 0n, 1n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69688n]], 0n, 0n]
          ],
          [
            sym("let*"),
            [
              [sym("err_msg"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("err_enc"), 0n]],
              [sym("_clr"), sym("i64"), [sym("call"), "rt_w2p_pool_rec_clear"]],
              [
                sym("emsg"),
                sym("val"),
                [
                  sym("if"),
                  [sym("=="), [sym("and"), [sym("val->i64"), sym("err_msg")], 7n], 2n],
                  sym("err_msg"),
                  [sym("call"), "rt_b_format_sexp", sym("err_msg")]
                ]
              ],
              [sym("av"), sym("ptr"), [sym("alloca"), 8n]]
            ],
            [sym("store"), sym("val"), sym("av"), 0n, sym("emsg")],
            [sym("call-void"), "rt_b_error", 1n, sym("av")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_rec_clear",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69656n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69664n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69672n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69680n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69688n]], 0n, 0n],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_prep_job",
      [[sym("kind"), sym("i64")], [sym("n"), sym("i64")], [sym("lock_to_unlk"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("j"), sym("i64"), 0n],
          [sym("in_a"), sym("i64"), 0n],
          [sym("out_a"), sym("i64"), 0n],
          [sym("mbytes"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("<="), sym("n"), 126n],
          [
            sym("progn"),
            [sym("set!"), sym("j"), [sym("sym-addr"), "rt_pool_l0_inline_job"]],
            [sym("set!"), sym("in_a"), [sym("+"), sym("j"), 64n]],
            [sym("set!"), sym("out_a"), [sym("+"), sym("j"), 1088n]]
          ],
          [
            sym("progn"),
            [
              sym("if"),
              [sym("u>"), sym("n"), 1048576n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("lock_to_unlk"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 4n],
                    [sym("call-void"), "rt_spin_unlock", sym("lock_to_unlk")]
                  ]
                ],
                [sym("call-void"), "rt_prim_oob"],
                [sym("ret"), 0n]
              ]
            ],
            [sym("set!"), sym("mbytes"), [sym("and"), [sym("+"), [sym("shl"), sym("n"), 4n], 4159n], -4096n]],
            [sym("set!"), sym("j"), [sym("sys"), sym("mmap"), 0n, sym("mbytes"), 3n, 34n, -1n, 0n]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("j"), 0n], [sym("u>"), sym("j"), -4096n]],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("lock_to_unlk"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 4n],
                    [sym("call-void"), "rt_spin_unlock", sym("lock_to_unlk")]
                  ]
                ],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                [sym("ret"), 0n]
              ]
            ],
            [sym("set!"), sym("in_a"), [sym("+"), sym("j"), 64n]],
            [sym("set!"), sym("out_a"), [sym("+"), sym("in_a"), [sym("shl"), sym("n"), 3n]]]
          ]
        ],
        [
          sym("let"),
          [[sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("j")]]],
          [sym("store"), sym("i64"), sym("jp"), 0n, sym("kind")],
          [sym("store"), sym("i64"), sym("jp"), 8n, sym("n")],
          [sym("store"), sym("i64"), sym("jp"), 16n, 0n],
          [sym("store"), sym("i64"), sym("jp"), 24n, 0n],
          [sym("store"), sym("i64"), sym("jp"), 32n, sym("in_a")],
          [sym("store"), sym("i64"), sym("jp"), 40n, sym("out_a")],
          [sym("store"), sym("i64"), sym("jp"), 48n, sym("mbytes")],
          [sym("store"), sym("val"), sym("jp"), 56n, [null]],
          [
            sym("memset"),
            [sym("i64->ptr"), sym("out_a")],
            [sym("trunc"), sym("i8"), 0n],
            [sym("shl"), sym("n"), 3n]
          ],
          [sym("ret"), sym("j")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_enc_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]]],
          [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40n]],
          [
            sym("is_err"),
            sym("i64"),
            [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 48n]], 3n]
          ],
          [sym("enc_box"), sym("val"), [sym("load"), sym("val"), sym("sp"), 56n]],
          [sym("enc"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("is_err"), 0n],
          [sym("set!"), sym("enc"), [sym("call"), "rt_w2p_pool_enc_out", sym("payload")]],
          [
            sym("let-mv"),
            [[sym("e"), sym("i64")], [sym("eok"), sym("i64")]],
            [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), 1n],
            [sym("set!"), sym("enc"), sym("e")]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("enc_box")], 5n]],
          16n,
          sym("enc")
        ],
        [sym("ret"), [sym("true")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_is_ok_sym",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 3n], [sym("ret"), 0n]],
        [
          sym("let*"),
          [
            [sym("sn"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3n]], 8n]],
            [sym("sw"), sym("i64"), [sym("val->i64"), sym("sn")]]
          ],
          [sym("if"), [sym("!="), [sym("and"), sym("sw"), 7n], 2n], [sym("ret"), 0n]],
          [
            sym("let"),
            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2n]]]],
            [sym("if"), [sym("!="), [sym("load"), sym("i64"), sym("sp"), 8n], 2n], [sym("ret"), 0n]],
            [
              sym("ret"),
              [
                sym("select"),
                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("sp"), 16n]], 27503n],
                1n,
                0n
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_try_enc_opt",
      [[sym("payload"), sym("val")], [sym("is_err"), sym("i64")], [sym("allow_small"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [
        sym("if"),
        [sym("=="), sym("is_err"), 0n],
        [
          sym("let"),
          [[sym("pw"), sym("i64"), [sym("val->i64"), sym("payload")]]],
          [
            sym("if"),
            [sym("or"), [sym("=="), [sym("and"), sym("pw"), 7n], 0n], [sym("=="), sym("pw"), 7n]],
            [sym("ret"), sym("pw"), 1n]
          ]
        ]
      ],
      [
        sym("let-mv"),
        [[sym("msg"), sym("i64")], [sym("st"), sym("i64")]],
        [sym("call"), "rt_w2p_xfer_pack_opt", sym("payload"), sym("allow_small")],
        [
          sym("if"),
          [sym("!="), sym("msg"), 0n],
          [sym("ret"), [sym("or"), sym("msg"), [sym("if"), [sym("=="), sym("is_err"), 0n], 1n, 3n]], 1n]
        ],
        [sym("if"), [sym("=="), sym("st"), 2n], [sym("ret"), 3n, 0n]],
        [
          sym("let"),
          [[sym("why"), sym("val"), [sym("call"), "rt_w2p_xfer_fail_msg", sym("st")]]],
          [
            sym("let-mv"),
            [[sym("fmsg"), sym("i64")], [sym("fst"), sym("i64")]],
            [sym("call"), "rt_w2p_xfer_pack_opt", sym("why"), sym("allow_small")],
            [sym("ret"), [sym("or"), sym("fmsg"), 3n], 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_try_enc",
      [[sym("payload"), sym("val")], [sym("is_err"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("tailcall"), "rt_w2p_pool_try_enc_opt", sym("payload"), sym("is_err"), 0n]
    ],
    [
      sym("routine"),
      "rt_pool_exec_task",
      [[sym("job"), sym("i64")], [sym("idx"), sym("i64")]],
      sym("->"),
      null,
      [
        sym("let*"),
        [
          [sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]],
          [sym("kind"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 0n]],
          [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 32n]],
          [sym("wclo"), sym("val"), [null]]
        ],
        [
          sym("if"),
          [sym("=="), sym("kind"), 0n],
          [
            sym("let"),
            [
              [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("jp"), 56n]],
              [
                sym("el"),
                sym("val"),
                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8n, 0n]
              ]
            ],
            [
              sym("set!"),
              sym("wclo"),
              [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_apply1_entry"], 0n, 2n, [null]]
            ],
            [
              sym("store"),
              sym("val"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
              40n,
              sym("fn")
            ],
            [
              sym("store"),
              sym("val"),
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
              48n,
              sym("el")
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("kind"), 1n],
            [
              sym("set!"),
              sym("wclo"),
              [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8n, 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("kind"), 3n],
              [
                sym("let*"),
                [
                  [
                    sym("bounds"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8n, 0n]
                  ],
                  [sym("lo"), sym("i64"), [sym("shr"), sym("bounds"), 32n]],
                  [sym("hi"), sym("i64"), [sym("and"), sym("bounds"), 4294967295n]],
                  [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("jp"), 56n]],
                  [sym("vv"), sym("val"), [sym("load"), sym("val"), sym("jp"), 24n]]
                ],
                [
                  sym("set!"),
                  sym("wclo"),
                  [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_pmap_chunk_entry"], 0n, 4n, [null]]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  40n,
                  sym("fn")
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  48n,
                  sym("vv")
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  56n,
                  [sym("fix-word"), [sym("shl"), sym("lo"), 3n]]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  64n,
                  [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]
                ]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("bounds"),
                    sym("i64"),
                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8n, 0n]
                  ],
                  [sym("lo"), sym("i64"), [sym("shr"), sym("bounds"), 32n]],
                  [sym("hi"), sym("i64"), [sym("and"), sym("bounds"), 4294967295n]],
                  [sym("mfn"), sym("val"), [sym("load"), sym("val"), sym("jp"), 56n]],
                  [sym("ctxp"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("jp"), 24n]]],
                  [sym("xs"), sym("val"), [sym("load"), sym("val"), sym("ctxp"), 0n]],
                  [sym("comb"), sym("val"), [sym("load"), sym("val"), sym("ctxp"), 8n]],
                  [sym("init_v"), sym("val"), [sym("load"), sym("val"), sym("ctxp"), 16n]]
                ],
                [
                  sym("set!"),
                  sym("wclo"),
                  [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_pfold_chunk_entry"], 0n, 6n, [null]]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  40n,
                  sym("mfn")
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  48n,
                  sym("comb")
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  56n,
                  sym("init_v")
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  64n,
                  sym("xs")
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  72n,
                  [sym("fix-word"), [sym("shl"), sym("lo"), 3n]]
                ],
                [
                  sym("store"),
                  sym("val"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
                  80n,
                  [sym("fix-word"), [sym("shl"), sym("hi"), 3n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("res"), sym("val"), [sym("call-rt"), "rt_b_xa_try", sym("wclo")]],
            [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5n]]],
            [sym("tag"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
            [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24n]],
            [
              sym("is_err"),
              sym("i64"),
              [sym("if"), [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0n], 0n, 1n]
            ],
            [sym("pw"), sym("i64"), [sym("val->i64"), sym("payload")]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), sym("is_err"), 0n],
              [sym("or"), [sym("=="), [sym("and"), sym("pw"), 7n], 0n], [sym("=="), sym("pw"), 7n]]
            ],
            [
              sym("let"),
              [[sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]]],
              [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("out_a"), [sym("shl"), sym("idx"), 3n]]],
                0n,
                sym("pw")
              ],
              [sym("call-void"), "rt_w2p_pool_reset_scratch"]
            ],
            [
              sym("let-mv"),
              [[sym("enc"), sym("i64")], [sym("eok"), sym("i64")]],
              [sym("call"), "rt_w2p_pool_try_enc_opt", sym("payload"), sym("is_err"), 1n],
              [
                sym("let"),
                [[sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]]],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("+"), sym("out_a"), [sym("shl"), sym("idx"), 3n]]],
                  0n,
                  sym("enc")
                ]
              ],
              [sym("call-void"), "rt_w2p_pool_reset_scratch"]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_fut_release_blk",
      [[sym("blk"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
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
              [sym("and"), [sym("!="), [sym("and"), sym("enc"), 7n], 0n], [sym("!="), sym("enc"), 7n]],
              [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("enc"), -8n]]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("blk")],
              8n,
              [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16n, 0n],
            [sym("call-void"), "rt_w2p_msg_free", sym("blk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_fut_build_clo",
      [[sym("blk"), sym("i64")], [sym("clear_env_first"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
          [
            sym("env_msg"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("clear_env_first"), 0n],
              [sym("xchg"), sym("i64"), sym("bp"), 32n, 0n],
              [sym("load"), sym("i64"), sym("bp"), 32n]
            ]
          ],
          [sym("env_lst"), sym("val"), [null]]
        ],
        [
          sym("if"),
          [sym("!="), sym("env_msg"), 0n],
          [
            sym("let"),
            [[sym("ev"), sym("val"), [sym("call"), "rt_w2p_xfer_unpack", sym("env_msg")]]],
            [
              sym("if"),
              [sym("=="), sym("clear_env_first"), 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32n, 0n]
            ],
            [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")],
            [sym("set!"), sym("env_lst"), sym("ev")]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("bp2"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
            [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), sym("bp2"), 8n]],
            [sym("ar"), sym("i64"), [sym("load"), sym("i64"), sym("bp2"), 16n]],
            [sym("nenv"), sym("i64"), [sym("load"), sym("i64"), sym("bp2"), 24n]],
            [
              sym("sv"),
              sym("val"),
              [
                sym("if"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("env_lst")], 7n], 1n],
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("env_lst")], 1n]], 8n],
                [null]
              ]
            ],
            [
              sym("clo"),
              sym("val"),
              [sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
            ],
            [
              sym("cur"),
              sym("val"),
              [
                sym("if"),
                [sym("=="), [sym("and"), [sym("val->i64"), sym("env_lst")], 7n], 1n],
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("env_lst")], 1n]], 16n],
                [null]
              ]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nenv")],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
              [
                sym("let"),
                [
                  [
                    sym("ev"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                  ],
                  [
                    sym("nx"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                  ]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("clo")], 4n], [sym("+"), 40n, [sym("*"), sym("i"), 8n]]],
                  [sym("val->i64"), sym("ev")]
                ],
                [sym("set!"), sym("cur"), sym("nx")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("ret"), sym("clo")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_fut_run_entry",
      null,
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("self"), sym("val"), [sym("clo-self")]],
          [
            sym("blk"),
            sym("i64"),
            [
              sym("val->i64"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4n]], 40n]
            ]
          ],
          [sym("clo"), sym("val"), [sym("call"), "rt_w2p_fut_build_clo", sym("blk"), 0n]]
        ],
        [sym("ret"), [sym("call-rt"), "rt_call_clo", sym("clo"), 0n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pool_exec_future",
      [[sym("blk"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("wclo"),
            sym("val"),
            [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_fut_run_entry"], 0n, 1n, [null]]
          ]
        ],
        [
          sym("store"),
          sym("val"),
          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4n]],
          40n,
          [sym("i64->val"), sym("blk")]
        ],
        [
          sym("let*"),
          [
            [sym("res"), sym("val"), [sym("call"), "rt_w2p_try_fresh_arena", sym("wclo")]],
            [sym("left"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32n, 0n]]
          ],
          [sym("if"), [sym("!="), sym("left"), 0n], [sym("call-void"), "rt_w2p_msg_free", sym("left")]],
          [
            sym("let*"),
            [
              [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5n]]],
              [sym("tag"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16n]],
              [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24n]],
              [
                sym("is_err"),
                sym("i64"),
                [sym("if"), [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0n], 0n, 1n]
              ]
            ],
            [
              sym("let-mv"),
              [[sym("enc"), sym("i64")], [sym("eok"), sym("i64")]],
              [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), sym("is_err")],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("is_err"), 0n], [sym("!="), sym("eok"), 0n]],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n, sym("enc")],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n, 2n],
                  [sym("sys-void"), sym("futex"), sym("blk"), 129n, 2147483647n, 0n, 0n, 0n],
                  [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                  [sym("ret"), sym("payload")]
                ],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n, sym("enc")],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n, 3n],
                  [sym("sys-void"), sym("futex"), sym("blk"), 129n, 2147483647n, 0n, 0n, 0n],
                  [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                  [sym("ret"), sym("payload")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_exec_future_inline_try",
      [[sym("blk"), sym("i64")], [sym("prev_blk"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("clo"), sym("val"), [sym("call"), "rt_w2p_fut_build_clo", sym("blk"), 0n]],
          [sym("payload"), sym("val"), [sym("call"), "rt_call_clo_task", sym("clo"), 0n, 0n]]
        ],
        [
          sym("let-mv"),
          [[sym("enc"), sym("i64")], [sym("eok"), sym("i64")]],
          [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69696n]],
            0n,
            sym("prev_blk")
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 72n, 0n],
          [
            sym("if"),
            [sym("!="), sym("eok"), 0n],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n, sym("enc")],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n, 2n],
              [sym("sys-void"), sym("futex"), sym("blk"), 129n, 2147483647n, 0n, 0n, 0n],
              [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
              [sym("ret"), sym("payload")]
            ],
            [
              sym("progn"),
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n, sym("enc")],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n, 3n],
              [sym("sys-void"), sym("futex"), sym("blk"), 129n, 2147483647n, 0n, 0n, 0n],
              [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
              [sym("ret"), sym("payload")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pool_worker_entry",
      [[sym("arg"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("l0_gen_seen"), sym("i64"), 0n],
          [
            sym("trim_gen"),
            sym("i64"),
            [sym("if"), [sym("!="), [sym("tc-load"), sym("old-start")], 0n], 0n, -1n]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("impl"),
            [sym("static"), [sym("progn")]],
            [
              sym("linux"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n],
                  0n
                ],
                [sym("break")]
              ]
            ],
            [
              sym("android"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n],
                  0n
                ],
                [sym("break")]
              ]
            ],
            [
              sym("apple"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n],
                  0n
                ],
                [sym("break")]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("l0_gen"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0n]
              ],
              [sym("did_work"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("!="), sym("l0_gen"), sym("l0_gen_seen")],
              [
                sym("let"),
                [
                  [
                    sym("j0"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0n]
                  ]
                ],
                [sym("set!"), sym("l0_gen_seen"), sym("l0_gen")],
                [
                  sym("if"),
                  [sym("!="), sym("j0"), 0n],
                  [
                    sym("let"),
                    [[sym("jn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 8n]]],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [
                        sym("let"),
                        [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("j0")], 16n, 1n]]],
                        [sym("if"), [sym("u>="), sym("idx"), sym("jn")], [sym("break")]],
                        [sym("call-void"), "rt_pool_exec_task", sym("j0"), sym("idx")],
                        [sym("set!"), sym("did_work"), 1n]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("done_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]]],
                        [sym("prev"), sym("i64"), [sym("xadd"), sym("i64"), sym("done_p"), 0n, 1n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("u>="),
                          [sym("+"), sym("prev"), 1n],
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                        ],
                        [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l0_done"], 129n, 2147483647n, 0n, 0n, 0n]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("j1"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("j1"), 0n],
                [
                  sym("progn"),
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0n, 1n],
                  [
                    sym("let"),
                    [
                      [
                        sym("j1b"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("j1b"), 0n],
                      [
                        sym("let"),
                        [[sym("jn1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1b")], 8n]]],
                        [
                          sym("while"),
                          [sym("=="), 1n, 1n],
                          [
                            sym("let"),
                            [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("j1b")], 16n, 1n]]],
                            [sym("if"), [sym("u>="), sym("idx"), sym("jn1")], [sym("break")]],
                            [sym("call-void"), "rt_pool_exec_task", sym("j1b"), sym("idx")],
                            [sym("set!"), sym("did_work"), 1n],
                            [
                              sym("let"),
                              [
                                [
                                  sym("p1"),
                                  sym("i64"),
                                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0n, 1n]
                                ]
                              ],
                              [
                                sym("if"),
                                [sym("u>="), [sym("+"), sym("p1"), 1n], sym("jn1")],
                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 129n, 2147483647n, 0n, 0n, 0n]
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
                      [
                        sym("hp"),
                        sym("i64"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0n, -1n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("hp"), 1n],
                      [
                        sym("sys-void"),
                        sym("futex"),
                        [sym("sym-addr"), "rt_pool_l1_helpers"],
                        129n,
                        2147483647n,
                        0n,
                        0n,
                        0n
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("ring"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("ring"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("hd"),
                      sym("i64"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0n]
                    ],
                    [
                      sym("tl"),
                      sym("i64"),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0n]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("hd"), sym("tl")],
                    [
                      sym("let"),
                      [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]], [sym("blk"), sym("i64"), 0n]],
                      [sym("call-void"), "rt_spin_lock", sym("flk")],
                      [sym("call-void"), "rt_w2p_tc_lock_set", 32n],
                      [
                        sym("let"),
                        [
                          [
                            sym("hd2"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0n]
                          ],
                          [
                            sym("tl2"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("hd2"), sym("tl2")],
                          [
                            sym("progn"),
                            [
                              sym("set!"),
                              sym("blk"),
                              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("ring")], [sym("and"), sym("hd2"), 255n], 8n, 0n]
                            ],
                            [
                              sym("store-rel"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]],
                              0n,
                              [sym("+"), sym("hd2"), 1n]
                            ]
                          ]
                        ]
                      ],
                      [sym("call-void"), "rt_w2p_tc_lock_clr", 32n],
                      [sym("call-void"), "rt_spin_unlock", sym("flk")],
                      [
                        sym("if"),
                        [sym("!="), sym("blk"), 0n],
                        [
                          sym("let-mv"),
                          [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                          [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n, 0n, 1n],
                          [
                            sym("if"),
                            sym("ok"),
                            [
                              sym("progn"),
                              [sym("call"), "rt_pool_exec_future", sym("blk")],
                              [sym("call-void"), "rt_w2p_pool_reset_scratch"],
                              [sym("set!"), sym("did_work"), 1n]
                            ],
                            [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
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
              [sym("=="), sym("did_work"), 0n],
              [
                sym("let"),
                [[sym("sp"), sym("i64"), 0n], [sym("got_w"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("sp"), 256n],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0n],
                      sym("l0_gen_seen")
                    ],
                    [sym("progn"), [sym("set!"), sym("got_w"), 1n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0n],
                      0n
                    ],
                    [sym("progn"), [sym("set!"), sym("got_w"), 1n], [sym("break")]]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("r2"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("r2"), 0n],
                        [
                          sym("!="),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0n],
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0n]
                        ]
                      ],
                      [sym("progn"), [sym("set!"), sym("got_w"), 1n], [sym("break")]]
                    ]
                  ],
                  [sym("spin-hint")],
                  [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("got_w"), 0n],
                  [
                    sym("set!"),
                    sym("trim_gen"),
                    [sym("call"), "rt_w2p_pool_park_trim", sym("trim_gen"), sym("l0_gen_seen")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("got_w"), 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("ws2"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [
                          sym("=="),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0n],
                          sym("l0_gen_seen")
                        ],
                        [
                          sym("=="),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0n],
                          0n
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("r3"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), sym("r3"), 0n],
                            [
                              sym("=="),
                              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0n],
                              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0n]
                            ]
                          ],
                          [
                            sym("impl"),
                            [
                              sym("static"),
                              [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128n, sym("ws2"), 0n, 0n, 0n]
                            ],
                            [
                              sym("linux"),
                              [
                                sym("if"),
                                [
                                  sym("=="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n],
                                  0n
                                ],
                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128n, sym("ws2"), 0n, 0n, 0n]
                              ]
                            ],
                            [
                              sym("android"),
                              [
                                sym("if"),
                                [
                                  sym("=="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n],
                                  0n
                                ],
                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128n, sym("ws2"), 0n, 0n, 0n]
                              ]
                            ],
                            [
                              sym("apple"),
                              [
                                sym("if"),
                                [
                                  sym("=="),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n],
                                  0n
                                ],
                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128n, sym("ws2"), 0n, 0n, 0n]
                              ]
                            ],
                            [
                              sym("portable"),
                              [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128n, sym("ws2"), 0n, 0n, 0n]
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
      "rt_w2p_pool_init_abort",
      [[sym("spawned"), sym("i64")], [sym("plk"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("store-rel"),
        sym("i64"),
        [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
        0n,
        sym("spawned")
      ],
      [
        sym("if"),
        [sym(">"), sym("spawned"), 0n],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]],
          0n,
          [sym("or"), 1n, [sym("shl"), sym("spawned"), 8n]]
        ]
      ],
      [sym("call-void"), "rt_spin_unlock", sym("plk")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
    ],
    [
      sym("routine"),
      "rt_pool_ensure_init",
      null,
      sym("->"),
      null,
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [[sym("plk"), sym("i64"), [sym("sym-addr"), "rt_pool_lock"]]],
        [sym("call-void"), "rt_spin_lock", sym("plk")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
            0n
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("plk")], [sym("ret")]]
        ],
        [
          sym("let-mv"),
          [[sym("wsz0"), sym("i64")], [sym("mfl0"), sym("i64")]],
          [sym("call"), "rt_w2p_pool_nursery_sz"],
          [
            sym("let*"),
            [
              [sym("cap"), sym("i64"), [sym("call"), "rt_w2p_pool_worker_count"]],
              [sym("nw"), sym("i64"), [sym("if"), [sym(">"), sym("cap"), 7n], 7n, sym("cap")]],
              [
                sym("nid"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
              ],
              [sym("descs"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 280n]]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("store-rel"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
              0n,
              sym("nw")
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("nw")],
              [
                sym("let"),
                [[sym("blk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2228224n, 3n, 34n, -1n, 0n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("blk"), 0n], [sym("u>"), sym("blk"), -4096n]],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("i")],
                      [
                        sym("let*"),
                        [
                          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40n]]]],
                          [sym("kb"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0n]],
                          [sym("kn"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 8n]],
                          [sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 16n]],
                          [sym("ko"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 24n]],
                          [sym("ke"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 32n]]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("ko"), 0n], [sym("u>"), sym("ke"), sym("ko")]],
                          [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        [sym("sys-void"), sym("munmap"), sym("kb"), 2228224n]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("call-void"), "rt_w2p_pool_init_abort", 0n, sym("plk")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("sys"), sym("mprotect"), sym("blk"), 4096n, 0n], 0n],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), 0n]],
                    [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("i")],
                      [
                        sym("let*"),
                        [
                          [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40n]]]],
                          [sym("kb"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0n]],
                          [sym("kn"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 8n]],
                          [sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 16n]],
                          [sym("ko"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 24n]],
                          [sym("ke"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 32n]]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("ko"), 0n], [sym("u>"), sym("ke"), sym("ko")]],
                          [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        [sym("sys-void"), sym("munmap"), sym("kb"), 2228224n]
                      ],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("call-void"), "rt_w2p_pool_init_abort", 0n, sym("plk")]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("wsz"), sym("i64"), sym("wsz0")],
                    [sym("mfl"), sym("i64"), sym("mfl0")],
                    [sym("ns"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("wsz"), 3n, sym("mfl"), -1n, 0n]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                      [sym("!="), sym("mfl"), 34n]
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("wsz"), 16777216n],
                      [sym("set!"), sym("mfl"), 34n],
                      [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0n, sym("wsz"), 3n, 34n, -1n, 0n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                    [
                      sym("let"),
                      [[sym("k"), sym("i64"), 0n]],
                      [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
                      [
                        sym("while"),
                        [sym("<"), sym("k"), sym("i")],
                        [
                          sym("let*"),
                          [
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40n]]]],
                            [sym("kb"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0n]],
                            [sym("kn"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 8n]],
                            [sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 16n]],
                            [sym("ko"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 24n]],
                            [sym("ke"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 32n]]
                          ],
                          [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("ko"), 0n], [sym("u>"), sym("ke"), sym("ko")]],
                            [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                          ],
                          [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                          [sym("sys-void"), sym("munmap"), sym("kb"), 2228224n]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ],
                      [sym("call-void"), "rt_w2p_pool_init_abort", 0n, sym("plk")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("mfl"), 16418n],
                    [sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("wsz"), 0n]
                  ],
                  [
                    sym("let"),
                    [[sym("os"), sym("i64"), 0n], [sym("oe"), sym("i64"), 0n]],
                    [
                      sym("if"),
                      [sym("=="), sym("mfl"), 16418n],
                      [
                        sym("let*"),
                        [
                          [sym("osz"), sym("i64"), [sym("shl"), sym("wsz"), 1n]],
                          [sym("om"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("osz"), 3n, 16418n, -1n, 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym(">"), sym("om"), 0n], [sym("u<="), sym("om"), -4096n]],
                          [
                            sym("progn"),
                            [sym("set!"), sym("os"), sym("om")],
                            [sym("set!"), sym("oe"), [sym("+"), sym("om"), sym("osz")]]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]],
                        [sym("tc"), sym("i64"), [sym("+"), sym("blk"), 2097152n]],
                        [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40n]]]]
                      ],
                      [sym("store"), sym("i64"), sym("tp"), 0n, sym("tc")],
                      [
                        sym("store"),
                        sym("i64"),
                        sym("tp"),
                        8n,
                        [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("lid"), 4294967295n]]
                      ],
                      [sym("store"), sym("i64"), sym("tp"), 16n, sym("ns")],
                      [sym("store"), sym("i64"), sym("tp"), 24n, [sym("+"), sym("ns"), sym("wsz")]],
                      [sym("store"), sym("i64"), sym("tp"), 32n, sym("wsz")],
                      [sym("store"), sym("i64"), sym("tp"), 40n, sym("os")],
                      [sym("store"), sym("i64"), sym("tp"), 48n, sym("oe")],
                      [sym("store"), sym("i64"), sym("tp"), 56n, sym("os")],
                      [sym("store"), sym("i64"), sym("tp"), 64n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 72n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 80n, sym("wsz")],
                      [sym("store"), sym("i64"), sym("tp"), 120n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 136n, 0n],
                      [sym("store"), sym("val"), sym("tp"), 232n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 240n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 248n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 256n, [null]],
                      [sym("store"), sym("i64"), sym("tp"), 272n, 2n],
                      [sym("store"), sym("i64"), sym("tp"), 504n, [sym("+"), sym("blk"), 131072n]],
                      [sym("store"), sym("val"), sym("tp"), 65480n, [null]],
                      [sym("store"), sym("i64"), sym("tp"), 69648n, 0n],
                      [sym("store"), sym("i64"), sym("dp"), 0n, sym("blk")],
                      [sym("store"), sym("i64"), sym("dp"), 8n, sym("ns")],
                      [sym("store"), sym("i64"), sym("dp"), 16n, sym("wsz")],
                      [sym("store"), sym("i64"), sym("dp"), 24n, sym("os")],
                      [sym("store"), sym("i64"), sym("dp"), 32n, sym("oe")]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("set!"), sym("i"), 0n],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("nw")],
              [
                sym("impl"),
                [
                  sym("apple"),
                  [
                    sym("let*"),
                    [
                      [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40n]]]],
                      [sym("blk"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0n]],
                      [sym("tc"), sym("i64"), [sym("+"), sym("blk"), 2097152n]],
                      [sym("hout"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                      [
                        sym("tid"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_pal_thread_spawn_tc_lib",
                          [sym("sym-addr"), "rt_pool_worker_entry"],
                          0n,
                          sym("tc"),
                          sym("hout"),
                          0n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym(">="), sym("tid"), 0n],
                        [
                          sym("!="),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
                          0n
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("ep"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("i"), 4n]]]
                          ]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          sym("ep"),
                          0n,
                          [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout")], 0n], [sym("shl"), 1n, 63n]]
                        ],
                        [sym("store"), sym("i64"), sym("ep"), 8n, sym("tc")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("tid"), 0n],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), sym("i")]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("nw")],
                          [
                            sym("let*"),
                            [
                              [sym("dp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40n]]]],
                              [sym("kb"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 0n]],
                              [sym("kn"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 8n]],
                              [sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 16n]],
                              [sym("ko"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 24n]],
                              [sym("ke"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 32n]]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("!="), sym("ko"), 0n], [sym("u>"), sym("ke"), sym("ko")]],
                              [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                            [sym("sys-void"), sym("munmap"), sym("kb"), 2228224n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                      ]
                    ]
                  ]
                ],
                [
                  sym("android"),
                  [
                    sym("let*"),
                    [
                      [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40n]]]],
                      [sym("blk"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0n]],
                      [sym("tc"), sym("i64"), [sym("+"), sym("blk"), 2097152n]],
                      [sym("hout"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                      [
                        sym("tid"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_pal_thread_spawn_tc",
                          [sym("sym-addr"), "rt_pool_worker_entry"],
                          0n,
                          sym("tc"),
                          sym("hout")
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">="), sym("tid"), 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("ep"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("i"), 4n]]]
                          ]
                        ],
                        [
                          sym("store"),
                          sym("i64"),
                          sym("ep"),
                          0n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout")], 0n]
                        ],
                        [sym("store"), sym("i64"), sym("ep"), 8n, sym("tc")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("tid"), 0n],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), sym("i")]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("nw")],
                          [
                            sym("let*"),
                            [
                              [sym("dp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40n]]]],
                              [sym("kb"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 0n]],
                              [sym("kn"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 8n]],
                              [sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 16n]],
                              [sym("ko"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 24n]],
                              [sym("ke"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 32n]]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("!="), sym("ko"), 0n], [sym("u>"), sym("ke"), sym("ko")]],
                              [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                            [sym("sys-void"), sym("munmap"), sym("kb"), 2228224n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
                          0n,
                          sym("i")
                        ],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]],
                          0n,
                          [sym("or"), 1n, [sym("shl"), sym("i"), 8n]]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("plk")],
                        [sym("ret")]
                      ]
                    ]
                  ]
                ],
                [
                  sym("portable"),
                  [
                    sym("let*"),
                    [
                      [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("i"), 40n]]]],
                      [sym("blk"), sym("i64"), [sym("load"), sym("i64"), sym("dp"), 0n]],
                      [sym("tc"), sym("i64"), [sym("+"), sym("blk"), 2097152n]],
                      [
                        sym("tid"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_pal_spawn_thread",
                          [sym("sym-addr"), "rt_pool_worker_entry"],
                          0n,
                          sym("blk"),
                          2097152n,
                          sym("tc"),
                          0n
                        ]
                      ]
                    ],
                    [
                      sym("impl"),
                      [sym("static"), [sym("progn")]],
                      [
                        sym("linux"),
                        [
                          sym("if"),
                          [sym("u<="), sym("tid"), -4096n],
                          [
                            sym("let"),
                            [
                              [
                                sym("ep"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("i"), 4n]]]
                              ]
                            ],
                            [sym("store"), sym("i64"), sym("ep"), 0n, sym("tid")],
                            [sym("store"), sym("i64"), sym("ep"), 8n, sym("tc")]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("u>"), sym("tid"), -4096n],
                      [
                        sym("let"),
                        [[sym("k"), sym("i64"), sym("i")]],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("nw")],
                          [
                            sym("let*"),
                            [
                              [sym("dp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("descs"), [sym("*"), sym("k"), 40n]]]],
                              [sym("kb"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 0n]],
                              [sym("kn"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 8n]],
                              [sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 16n]],
                              [sym("ko"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 24n]],
                              [sym("ke"), sym("i64"), [sym("load"), sym("i64"), sym("dp2"), 32n]]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("!="), sym("ko"), 0n], [sym("u>"), sym("ke"), sym("ko")]],
                              [sym("sys-void"), sym("munmap"), sym("ko"), [sym("-"), sym("ke"), sym("ko")]]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                            [sym("sys-void"), sym("munmap"), sym("kb"), 2228224n]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("store-rel"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]],
              0n,
              [
                sym("or"),
                1n,
                [sym("shl"), [sym("if"), [sym("=="), sym("mfl0"), 16418n], sym("cap"), sym("nw")], 8n]
              ]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("plk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_run_l0",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [
        sym("let"),
        [
          [sym("save_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2560n]]],
          [sym("jn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n]]
        ],
        [sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]], 0n, 0n],
        [
          sym("store-rel"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]],
          0n,
          sym("job")
        ],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0n, 1n],
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
        [
          sym("sys-void"),
          sym("futex"),
          [sym("sym-addr"), "rt_pool_wake_seq"],
          129n,
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n],
          0n,
          0n,
          0n
        ],
        [sym("call-void"), "rt_w2p_pool_grow", [sym("-"), sym("jn"), 1n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 1n]]],
            [sym("if"), [sym("u>="), sym("idx"), sym("jn")], [sym("break")]],
            [sym("call-void"), "rt_pool_exec_task", sym("job"), sym("idx")]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("nw"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
            ],
            [sym("done_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]]],
            [sym("sp"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("sp"), 1024n],
            [
              sym("if"),
              [sym("u>="), [sym("load-acq"), sym("i64"), sym("done_p"), 0n], sym("nw")],
              [sym("break")]
            ],
            [sym("spin-hint")],
            [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1n]]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let"),
              [[sym("d"), sym("i64"), [sym("load-acq"), sym("i64"), sym("done_p"), 0n]]],
              [sym("if"), [sym("u>="), sym("d"), sym("nw")], [sym("break")]],
              [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l0_done"], 128n, sym("d"), 0n, 0n, 0n]
            ]
          ]
        ],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0n, 0n],
        [sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_pmap",
      [[sym("fn"), sym("val")], [sym("xs"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("progn"), [sym("call-void"), "rt_sb_cap_err"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7n], [sym("ret"), [null]]],
      [
        sym("let"),
        [[sym("cur"), sym("val"), sym("xs")], [sym("cnt"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("!="), [sym("val->i64"), sym("cur")], 7n],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1n]],
          [
            sym("set!"),
            sym("cur"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("cnt"), 1n],
          [
            sym("let*"),
            [
              [
                sym("el"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 1n]], 8n]
              ],
              [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]]
            ],
            [
              sym("call-void"),
              "rt_rem_slot",
              [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5n], 16n],
              [sym("val->i64"), sym("el")]
            ],
            [
              sym("let"),
              [[sym("r"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
              [sym("ret"), [sym("call"), "rt_b_cons", sym("r"), [null]]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("use_pool"), sym("i64"), 0n], [sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("tc-load"), sym("non-main")], 2n],
              [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0n]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2p_enter_multicore"],
              [sym("call-void"), "rt_pool_ensure_init"],
              [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0n, 0n, 1n],
                [
                  sym("if"),
                  sym("ok"),
                  [sym("progn"), [sym("call-void"), "rt_w2p_tc_lock_set", 4n], [sym("set!"), sym("use_pool"), 1n]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("use_pool"), 0n],
            [
              sym("let*"),
              [
                [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 0n, sym("cnt"), sym("l0lk")]],
                [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
                [sym("c2"), sym("val"), sym("xs")],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56n, sym("fn")],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("let"),
                  [
                    [
                      sym("hd"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 8n]
                    ],
                    [
                      sym("tl"),
                      sym("val"),
                      [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 16n]
                    ]
                  ],
                  [sym("storex"), sym("val"), [sym("i64->ptr"), sym("in_a")], sym("i"), 8n, 0n, sym("hd")],
                  [sym("set!"), sym("c2"), sym("tl")],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ],
              [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
              [
                sym("let*"),
                [
                  [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
                  [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n]],
                  [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008n]]],
                  [sym("res_arr"), sym("i64"), sym("out_a")]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("mbytes"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), sym("local_out")],
                      [sym("i64->ptr"), sym("out_a")],
                      [sym("shl"), sym("cnt"), 3n]
                    ],
                    [sym("set!"), sym("res_arr"), sym("local_out")]
                  ]
                ],
                [sym("call-void"), "rt_w2p_tc_lock_clr", 4n],
                [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                [
                  sym("call-void"),
                  "rt_w2p_pool_check_traps",
                  sym("res_arr"),
                  sym("cnt"),
                  [sym("if"), [sym("!="), sym("mbytes"), 0n], 1n, 0n],
                  sym("job"),
                  0n
                ],
                [
                  sym("let"),
                  [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656n]],
                    0n,
                    [sym("if"), [sym("!="), sym("mbytes"), 0n], sym("job"), 0n]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664n]], 0n, sym("mbytes")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672n]], 0n, sym("res_arr")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680n]], 0n, sym("cnt")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688n]], 0n, 0n]
                ],
                [
                  sym("let"),
                  [[sym("acc"), sym("val"), [null]], [sym("k"), sym("i64"), [sym("-"), sym("cnt"), 1n]]],
                  [
                    sym("while"),
                    [sym(">="), sym("k"), 0n],
                    [
                      sym("let*"),
                      [
                        [
                          sym("enc"),
                          sym("i64"),
                          [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("k"), 8n, 0n]
                        ],
                        [sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 0n]]
                      ],
                      [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("k"), 8n, 0n, 0n],
                      [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("dv"), sym("acc")]]
                    ],
                    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("mbytes"), 0n],
                    [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]
                  ],
                  [
                    sym("let"),
                    [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69656n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69664n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688n]], 0n, 0n]
                  ],
                  [sym("ret"), sym("acc")]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("racc"), sym("val"), [null]],
              [sym("c3"), sym("val"), sym("xs")],
              [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]]
            ],
            [
              sym("while"),
              [sym("=="), [sym("and"), [sym("val->i64"), sym("c3")], 7n], 1n],
              [sym("call-void"), "rt_w1s_sb_tick"],
              [
                sym("let"),
                [
                  [
                    sym("hd"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1n]], 8n]
                  ],
                  [
                    sym("tl"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1n]], 16n]
                  ]
                ],
                [sym("set!"), sym("c3"), sym("tl")],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5n], 16n],
                  [sym("val->i64"), sym("hd")]
                ],
                [
                  sym("let"),
                  [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                  [sym("set!"), sym("racc"), [sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                ]
              ]
            ],
            [sym("ret"), [sym("call"), "rt_b_reverse", sym("racc")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_pmap_vec",
      [[sym("fn"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wv"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 0n], 248n],
              104n
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5n]], 8n]]],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0n]]],
          [
            sym("let"),
            [[sym("use_pool"), sym("i64"), 0n], [sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("non-main")], 2n],
                [sym(">="), sym("n"), 4n],
                [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0n]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [sym("call-void"), "rt_pool_ensure_init"],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0n, 0n, 1n],
                  [
                    sym("if"),
                    sym("ok"),
                    [sym("progn"), [sym("call-void"), "rt_w2p_tc_lock_set", 4n], [sym("set!"), sym("use_pool"), 1n]]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("use_pool"), 0n],
              [
                sym("if"),
                [sym("<="), sym("n"), 126n],
                [
                  sym("let*"),
                  [
                    [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 0n, sym("n"), sym("l0lk")]],
                    [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
                    [sym("i"), sym("i64"), 0n]
                  ],
                  [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56n, sym("fn")],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                      sym("storex"),
                      sym("val"),
                      [sym("i64->ptr"), sym("in_a")],
                      sym("i"),
                      8n,
                      0n,
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ],
                  [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                  [
                    sym("let"),
                    [
                      [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
                      [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008n]]]
                    ],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), sym("local_out")],
                      [sym("i64->ptr"), sym("out_a")],
                      [sym("shl"), sym("n"), 3n]
                    ],
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 4n],
                    [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                    [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0n, 0n, 0n],
                    [
                      sym("let"),
                      [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656n]], 0n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664n]], 0n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672n]], 0n, sym("local_out")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680n]], 0n, sym("n")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688n]], 0n, 0n]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                        [sym("k"), sym("i64"), 0n]
                      ],
                      [
                        sym("while"),
                        [sym("<"), sym("k"), sym("n")],
                        [
                          sym("let"),
                          [
                            [
                              sym("dv"),
                              sym("val"),
                              [
                                sym("call"),
                                "rt_w2p_pool_dec_out",
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("k"), 8n, 0n],
                                0n
                              ]
                            ]
                          ],
                          [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("k"), 8n, 0n, 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688n]],
                            0n,
                            [sym("+"), sym("k"), 1n]
                          ],
                          [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("k"), 8n]]],
                            [sym("val->i64"), sym("dv")]
                          ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ],
                      [
                        sym("let"),
                        [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688n]], 0n, 0n]
                      ],
                      [sym("ret"), sym("out")]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("nw"), sym("i64"), [sym("call"), "rt_w2p_pool_chunk_workers"]],
                    [sym("nchunks"), sym("i64"), [sym("shl"), [sym("+"), sym("nw"), 1n], 1n]],
                    [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 3n, sym("nchunks"), sym("l0lk")]],
                    [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
                    [sym("c"), sym("i64"), 0n],
                    [sym("prev"), sym("i64"), 0n]
                  ],
                  [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56n, sym("fn")],
                  [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 24n, sym("v")],
                  [
                    sym("while"),
                    [sym("<"), sym("c"), sym("nchunks")],
                    [
                      sym("let"),
                      [
                        [
                          sym("hi"),
                          sym("i64"),
                          [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1n], sym("n")], sym("nchunks")]
                        ]
                      ],
                      [
                        sym("storex"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("in_a")],
                        sym("c"),
                        8n,
                        0n,
                        [sym("or"), [sym("shl"), sym("prev"), 32n], sym("hi")]
                      ],
                      [sym("set!"), sym("prev"), sym("hi")]
                    ],
                    [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
                  ],
                  [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                  [
                    sym("let"),
                    [
                      [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
                      [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 256n]]]
                    ],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), sym("local_out")],
                      [sym("i64->ptr"), sym("out_a")],
                      [sym("shl"), sym("nchunks"), 3n]
                    ],
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 4n],
                    [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                    [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("nchunks"), 0n, 0n, 0n],
                    [
                      sym("let"),
                      [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656n]], 0n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664n]], 0n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672n]], 0n, sym("local_out")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680n]], 0n, sym("nchunks")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688n]], 0n, 0n]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                        [sym("wp"), sym("i64"), 0n],
                        [sym("ci"), sym("i64"), 0n]
                      ],
                      [
                        sym("while"),
                        [sym("<"), sym("ci"), sym("nchunks")],
                        [
                          sym("let*"),
                          [
                            [
                              sym("subv"),
                              sym("val"),
                              [
                                sym("call"),
                                "rt_w2p_pool_dec_out",
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("ci"), 8n, 0n],
                                0n
                              ]
                            ],
                            [
                              sym("sn"),
                              sym("i64"),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5n]], 8n]
                            ],
                            [sym("si"), sym("i64"), 0n]
                          ],
                          [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("ci"), 8n, 0n, 0n],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688n]],
                            0n,
                            [sym("+"), sym("ci"), 1n]
                          ],
                          [
                            sym("while"),
                            [sym("<"), sym("si"), sym("sn")],
                            [
                              sym("let"),
                              [
                                [
                                  sym("el"),
                                  sym("val"),
                                  [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5n]],
                                    sym("si"),
                                    8n,
                                    16n
                                  ]
                                ]
                              ],
                              [
                                sym("call-void"),
                                "rt_rem_slot",
                                [
                                  sym("+"),
                                  [sym("-"), [sym("val->i64"), sym("out")], 5n],
                                  [sym("+"), 16n, [sym("*"), sym("wp"), 8n]]
                                ],
                                [sym("val->i64"), sym("el")]
                              ]
                            ],
                            [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1n]],
                            [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
                          ]
                        ],
                        [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                      ],
                      [
                        sym("let"),
                        [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680n]], 0n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688n]], 0n, 0n]
                      ],
                      [sym("ret"), sym("out")]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                [sym("i"), sym("i64"), 0n],
                [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("call-void"), "rt_w1s_sb_tick"],
                [
                  sym("let"),
                  [
                    [
                      sym("el"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                        sym("i"),
                        8n,
                        16n
                      ]
                    ]
                  ],
                  [
                    sym("call-void"),
                    "rt_rem_slot",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5n], 16n],
                    [sym("val->i64"), sym("el")]
                  ],
                  [
                    sym("let"),
                    [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("i"), 8n]]],
                      [sym("val->i64"), sym("rv")]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_pfold",
      [
        [sym("map_fn"), sym("val")],
        [sym("combine"), sym("val")],
        [sym("init"), sym("val")],
        [sym("xs"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("map_fn")], 7n], 4n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("combine")], 7n], 4n]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7n], [sym("ret"), sym("init")]],
      [
        sym("let"),
        [
          [sym("is_list"), sym("i64"), 0n],
          [sym("n"), sym("i64"), 0n],
          [sym("wx"), sym("i64"), [sym("val->i64"), sym("xs")]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("and"), sym("wx"), 7n], 1n],
          [
            sym("let"),
            [[sym("cur"), sym("val"), sym("xs")]],
            [sym("set!"), sym("is_list"), 1n],
            [
              sym("while"),
              [sym("!="), [sym("val->i64"), sym("cur")], 7n],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
                [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
              ],
              [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]],
              [
                sym("set!"),
                sym("cur"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("wx"), 7n], 5n],
            [
              sym("let"),
              [
                [
                  sym("sub"),
                  sym("i64"),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 0n], 248n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("sub"), 104n],
                  [sym("=="), sym("sub"), 136n],
                  [sym("=="), sym("sub"), 56n],
                  [sym("=="), sym("sub"), 88n],
                  [sym("=="), sym("sub"), 184n],
                  [sym("=="), sym("sub"), 248n]
                ],
                [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5n]], 8n]],
                [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
          ]
        ],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), sym("init")]],
        [
          sym("let*"),
          [
            [sym("k0"), sym("i64"), [sym("shr"), sym("n"), 5n]],
            [
              sym("nchunks"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), sym("k0"), 1n],
                1n,
                [sym("if"), [sym(">"), sym("k0"), 4096n], 4096n, sym("k0")]
              ]
            ],
            [sym("use_pool"), sym("i64"), 0n],
            [sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("!="), [sym("tc-load"), sym("non-main")], 2n],
              [sym(">="), sym("nchunks"), 2n],
              [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0n]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2p_enter_multicore"],
              [sym("call-void"), "rt_pool_ensure_init"],
              [
                sym("let-mv"),
                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0n, 0n, 1n],
                [
                  sym("if"),
                  sym("ok"),
                  [sym("progn"), [sym("call-void"), "rt_w2p_tc_lock_set", 4n], [sym("set!"), sym("use_pool"), 1n]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("use_pool"), 0n],
            [
              sym("let"),
              [[sym("coll"), sym("val"), sym("xs")]],
              [
                sym("if"),
                [sym("!="), sym("is_list"), 0n],
                [
                  sym("let"),
                  [
                    [sym("v"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    [sym("c2"), sym("val"), sym("xs")],
                    [sym("i"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                      sym("let"),
                      [
                        [
                          sym("hd"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 8n]
                        ],
                        [
                          sym("tl"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 16n]
                        ]
                      ],
                      [
                        sym("storex"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                        sym("i"),
                        8n,
                        16n,
                        sym("hd")
                      ],
                      [sym("set!"), sym("c2"), sym("tl")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ],
                  [sym("set!"), sym("coll"), sym("v")]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("ctx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]],
                  [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 4n, sym("nchunks"), sym("l0lk")]],
                  [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
                  [sym("c"), sym("i64"), 0n],
                  [sym("prev"), sym("i64"), 0n]
                ],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("ctx")], 0n, sym("coll")],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("ctx")], 8n, sym("combine")],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("ctx")], 16n, sym("init")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("ctx")],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56n, sym("map_fn")],
                [
                  sym("while"),
                  [sym("<"), sym("c"), sym("nchunks")],
                  [
                    sym("let"),
                    [
                      [
                        sym("hi"),
                        sym("i64"),
                        [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1n], sym("n")], sym("nchunks")]
                      ]
                    ],
                    [
                      sym("storex"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("in_a")],
                      sym("c"),
                      8n,
                      0n,
                      [sym("or"), [sym("shl"), sym("prev"), 32n], sym("hi")]
                    ],
                    [sym("set!"), sym("prev"), sym("hi")]
                  ],
                  [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
                ],
                [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                [
                  sym("let*"),
                  [
                    [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
                    [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n]],
                    [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008n]]],
                    [sym("res_arr"), sym("i64"), sym("out_a")]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("mbytes"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), sym("local_out")],
                        [sym("i64->ptr"), sym("out_a")],
                        [sym("shl"), sym("nchunks"), 3n]
                      ],
                      [sym("set!"), sym("res_arr"), sym("local_out")]
                    ]
                  ],
                  [sym("call-void"), "rt_w2p_tc_lock_clr", 4n],
                  [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                  [
                    sym("let"),
                    [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656n]],
                      0n,
                      [sym("if"), [sym("!="), sym("mbytes"), 0n], sym("job"), 0n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664n]], 0n, sym("mbytes")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672n]], 0n, sym("res_arr")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680n]], 0n, sym("nchunks")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688n]], 0n, 0n]
                  ],
                  [
                    sym("let"),
                    [
                      [sym("cvec"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("nchunks")]],
                      [sym("ci"), sym("i64"), 0n],
                      [sym("errj"), sym("i64"), -1n]
                    ],
                    [
                      sym("while"),
                      [sym("<"), sym("ci"), sym("nchunks")],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [
                            sym("and"),
                            [
                              sym("load-acq"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("+"), sym("res_arr"), [sym("shl"), sym("ci"), 3n]]],
                              0n
                            ],
                            7n
                          ],
                          3n
                        ],
                        [sym("progn"), [sym("set!"), sym("errj"), sym("ci")], [sym("break")]]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("dv"),
                            sym("val"),
                            [
                              sym("call"),
                              "rt_w2p_pool_dec_out",
                              [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("ci"), 8n, 0n],
                              0n
                            ]
                          ]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("ci"), 8n, 0n, 0n],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688n]],
                          0n,
                          [sym("+"), sym("ci"), 1n]
                        ],
                        [
                          sym("call-void"),
                          "rt_rem_slot",
                          [
                            sym("+"),
                            [sym("-"), [sym("val->i64"), sym("cvec")], 5n],
                            [sym("+"), 16n, [sym("*"), sym("ci"), 8n]]
                          ],
                          [sym("val->i64"), sym("dv")]
                        ]
                      ],
                      [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("errj"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("!="), sym("mbytes"), 0n],
                          [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]
                        ],
                        [
                          sym("let"),
                          [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69656n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69664n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688n]], 0n, 0n]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("acc"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cvec")], 5n]], 16n]
                        ],
                        [sym("av2"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 2n]],
                        [sym("k"), sym("i64"), 1n],
                        [sym("kend"), sym("i64"), [sym("if"), [sym("<"), sym("errj"), 0n], sym("nchunks"), sym("errj")]]
                      ],
                      [
                        sym("while"),
                        [sym("<"), sym("k"), sym("kend")],
                        [
                          sym("call-void"),
                          "rt_rem_slot",
                          [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 16n],
                          [sym("val->i64"), sym("acc")]
                        ],
                        [
                          sym("call-void"),
                          "rt_rem_slot",
                          [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 24n],
                          [
                            sym("val->i64"),
                            [
                              sym("loadx"),
                              sym("val"),
                              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cvec")], 5n]],
                              sym("k"),
                              8n,
                              16n
                            ]
                          ]
                        ],
                        [sym("set!"), sym("acc"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ],
                      [
                        sym("if"),
                        [sym(">="), sym("errj"), 0n],
                        [
                          sym("let"),
                          [[sym("tc2"), sym("i64"), [sym("tc-load"), sym("base")]]],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69656n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69664n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69672n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69680n]], 0n, 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69688n]], 0n, 0n],
                          [
                            sym("call-void"),
                            "rt_w2p_pool_check_traps",
                            sym("res_arr"),
                            sym("nchunks"),
                            [sym("if"), [sym("!="), sym("mbytes"), 0n], 1n, 0n],
                            sym("job"),
                            0n
                          ]
                        ]
                      ],
                      [sym("ret"), sym("acc")]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("c"), sym("i64"), 0n],
              [sym("idx"), sym("i64"), 0n],
              [sym("cur"), sym("val"), sym("xs")],
              [sym("total"), sym("val"), sym("init")],
              [sym("av1"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1n]],
              [sym("av2"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 2n]]
            ],
            [
              sym("while"),
              [sym("<"), sym("c"), sym("nchunks")],
              [
                sym("let"),
                [
                  [
                    sym("hi"),
                    sym("i64"),
                    [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1n], sym("n")], sym("nchunks")]
                  ],
                  [sym("cacc"), sym("val"), sym("init")]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("idx"), sym("hi")],
                  [sym("call-void"), "rt_w1s_sb_tick"],
                  [
                    sym("let"),
                    [[sym("el"), sym("val"), [null]]],
                    [
                      sym("if"),
                      [sym("!="), sym("is_list"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("set!"),
                          sym("el"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 8n]
                        ],
                        [
                          sym("set!"),
                          sym("cur"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1n]], 16n]
                        ]
                      ],
                      [sym("set!"), sym("el"), [sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("idx")]]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av1")], 5n], 16n],
                      [sym("val->i64"), sym("el")]
                    ],
                    [
                      sym("let"),
                      [[sym("mv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("map_fn"), sym("av1")]]],
                      [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 16n],
                        [sym("val->i64"), sym("cacc")]
                      ],
                      [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 24n],
                        [sym("val->i64"), sym("mv")]
                      ],
                      [sym("set!"), sym("cacc"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                    ]
                  ],
                  [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("c"), 0n],
                  [sym("set!"), sym("total"), sym("cacc")],
                  [
                    sym("progn"),
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 16n],
                      [sym("val->i64"), sym("total")]
                    ],
                    [
                      sym("call-void"),
                      "rt_rem_slot",
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5n], 24n],
                      [sym("val->i64"), sym("cacc")]
                    ],
                    [sym("set!"), sym("total"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                  ]
                ]
              ],
              [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
            ],
            [sym("ret"), sym("total")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_par_run",
      [[sym("thunks"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("wt"), sym("i64"), [sym("val->i64"), sym("thunks")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wt"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5n]], 0n], 248n],
              104n
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5n]], 8n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let"),
              [
                [
                  sym("th"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                    sym("i"),
                    8n,
                    16n
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("th")], 7n], 4n],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0n]]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym(">"), sym("n"), 1n],
              [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0n]
            ],
            [
              sym("if"),
              [sym("!="), [sym("tc-load"), sym("non-main")], 2n],
              [
                sym("let"),
                [[sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]],
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [sym("call-void"), "rt_pool_ensure_init"],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0n, 0n, 1n],
                  [
                    sym("if"),
                    sym("ok"),
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_w2p_tc_lock_set", 4n],
                      [
                        sym("let*"),
                        [
                          [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 1n, sym("n"), sym("l0lk")]],
                          [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
                          [sym("k"), sym("i64"), 0n]
                        ],
                        [
                          sym("while"),
                          [sym("<"), sym("k"), sym("n")],
                          [
                            sym("storex"),
                            sym("val"),
                            [sym("i64->ptr"), sym("in_a")],
                            sym("k"),
                            8n,
                            0n,
                            [
                              sym("loadx"),
                              sym("val"),
                              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                              sym("k"),
                              8n,
                              16n
                            ]
                          ],
                          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                        ],
                        [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                        [
                          sym("let*"),
                          [
                            [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
                            [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n]],
                            [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008n]]],
                            [sym("res_arr"), sym("i64"), sym("out_a")]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("mbytes"), 0n],
                            [
                              sym("progn"),
                              [
                                sym("memcpy"),
                                [sym("i64->ptr"), sym("local_out")],
                                [sym("i64->ptr"), sym("out_a")],
                                [sym("shl"), sym("n"), 3n]
                              ],
                              [sym("set!"), sym("res_arr"), sym("local_out")]
                            ]
                          ],
                          [sym("call-void"), "rt_w2p_tc_lock_clr", 4n],
                          [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                          [
                            sym("call-void"),
                            "rt_w2p_pool_check_traps",
                            sym("res_arr"),
                            sym("n"),
                            [sym("if"), [sym("!="), sym("mbytes"), 0n], 1n, 0n],
                            sym("job"),
                            0n
                          ],
                          [
                            sym("let"),
                            [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656n]],
                              0n,
                              [sym("if"), [sym("!="), sym("mbytes"), 0n], sym("job"), 0n]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664n]], 0n, sym("mbytes")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672n]], 0n, sym("res_arr")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680n]], 0n, sym("n")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688n]], 0n, 0n]
                          ],
                          [
                            sym("let"),
                            [
                              [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                              [sym("m"), sym("i64"), 0n]
                            ],
                            [
                              sym("while"),
                              [sym("<"), sym("m"), sym("n")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("dv"),
                                    sym("val"),
                                    [
                                      sym("call"),
                                      "rt_w2p_pool_dec_out",
                                      [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("m"), 8n, 0n],
                                      0n
                                    ]
                                  ]
                                ],
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("m"), 8n, 0n, 0n],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688n]],
                                  0n,
                                  [sym("+"), sym("m"), 1n]
                                ],
                                [
                                  sym("call-void"),
                                  "rt_rem_slot",
                                  [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("m"), 8n]]],
                                  [sym("val->i64"), sym("dv")]
                                ]
                              ],
                              [sym("set!"), sym("m"), [sym("+"), sym("m"), 1n]]
                            ],
                            [
                              sym("if"),
                              [sym("!="), sym("mbytes"), 0n],
                              [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]
                            ],
                            [
                              sym("let"),
                              [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69656n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69664n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688n]], 0n, 0n]
                            ],
                            [sym("ret"), sym("out")]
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
                  [
                    sym("=="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69632n]], 0n],
                    0n
                  ],
                  [sym("<="), sym("n"), 16n]
                ],
                [
                  sym("let"),
                  [[sym("l1lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l1_lock"]]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l1lk")], 0n, 0n, 1n],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_tc_lock_set", 8n],
                        [
                          sym("let*"),
                          [
                            [sym("j1"), sym("i64"), [sym("sym-addr"), "rt_pool_l1_inline_job"]],
                            [sym("j1p"), sym("ptr"), [sym("i64->ptr"), sym("j1")]],
                            [sym("in_a"), sym("i64"), [sym("+"), sym("j1"), 64n]],
                            [sym("out_a"), sym("i64"), [sym("+"), sym("j1"), 192n]],
                            [sym("save_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2560n]]],
                            [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
                            [sym("k"), sym("i64"), 0n]
                          ],
                          [sym("store"), sym("i64"), sym("j1p"), 0n, 1n],
                          [sym("store"), sym("i64"), sym("j1p"), 8n, sym("n")],
                          [sym("store"), sym("i64"), sym("j1p"), 16n, 0n],
                          [sym("store"), sym("i64"), sym("j1p"), 24n, 0n],
                          [sym("store"), sym("i64"), sym("j1p"), 32n, sym("in_a")],
                          [sym("store"), sym("i64"), sym("j1p"), 40n, sym("out_a")],
                          [sym("store"), sym("i64"), sym("j1p"), 48n, 0n],
                          [sym("store"), sym("val"), sym("j1p"), 56n, [null]],
                          [
                            sym("memset"),
                            [sym("i64->ptr"), sym("out_a")],
                            [sym("trunc"), sym("i8"), 0n],
                            [sym("shl"), sym("n"), 3n]
                          ],
                          [
                            sym("while"),
                            [sym("<"), sym("k"), sym("n")],
                            [
                              sym("storex"),
                              sym("val"),
                              [sym("i64->ptr"), sym("in_a")],
                              sym("k"),
                              8n,
                              0n,
                              [
                                sym("loadx"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                                sym("k"),
                                8n,
                                16n
                              ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                          ],
                          [sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 1n],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0n, 0n],
                          [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]],
                            0n,
                            sym("j1")
                          ],
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
                          [
                            sym("sys-void"),
                            sym("futex"),
                            [sym("sym-addr"), "rt_pool_wake_seq"],
                            129n,
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n],
                            0n,
                            0n,
                            0n
                          ],
                          [
                            sym("while"),
                            [sym("=="), 1n, 1n],
                            [
                              sym("let"),
                              [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("j1")], 16n, 1n]]],
                              [sym("if"), [sym("u>="), sym("idx"), sym("n")], [sym("break")]],
                              [sym("call-void"), "rt_pool_exec_task", sym("j1"), sym("idx")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("p1"),
                                    sym("i64"),
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0n, 1n]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("u>="), [sym("+"), sym("p1"), 1n], sym("n")],
                                  [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 129n, 2147483647n, 0n, 0n, 0n]
                                ]
                              ]
                            ]
                          ],
                          [
                            sym("while"),
                            [sym("=="), 1n, 1n],
                            [
                              sym("let"),
                              [
                                [
                                  sym("d"),
                                  sym("i64"),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0n]
                                ]
                              ],
                              [sym("if"), [sym("u>="), sym("d"), sym("n")], [sym("break")]],
                              [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 128n, sym("d"), 0n, 0n, 0n]
                            ]
                          ],
                          [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0n, 0n],
                          [
                            sym("while"),
                            [sym("=="), 1n, 1n],
                            [
                              sym("let"),
                              [
                                [
                                  sym("h"),
                                  sym("i64"),
                                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0n]
                                ]
                              ],
                              [sym("if"), [sym("=="), sym("h"), 0n], [sym("break")]],
                              [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_helpers"], 128n, sym("h"), 0n, 0n, 0n]
                            ]
                          ],
                          [sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")],
                          [
                            sym("memcpy"),
                            [sym("i64->ptr"), sym("local_out")],
                            [sym("i64->ptr"), sym("out_a")],
                            [sym("shl"), sym("n"), 3n]
                          ],
                          [sym("call-void"), "rt_w2p_tc_lock_clr", 8n],
                          [sym("call-void"), "rt_spin_unlock", sym("l1lk")],
                          [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0n, 0n, 0n],
                          [
                            sym("let"),
                            [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656n]], 0n, 0n],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664n]], 0n, 0n],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672n]], 0n, sym("local_out")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680n]], 0n, sym("n")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688n]], 0n, 0n]
                          ],
                          [
                            sym("let"),
                            [
                              [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                              [sym("m"), sym("i64"), 0n]
                            ],
                            [
                              sym("while"),
                              [sym("<"), sym("m"), sym("n")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("dv"),
                                    sym("val"),
                                    [
                                      sym("call"),
                                      "rt_w2p_pool_dec_out",
                                      [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("m"), 8n, 0n],
                                      0n
                                    ]
                                  ]
                                ],
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("m"), 8n, 0n, 0n],
                                [
                                  sym("store"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688n]],
                                  0n,
                                  [sym("+"), sym("m"), 1n]
                                ],
                                [
                                  sym("call-void"),
                                  "rt_rem_slot",
                                  [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("m"), 8n]]],
                                  [sym("val->i64"), sym("dv")]
                                ]
                              ],
                              [sym("set!"), sym("m"), [sym("+"), sym("m"), 1n]]
                            ],
                            [
                              sym("let"),
                              [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680n]], 0n, 0n],
                              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688n]], 0n, 0n]
                            ],
                            [sym("ret"), sym("out")]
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
            sym("let"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
              [sym("k"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("k"), sym("n")],
              [sym("call-void"), "rt_w1s_sb_tick"],
              [
                sym("let*"),
                [
                  [
                    sym("th"),
                    sym("val"),
                    [
                      sym("loadx"),
                      sym("val"),
                      [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5n]],
                      sym("k"),
                      8n,
                      16n
                    ]
                  ],
                  [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0n, 0n]]
                ],
                [
                  sym("call-void"),
                  "rt_rem_slot",
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5n], [sym("+"), 16n, [sym("*"), sym("k"), 8n]]],
                  [sym("val->i64"), sym("rv")]
                ]
              ],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_future",
      [[sym("thunk"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("thunk")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("!="), [sym("call"), "rt_w2p_in_jit_call_p"], 0n]
        ],
        [
          sym("let"),
          [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, 6320n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16n, 1n],
          [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8n], [sym("val->i64"), sym("thunk")]],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5n]]]
        ]
      ],
      [sym("call-void"), "rt_w2p_enter_multicore"],
      [sym("call-void"), "rt_pool_ensure_init"],
      [
        sym("impl"),
        [
          sym("android"),
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n],
              0n
            ],
            [
              sym("let"),
              [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0n, 6320n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16n, 1n],
              [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8n], [sym("val->i64"), sym("thunk")]],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5n]]]
            ]
          ]
        ],
        [sym("portable")]
      ],
      [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]],
      [
        sym("let*"),
        [
          [sym("fp0"), sym("i64"), [sym("call"), "rt_alloc", 24n]],
          [sym("fval"), sym("val"), [sym("i64->val"), [sym("or"), sym("fp0"), 5n]]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp0")], 0n, 6320n],
        [sym("store"), sym("val"), [sym("i64->ptr"), sym("fp0")], 8n, [null]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp0")], 16n, 1n],
        [
          sym("let*"),
          [
            [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunk")], 4n]]],
            [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8n]],
            [sym("ar"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 16n]],
            [sym("nenv"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24n]],
            [sym("sv"), sym("val"), [sym("load"), sym("val"), sym("cp"), 32n]],
            [sym("env_msg"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("or"), [sym(">"), sym("nenv"), 0n], [sym("!="), [sym("val->i64"), sym("sv")], 7n]],
            [
              sym("let"),
              [[sym("acc"), sym("val"), [null]], [sym("i"), sym("i64"), [sym("-"), sym("nenv"), 1n]]],
              [
                sym("while"),
                [sym(">="), sym("i"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("ev"),
                      sym("val"),
                      [
                        sym("loadx"),
                        sym("val"),
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunk")], 4n]],
                        sym("i"),
                        8n,
                        40n
                      ]
                    ]
                  ],
                  [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("ev"), sym("acc")]]
                ],
                [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
              ],
              [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("sv"), sym("acc")]],
              [
                sym("let-mv"),
                [[sym("em"), sym("i64")], [sym("es"), sym("i64")]],
                [sym("call"), "rt_w2p_xfer_pack", sym("acc")],
                [sym("if"), [sym("=="), sym("em"), 0n], [sym("call-void"), "rt_w2p_xfer_raise", sym("es")]],
                [sym("set!"), sym("env_msg"), sym("em")]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("blk"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0n]]],
            [
              sym("if"),
              [sym("=="), sym("blk"), 0n],
              [
                sym("progn"),
                [sym("if"), [sym("!="), sym("env_msg"), 0n], [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                [sym("call-void"), "rt_gc_oom"],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]]],
              [sym("store"), sym("i64"), sym("bp"), 0n, 0n],
              [sym("store"), sym("i64"), sym("bp"), 8n, sym("fn_p")],
              [sym("store"), sym("i64"), sym("bp"), 16n, sym("ar")],
              [sym("store"), sym("i64"), sym("bp"), 24n, sym("nenv")],
              [sym("store"), sym("i64"), sym("bp"), 32n, sym("env_msg")],
              [sym("store"), sym("i64"), sym("bp"), 40n, 0n],
              [sym("store"), sym("i64"), sym("bp"), 48n, [sym("tc-load"), sym("base")]],
              [sym("store"), sym("i64"), sym("bp"), 56n, 2n],
              [sym("store"), sym("i64"), sym("bp"), 64n, 0n],
              [sym("store"), sym("i64"), sym("bp"), 72n, 0n]
            ],
            [
              sym("let"),
              [
                [
                  sym("wreg"),
                  sym("i64"),
                  [sym("call"), "rt_w1s_fut_weak_reg", [sym("-"), [sym("val->i64"), sym("fval")], 5n], sym("blk"), 0n]
                ],
                [sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]],
                [sym("pushed"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("!="), sym("wreg"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_spin_lock", sym("flk")],
                  [sym("call-void"), "rt_w2p_tc_lock_set", 32n],
                  [
                    sym("let"),
                    [
                      [
                        sym("ring"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("ring"), 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("ring"), [sym("call"), "rt_perm_alloc", 2048n]],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]],
                          0n,
                          sym("ring")
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("ring"), 0n],
                      [
                        sym("let*"),
                        [
                          [
                            sym("hd"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0n]
                          ],
                          [
                            sym("tl"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("<"), [sym("-"), sym("tl"), sym("hd")], 256n],
                          [
                            sym("progn"),
                            [
                              sym("storex"),
                              sym("i64"),
                              [sym("i64->ptr"), sym("ring")],
                              [sym("and"), sym("tl"), 255n],
                              8n,
                              0n,
                              sym("blk")
                            ],
                            [
                              sym("store-rel"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]],
                              0n,
                              [sym("+"), sym("tl"), 1n]
                            ],
                            [sym("set!"), sym("pushed"), 1n]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("call-void"), "rt_w2p_tc_lock_clr", 32n],
                  [sym("call-void"), "rt_spin_unlock", sym("flk")]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("pushed"), 0n],
                [
                  sym("progn"),
                  [
                    sym("store-rel"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("fval")], 5n]],
                    16n,
                    sym("blk")
                  ],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
                  [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 129n, 1n, 0n, 0n, 0n],
                  [sym("ret"), sym("fval")]
                ],
                [
                  sym("progn"),
                  [sym("if"), [sym("!="), sym("wreg"), 0n], [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("blk")],
                    8n,
                    [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16n, 0n],
                  [sym("call-void"), "rt_w2p_msg_free", sym("blk")],
                  [sym("if"), [sym("!="), sym("env_msg"), 0n], [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                  [
                    sym("let"),
                    [[sym("fp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fval")], 5n]]],
                    [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8n], [sym("val->i64"), sym("thunk")]],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16n, 1n],
                    [sym("ret"), sym("fval")]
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
      "rt_b_futurep",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
        [
          sym("if"),
          [
            sym("=="),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
            176n
          ],
          [sym("ret"), [sym("true")]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_fut_can_cache",
      [[sym("fobj"), sym("i64")], [sym("blk"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n], [sym("ret"), 0n]],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632n]], 0n], 0n],
          [sym("ret"), 0n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("blk"), 0n],
            [
              sym("or"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48n], sym("tc")],
              [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 64n]], 0n], 0n]
            ]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
            [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
            [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [
                sym("and"),
                [sym("!="), sym("ns"), 0n],
                [sym("u>="), sym("fobj"), sym("ns")],
                [sym("u<"), sym("fobj"), sym("ne")]
              ],
              [
                sym("and"),
                [sym("!="), sym("os"), 0n],
                [sym("u>="), sym("fobj"), sym("os")],
                [sym("u<"), sym("fobj"), sym("oe")]
              ]
            ],
            [sym("ret"), 1n]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_fut_cache_and_free",
      [
        [sym("fut"), sym("val")],
        [sym("res"), sym("val")],
        [sym("blk"), sym("i64")],
        [sym("is_err"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), sym("blk")], 0n],
          [sym("ret"), sym("res")]
        ],
        [
          sym("let"),
          [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]], [sym("freed"), sym("i64"), 0n]],
          [sym("call-void"), "rt_spin_lock", sym("flk")],
          [sym("call-void"), "rt_w2p_tc_lock_set", 32n],
          [
            sym("let"),
            [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16n], sym("blk")],
                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 64n]], 0n], 0n]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8n], [sym("val->i64"), sym("res")]],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("fobj")],
                  16n,
                  [sym("if"), [sym("=="), sym("is_err"), 0n], 0n, 2n]
                ],
                [sym("set!"), sym("freed"), 1n]
              ]
            ]
          ],
          [sym("call-void"), "rt_w2p_tc_lock_clr", 32n],
          [sym("call-void"), "rt_spin_unlock", sym("flk")],
          [
            sym("if"),
            [sym("!="), sym("freed"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")],
              [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
            ]
          ],
          [sym("ret"), sym("res")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_force",
      [[sym("fut"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("fut")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              176n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_fut"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("st"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("st"), 0n],
            [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("st"), 2n],
            [
              sym("let"),
              [[sym("av"), sym("ptr"), [sym("alloca"), 8n]]],
              [
                sym("store"),
                sym("val"),
                sym("av"),
                0n,
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]
              ],
              [sym("call-void"), "rt_b_error", 1n, sym("av")],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("st"), 1n],
            [
              sym("let*"),
              [
                [sym("th"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]],
                [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0n, 0n]],
                [sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), 0n], 0n],
                [
                  sym("let"),
                  [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]]],
                  [sym("call-void"), "rt_spin_lock", sym("flk")],
                  [sym("call-void"), "rt_w2p_tc_lock_set", 32n],
                  [
                    sym("let"),
                    [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5n]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16n], 1n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8n], [sym("val->i64"), sym("rv")]],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16n, 0n]
                      ]
                    ]
                  ],
                  [sym("call-void"), "rt_w2p_tc_lock_clr", 32n],
                  [sym("call-void"), "rt_spin_unlock", sym("flk")]
                ]
              ],
              [sym("ret"), sym("rv")]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("blk"), sym("i64"), sym("st")],
              [sym("bst"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("bst"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_sb_fut"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n, 0n, 1n],
                  [
                    sym("if"),
                    sym("ok"),
                    [
                      sym("let"),
                      [[sym("saved_sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]], [sym("rv"), sym("val"), [null]]],
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 56n]], 0n, 1n],
                      [
                        sym("if"),
                        [sym("=="), sym("saved_sb"), 3n],
                        [
                          sym("let*"),
                          [
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [
                              sym("prev_blk"),
                              sym("i64"),
                              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696n]], 0n]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 72n, sym("prev_blk")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696n]], 0n, sym("blk")],
                          [
                            sym("set!"),
                            sym("rv"),
                            [sym("call"), "rt_w2p_exec_future_inline_try", sym("blk"), sym("prev_blk")]
                          ]
                        ],
                        [
                          sym("progn"),
                          [sym("tc-store"), sym("sandbox"), 0n],
                          [sym("set!"), sym("rv"), [sym("call"), "rt_pool_exec_future", sym("blk")]],
                          [sym("tc-store"), sym("sandbox"), sym("saved_sb")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n], 3n],
                        [
                          sym("let*"),
                          [
                            [
                              sym("err_v"),
                              sym("val"),
                              [
                                sym("call"),
                                "rt_w2p_pool_dec_out",
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n],
                                1n
                              ]
                            ],
                            [
                              sym("emsg"),
                              sym("val"),
                              [
                                sym("if"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("err_v")], 7n], 2n],
                                sym("err_v"),
                                [sym("call"), "rt_b_format_sexp", sym("err_v")]
                              ]
                            ]
                          ],
                          [sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1n],
                          [
                            sym("let"),
                            [[sym("av"), sym("ptr"), [sym("alloca"), 8n]]],
                            [sym("store"), sym("val"), sym("av"), 0n, sym("emsg")],
                            [sym("call-void"), "rt_b_error", 1n, sym("av")],
                            [sym("ret"), [null]]
                          ]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("dv"),
                            sym("val"),
                            [
                              sym("call"),
                              "rt_w2p_pool_dec_out",
                              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n],
                              1n
                            ]
                          ]
                        ],
                        [sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0n]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [sym("set!"), sym("bst"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0n]],
              [sym("if"), [sym("or"), [sym("=="), sym("bst"), 2n], [sym("=="), sym("bst"), 3n]], [sym("break")]],
              [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_sb_fut"]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("sys-void"), sym("futex"), sym("blk"), 128n, sym("bst"), 0n, 0n, 0n]
            ],
            [
              sym("let"),
              [[sym("enc"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40n]]],
              [
                sym("if"),
                [sym("=="), sym("bst"), 2n],
                [
                  sym("let"),
                  [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1n]]],
                  [sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0n]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("err_msg"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1n]],
                  [
                    sym("emsg"),
                    sym("val"),
                    [
                      sym("if"),
                      [sym("=="), [sym("and"), [sym("val->i64"), sym("err_msg")], 7n], 2n],
                      sym("err_msg"),
                      [sym("call"), "rt_b_format_sexp", sym("err_msg")]
                    ]
                  ]
                ],
                [sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1n],
                [
                  sym("let"),
                  [[sym("av"), sym("ptr"), [sym("alloca"), 8n]]],
                  [sym("store"), sym("val"), sym("av"), 0n, sym("emsg")],
                  [sym("call-void"), "rt_b_error", 1n, sym("av")],
                  [sym("ret"), [null]]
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
 * Returns Wave 2 Parallel actor PID/mailbox/stash primitives, cell-free capture freezing,
 * spawn/send/recv/recv-timeout, and actor exit monitor notification routines.
 */
export function xaAirRtW2pActorRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_mon_alloc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_mon_fl_lock"]],
          [sym("fl"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mon_freelist"]]]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("fl"), 0n]]],
          [
            sym("if"),
            [sym("!="), sym("n"), 0n],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i64"),
                sym("fl"),
                0n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 8n]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("lk")],
              [sym("ret"), sym("n")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [sym("ret"), [sym("call"), "rt_perm_alloc", 16n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_mon_free",
      [[sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret")]],
      [
        sym("let"),
        [
          [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_mon_fl_lock"]],
          [sym("fl"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mon_freelist"]]]
        ],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("n")],
          8n,
          [sym("load"), sym("i64"), sym("fl"), 0n]
        ],
        [sym("store"), sym("i64"), sym("fl"), 0n, sym("n")],
        [sym("call-void"), "rt_spin_unlock", sym("lk")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_ensure_self",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [
            sym("cur_act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n]
          ]
        ],
        [sym("if"), [sym("!="), sym("cur_act"), 0n], [sym("ret"), sym("cur_act")]],
        [
          sym("let"),
          [
            [sym("tk"), sym("i64"), [sym("tc-load"), sym("thread-kind")]],
            [
              sym("nid"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ],
            [sym("lid"), sym("i64"), 0n]
          ],
          [sym("set!"), sym("lid"), [sym("and"), sym("tk"), 4294967295n]],
          [
            sym("if"),
            [sym("=="), sym("lid"), 0n],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("lid"),
                [
                  sym("if"),
                  [sym("!="), [sym("tc-load"), sym("non-main")], 0n],
                  [sym("call"), "rt_w2p_alloc_local_id"],
                  1n
                ]
              ],
              [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("nid"), 32n], sym("lid")]]
            ]
          ],
          [
            sym("let"),
            [[sym("act"), sym("i64"), [sym("call"), "rt_perm_alloc", 120n]]],
            [
              sym("if"),
              [sym("=="), sym("act"), 0n],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
            ],
            [sym("memset"), [sym("i64->ptr"), sym("act")], [sym("trunc"), sym("i8"), 0n], 120n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n, sym("lid")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, 1n],
            [
              sym("let*"),
              [
                [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023n]],
                [
                  sym("slot"),
                  sym("ptr"),
                  [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), sym("bkt"), 3n]]]
                ]
              ],
              [sym("call-void"), "rt_spin_lock", sym("alk")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("act")],
                8n,
                [sym("load"), sym("i64"), sym("slot"), 0n]
              ],
              [sym("store-rel"), sym("i64"), sym("slot"), 0n, sym("act")],
              [sym("call-void"), "rt_spin_unlock", sym("alk")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n, sym("act")],
            [sym("ret"), sym("act")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_lookup",
      [[sym("local_id"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lid"), sym("i64"), [sym("and"), sym("local_id"), 4294967295n]], [sym("cur"), sym("i64"), 0n]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("set!"),
              sym("cur"),
              [
                sym("loadx"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_buckets"]],
                [sym("and"), sym("lid"), 1023n],
                8n,
                0n
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("set!"),
              sym("cur"),
              [
                sym("load-acq"),
                sym("i64"),
                [
                  sym("i64->ptr"),
                  [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), [sym("and"), sym("lid"), 1023n], 3n]]
                ],
                0n
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("lid")],
            [sym("ret"), sym("cur")]
          ],
          [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_unlink",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("lid"),
            sym("i64"),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
          ],
          [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
          [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023n]],
          [
            sym("slot"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), sym("bkt"), 3n]]]
          ]
        ],
        [sym("call-void"), "rt_spin_lock", sym("alk")],
        [
          sym("let"),
          [
            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("slot"), 0n]],
            [sym("prev"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]],
              [
                sym("if"),
                [sym("=="), sym("cur"), sym("act")],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), sym("prev"), 0n],
                    [sym("store-rel"), sym("i64"), sym("slot"), 0n, sym("nxt")],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n, sym("nxt")]
                  ],
                  [sym("break")]
                ]
              ],
              [sym("set!"), sym("prev"), sym("cur")],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("alk")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_push_msg",
      [[sym("act"), sym("i64")], [sym("msg"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("hd"), sym("i64"), [sym("load-acq"), sym("i64"), sym("ap"), 16n]]],
            [
              sym("if"),
              [sym("=="), sym("hd"), 1n],
              [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("ret")]]
            ],
            [sym("store"), sym("i64"), sym("mp"), 0n, sym("hd")],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), sym("ap"), 16n, sym("hd"), sym("msg")],
              [sym("if"), sym("ok"), [sym("break")]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("xadd"), sym("i64"), sym("ap"), 32n, 2n], 1n], 0n],
          [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 32n], 129n, 1n, 0n, 0n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_send_if_alive",
      [[sym("act"), sym("i64")], [sym("msg"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("hd"), sym("i64"), [sym("load-acq"), sym("i64"), sym("ap"), 16n]]],
            [sym("if"), [sym("=="), sym("hd"), 1n], [sym("ret"), 0n]],
            [sym("store"), sym("i64"), sym("mp"), 0n, sym("hd")],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), sym("ap"), 16n, sym("hd"), sym("msg")],
              [sym("if"), sym("ok"), [sym("break")]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("xadd"), sym("i64"), sym("ap"), 32n, 2n], 1n], 0n],
          [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 32n], 129n, 1n, 0n, 0n, 0n]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_drain_lifo",
      [[sym("act"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
          [sym("cur"), sym("i64"), [sym("xchg"), sym("i64"), sym("ap"), 16n, 0n]]
        ],
        [sym("if"), [sym("=="), sym("cur"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("rev"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("rev")],
              [sym("set!"), sym("rev"), sym("cur")],
              [sym("set!"), sym("cur"), sym("nxt")]
            ]
          ],
          [sym("store"), sym("i64"), sym("ap"), 24n, sym("rev")],
          [sym("ret"), sym("rev")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_cap_copy_one",
      [
        [sym("vw"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("hp"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("ob"), sym("i64")],
        [sym("n_used"), sym("i64")],
        [sym("memo_base"), sym("i64")],
        [sym("bump_slot"), sym("i64")],
        [sym("dst_tc"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7n]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("vw"), 7n]],
          [sym("ret"), sym("vw")]
        ],
        [
          sym("let"),
          [[sym("obj"), sym("i64"), [sym("-"), sym("vw"), sym("tg")]], [sym("midx"), sym("i64"), -1n]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("ns"), 0n],
              [sym("u>="), sym("obj"), sym("ns")],
              [sym("u<"), sym("obj"), sym("hp")]
            ],
            [sym("set!"), sym("midx"), [sym("shr"), [sym("-"), sym("obj"), sym("ns")], 3n]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), sym("os"), 0n],
                [sym("u>="), sym("obj"), sym("os")],
                [sym("u<"), sym("obj"), sym("ob")]
              ],
              [
                sym("set!"),
                sym("midx"),
                [sym("+"), [sym("shr"), sym("n_used"), 3n], [sym("shr"), [sym("-"), sym("obj"), sym("os")], 3n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("midx"), 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("tg"), 5n],
                  [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 40n]
                ],
                [sym("ret"), -1n]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("tg"), 2n],
                  [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 144n]
                ],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [sym("call"), "rt_w2p_sbin_register_tc", sym("dst_tc"), [sym("-"), sym("obj"), 16n]],
                    0n
                  ],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("tg"), 5n],
                  [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n], 248n], 176n]
                ],
                [
                  sym("let"),
                  [[sym("pend"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("pend"), 0n],
                      [sym("!="), sym("pend"), 1n],
                      [sym("!="), sym("pend"), 2n]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64n]], 0n, 1n]
                  ]
                ]
              ],
              [sym("ret"), sym("vw")]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("mp"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), sym("memo_base"), [sym("shl"), sym("midx"), 3n]]]
              ],
              [sym("cached"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 0n]]
            ],
            [sym("if"), [sym("!="), sym("cached"), 0n], [sym("ret"), sym("cached")]],
            [
              sym("let*"),
              [
                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]],
                [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("tg"), 5n], [sym("=="), sym("sub"), 40n]],
                [sym("ret"), -1n]
              ],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("tg"), 5n], [sym("=="), sym("sub"), 176n]],
                [
                  sym("let"),
                  [[sym("pend"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("pend"), 0n],
                      [sym("!="), sym("pend"), 1n],
                      [sym("!="), sym("pend"), 2n]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64n]], 0n, 1n]
                  ]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("bump_slot")]],
                  [sym("dst"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0n]],
                  [sym("nv"), sym("i64"), [sym("or"), sym("dst"), sym("tg")]]
                ],
                [sym("store"), sym("i64"), sym("bp"), 0n, [sym("+"), sym("dst"), sym("totb")]],
                [sym("store"), sym("i64"), sym("mp"), 0n, sym("nv")],
                [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("obj")], sym("totb")],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("tg"), 5n], [sym("=="), sym("sub"), 176n]],
                  [
                    sym("let"),
                    [[sym("pend2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("dst")], 16n]]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("pend2"), 0n],
                        [sym("!="), sym("pend2"), 1n],
                        [sym("!="), sym("pend2"), 2n]
                      ],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("call"), "rt_w1s_fut_weak_reg_tc", sym("dst_tc"), sym("dst"), sym("pend2"), 0n],
                          0n
                        ],
                        [sym("ret"), -1n],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend2"), 56n]], 0n, 1n]
                      ]
                    ]
                  ]
                ],
                [sym("ret"), sym("nv")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_copy_capture",
      [[sym("clo"), sym("val")], [sym("dst_tc"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cw"), sym("i64"), [sym("val->i64"), sym("clo")]],
          [sym("cobj"), sym("i64"), [sym("-"), sym("cw"), 4n]],
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("hp"), sym("i64"), [sym("hp-get")]],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
          [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
          [
            sym("in_n"),
            sym("b1"),
            [
              sym("and"),
              [sym("!="), sym("ns"), 0n],
              [sym("u>="), sym("cobj"), sym("ns")],
              [sym("u<"), sym("cobj"), sym("hp")]
            ]
          ],
          [
            sym("in_o"),
            sym("b1"),
            [
              sym("and"),
              [sym("!="), sym("os"), 0n],
              [sym("u>="), sym("cobj"), sym("os")],
              [sym("u<"), sym("cobj"), sym("ob")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("not"), [sym("or"), sym("in_n"), sym("in_o")]],
          [sym("ret"), sym("clo"), 0n, 0n, 0n]
        ],
        [
          sym("let*"),
          [
            [
              sym("n_used"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("hp"), sym("ns")]],
                [sym("and"), [sym("+"), [sym("-"), sym("hp"), sym("ns")], 7n], -8n],
                0n
              ]
            ],
            [
              sym("o_used"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("ob"), sym("os")]],
                [sym("and"), [sym("+"), [sym("-"), sym("ob"), sym("os")], 7n], -8n],
                0n
              ]
            ],
            [sym("pgz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
            [
              sym("cap_sz0"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), [sym("arch-id")], 1n],
                [sym("and"), [sym("+"), [sym("+"), sym("n_used"), sym("o_used")], 16383n], -16384n],
                [sym("and"), [sym("+"), [sym("+"), sym("n_used"), sym("o_used")], 4095n], -4096n]
              ]
            ],
            [
              sym("cap_sz"),
              sym("i64"),
              [sym("if"), [sym("u<"), sym("cap_sz0"), sym("pgz")], sym("pgz"), sym("cap_sz0")]
            ],
            [sym("tot_map"), sym("i64"), [sym("shl"), sym("cap_sz"), 1n]],
            [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("tot_map"), 3n, 34n, -1n, 0n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
            [sym("ret"), [null], -1n, 0n, 0n]
          ],
          [
            sym("let*"),
            [
              [sym("memo_base"), sym("i64"), [sym("+"), sym("m"), sym("cap_sz")]],
              [sym("bump_slot"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bump_slot")], 0n, sym("m")],
            [
              sym("let"),
              [
                [
                  sym("ncw"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w2p_cap_copy_one",
                    sym("cw"),
                    sym("ns"),
                    sym("hp"),
                    sym("os"),
                    sym("ob"),
                    sym("n_used"),
                    sym("memo_base"),
                    sym("bump_slot"),
                    sym("dst_tc")
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("ncw"), -1n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("m"), sym("tot_map")],
                  [sym("ret"), [null], -1n, 0n, 0n]
                ]
              ],
              [
                sym("let"),
                [[sym("scan"), sym("i64"), sym("m")]],
                [
                  sym("while"),
                  [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bump_slot")], 0n]],
                  [
                    sym("let*"),
                    [
                      [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0n]],
                      [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]],
                      [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]],
                      [sym("sbeg"), sym("i64"), 0n],
                      [sym("send"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("sub"), 8n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 8n]],
                        [sym("set!"), sym("send"), [sym("+"), sym("scan"), 24n]]
                      ],
                      [
                        sym("if"),
                        [
                          sym("or"),
                          [sym("=="), sym("sub"), 24n],
                          [sym("=="), sym("sub"), 120n],
                          [sym("=="), sym("sub"), 152n],
                          [sym("=="), sym("sub"), 176n],
                          [sym("=="), sym("sub"), 200n]
                        ],
                        [
                          sym("progn"),
                          [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 8n]],
                          [sym("set!"), sym("send"), [sym("+"), sym("scan"), 16n]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("sub"), 168n],
                          [
                            sym("progn"),
                            [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 16n]],
                            [sym("set!"), sym("send"), [sym("+"), sym("scan"), 24n]]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("sub"), 32n],
                            [
                              sym("progn"),
                              [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 32n]],
                              [sym("set!"), sym("send"), [sym("+"), sym("scan"), sym("totb")]]
                            ],
                            [
                              sym("if"),
                              [sym("or"), [sym("=="), sym("sub"), 104n], [sym("=="), sym("sub"), 232n]],
                              [
                                sym("progn"),
                                [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 16n]],
                                [sym("set!"), sym("send"), [sym("+"), sym("scan"), sym("totb")]]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("p"), sym("i64"), sym("sbeg")]],
                      [
                        sym("while"),
                        [sym("u<"), sym("p"), sym("send")],
                        [
                          sym("let*"),
                          [
                            [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
                            [
                              sym("nv"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_w2p_cap_copy_one",
                                sym("ov"),
                                sym("ns"),
                                sym("hp"),
                                sym("os"),
                                sym("ob"),
                                sym("n_used"),
                                sym("memo_base"),
                                sym("bump_slot"),
                                sym("dst_tc")
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("nv"), -1n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("munmap"), sym("m"), sym("tot_map")],
                              [sym("ret"), [null], -1n, 0n, 0n]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, sym("nv")]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 8n]]
                      ]
                    ],
                    [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
                  ]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("final_bump"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bump_slot")], 0n]],
                  [
                    sym("keep_end"),
                    sym("i64"),
                    [
                      sym("+"),
                      sym("m"),
                      [
                        sym("if"),
                        [sym("=="), [sym("arch-id")], 1n],
                        [sym("and"), [sym("+"), [sym("-"), sym("final_bump"), sym("m")], 16383n], -16384n],
                        [sym("and"), [sym("+"), [sym("-"), sym("final_bump"), sym("m")], 4095n], -4096n]
                      ]
                    ]
                  ],
                  [sym("unmap_beg"), sym("i64"), sym("keep_end")],
                  [sym("unmap_sz"), sym("i64"), [sym("-"), [sym("+"), sym("m"), sym("tot_map")], sym("unmap_beg")]]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("unmap_sz"), 0n],
                  [sym("sys-void"), sym("munmap"), sym("unmap_beg"), sym("unmap_sz")]
                ],
                [sym("ret"), [sym("i64->val"), sym("ncw")], sym("m"), sym("final_bump"), sym("keep_end")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_make_pid",
      [[sym("node"), sym("val")], [sym("local"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("let"),
        [
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("node")]],
          [sym("wl"), sym("i64"), [sym("val->i64"), sym("local")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wl"), 7n], 0n]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_pid_rng"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3n]],
            [sym("li"), sym("i64"), [sym("sar"), sym("wl"), 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("ni"), 0n],
              [sym("u>"), sym("ni"), 4294967295n],
              [sym("<"), sym("li"), 0n],
              [sym("u>"), sym("li"), 4294967295n]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_pid_rng"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("raw"),
                sym("i64"),
                [sym("or"), [sym("shl"), sym("ni"), 32n], [sym("and"), sym("li"), 4294967295n]]
              ],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, 4168n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("raw")],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_pidp",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7n], 5n], [sym("ret"), [null]]],
        [
          sym("if"),
          [
            sym("=="),
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
            72n
          ],
          [sym("ret"), [sym("true")]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_self",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [sym("call"), "rt_w2p_actor_ensure_self"],
      [
        sym("let*"),
        [
          [
            sym("nid"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
          ],
          [sym("lid"), sym("i64"), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295n]],
          [sym("raw"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32n], sym("lid")]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, 4168n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("raw")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_exit_cleanup",
      [[sym("act"), sym("i64")], [sym("err_flag"), sym("i64")]],
      sym("->"),
      null,
      [sym("call-void"), "rt_w2p_actor_unlink", sym("act")],
      [
        sym("let"),
        [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 48n]], [sym("mons"), sym("i64"), 0n]],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, 0n],
        [sym("set!"), sym("mons"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56n, 0n],
        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
        [
          sym("let"),
          [[sym("pend_amsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n]]],
          [
            sym("if"),
            [sym("!="), sym("pend_amsg"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 88n, 0n],
              [sym("call-void"), "rt_w2p_msg_free", sym("pend_amsg")]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("fcur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24n, 0n],
          [
            sym("while"),
            [sym("!="), sym("fcur"), 0n],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fcur")], 0n]]],
              [sym("call-void"), "rt_w2p_msg_free", sym("fcur")],
              [sym("set!"), sym("fcur"), sym("nxt")]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("lcur"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n]]],
          [
            sym("while"),
            [sym("and"), [sym("!="), sym("lcur"), 0n], [sym("!="), sym("lcur"), 1n]],
            [
              sym("let"),
              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lcur")], 0n]]],
              [sym("call-void"), "rt_w2p_msg_free", sym("lcur")],
              [sym("set!"), sym("lcur"), sym("nxt")]
            ]
          ]
        ],
        [sym("call-void"), "rt_w2p_sbin_release_all", 1n],
        [
          sym("let"),
          [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
          [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
          [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
          [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")]
        ],
        [
          sym("if"),
          [sym("!="), sym("mons"), 0n],
          [
            sym("let*"),
            [
              [
                sym("nid"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
              ],
              [
                sym("lid"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0n], 4294967295n]
              ],
              [sym("raw_pid"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32n], sym("lid")]],
              [sym("mc"), sym("i64"), sym("mons")]
            ],
            [
              sym("while"),
              [sym("!="), sym("mc"), 0n],
              [
                sym("let"),
                [
                  [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 0n]],
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 8n]]
                ],
                [sym("call-void"), "rt_w2p_mon_free", sym("mc")],
                [
                  sym("let"),
                  [[sym("wact"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("wid")]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("!="), sym("wact"), 0n],
                      [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("wact")], 40n], 0n]
                    ],
                    [
                      sym("let"),
                      [[sym("enc"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0n]]],
                      [
                        sym("if"),
                        [sym("!="), sym("enc"), 0n],
                        [
                          sym("let"),
                          [
                            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("enc"), 24n]]],
                            [sym("plen"), sym("i64"), 33n]
                          ],
                          [sym("store"), sym("i8"), sym("p"), 0n, [sym("trunc"), sym("i8"), 5n]],
                          [sym("store"), sym("i8"), sym("p"), 1n, [sym("trunc"), sym("i8"), 4n]],
                          [sym("store"), sym("i32"), sym("p"), 2n, [sym("trunc"), sym("i32"), 4n]],
                          [sym("store"), sym("i8"), sym("p"), 6n, [sym("trunc"), sym("i8"), 100n]],
                          [sym("store"), sym("i8"), sym("p"), 7n, [sym("trunc"), sym("i8"), 111n]],
                          [sym("store"), sym("i8"), sym("p"), 8n, [sym("trunc"), sym("i8"), 119n]],
                          [sym("store"), sym("i8"), sym("p"), 9n, [sym("trunc"), sym("i8"), 110n]],
                          [sym("store"), sym("i8"), sym("p"), 10n, [sym("trunc"), sym("i8"), 5n]],
                          [sym("store"), sym("i8"), sym("p"), 11n, [sym("trunc"), sym("i8"), 8n]],
                          [sym("store"), sym("i64"), sym("p"), 12n, sym("raw_pid")],
                          [sym("store"), sym("i8"), sym("p"), 20n, [sym("trunc"), sym("i8"), 5n]],
                          [sym("store"), sym("i8"), sym("p"), 21n, [sym("trunc"), sym("i8"), 4n]],
                          [
                            sym("if"),
                            [sym("=="), sym("err_flag"), 0n],
                            [
                              sym("progn"),
                              [sym("store"), sym("i32"), sym("p"), 22n, [sym("trunc"), sym("i32"), 6n]],
                              [sym("store"), sym("i8"), sym("p"), 26n, [sym("trunc"), sym("i8"), 110n]],
                              [sym("store"), sym("i8"), sym("p"), 27n, [sym("trunc"), sym("i8"), 111n]],
                              [sym("store"), sym("i8"), sym("p"), 28n, [sym("trunc"), sym("i8"), 114n]],
                              [sym("store"), sym("i8"), sym("p"), 29n, [sym("trunc"), sym("i8"), 109n]],
                              [sym("store"), sym("i8"), sym("p"), 30n, [sym("trunc"), sym("i8"), 97n]],
                              [sym("store"), sym("i8"), sym("p"), 31n, [sym("trunc"), sym("i8"), 108n]],
                              [sym("store"), sym("i8"), sym("p"), 32n, [sym("trunc"), sym("i8"), 0n]],
                              [sym("set!"), sym("plen"), 33n]
                            ],
                            [
                              sym("progn"),
                              [sym("store"), sym("i32"), sym("p"), 22n, [sym("trunc"), sym("i32"), 5n]],
                              [sym("store"), sym("i8"), sym("p"), 26n, [sym("trunc"), sym("i8"), 101n]],
                              [sym("store"), sym("i8"), sym("p"), 27n, [sym("trunc"), sym("i8"), 114n]],
                              [sym("store"), sym("i8"), sym("p"), 28n, [sym("trunc"), sym("i8"), 114n]],
                              [sym("store"), sym("i8"), sym("p"), 29n, [sym("trunc"), sym("i8"), 111n]],
                              [sym("store"), sym("i8"), sym("p"), 30n, [sym("trunc"), sym("i8"), 114n]],
                              [sym("store"), sym("i8"), sym("p"), 31n, [sym("trunc"), sym("i8"), 0n]],
                              [sym("set!"), sym("plen"), 32n]
                            ]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16n, sym("plen")],
                          [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_w2p_actor_send_if_alive", sym("wact"), sym("enc")], 0n],
                            [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("mc"), sym("nxt")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_actor_child_entry",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n, sym("act")],
        [
          sym("impl"),
          [sym("static"), [sym("progn")]],
          [sym("linux"), [sym("call-void"), "rt_lib_thr_key_set", sym("tc")]]
        ],
        [
          sym("let*"),
          [
            [
              sym("wclo"),
              sym("val"),
              [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_apply_list_entry"], 0n, 0n, [null]]
            ],
            [sym("res"), sym("val"), [sym("call-rt"), "rt_b_xa_try", sym("wclo")]]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 63392n]],
            0n,
            0n
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 96n, 0n],
          [
            sym("let*"),
            [
              [
                sym("tag"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5n]], 16n]
              ],
              [
                sym("is_err"),
                sym("i64"),
                [sym("if"), [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0n], 0n, 1n]
              ],
              [sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69632n]], 0n], 0n],
              [
                sym("let"),
                [
                  [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                  [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                  [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                  [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                  [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                  [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
                  [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                  [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]]
                ],
                [sym("hp-set"), 0n],
                [sym("hl-set"), 0n],
                [sym("tc-store"), sym("nursery-start"), 0n],
                [sym("tc-store"), sym("nursery-end"), 0n],
                [sym("tc-store"), sym("nursery-size"), 0n],
                [sym("tc-store"), sym("old-start"), 0n],
                [sym("tc-store"), sym("old-end"), 0n],
                [sym("tc-store"), sym("old-bump"), 0n],
                [sym("tc-store"), sym("old-alt-start"), 0n],
                [sym("tc-store"), sym("old-alt-end"), 0n],
                [sym("tc-store"), sym("remset-buf"), 0n],
                [sym("tc-store"), sym("remset-count"), 0n],
                [sym("tc-store"), sym("remset-cap"), 0n],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("ns"), 0n], [sym(">"), sym("nsz"), 0n]],
                  [sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
                  [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("alt_s"), 0n],
                    [sym("!="), sym("alt_s"), sym("os")],
                    [sym("!="), sym("alt_s"), sym("ns")],
                    [sym("u>"), sym("alt_e"), sym("alt_s")]
                  ],
                  [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("rb"), 0n], [sym(">"), sym("rc"), 0n]],
                  [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3n]]
                ]
              ]
            ],
            [sym("call-void"), "rt_w2p_actor_exit_cleanup", sym("act"), sym("is_err")]
          ]
        ]
      ],
      [
        sym("impl"),
        [sym("static"), [sym("progn")]],
        [
          sym("linux"),
          [sym("call-void"), "rt_ffi_cleanup_unwind", 0n],
          [sym("call-void"), "rt_lib_thr_key_clear", [sym("tc-load"), sym("base")]]
        ],
        [sym("apple"), [sym("call-void"), "rt_ffi_cleanup_unwind", 0n]],
        [sym("android"), [sym("call-void"), "rt_ffi_cleanup_unwind", 0n]]
      ],
      [
        sym("let"),
        [
          [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 64n]],
          [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72n]],
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("tid"), sym("i64"), [sym("call"), "rt_pal_thread_handle"]]
        ],
        [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_spawn",
      [[sym("fn"), sym("val")], [sym("args"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("if"),
        [sym("!="), [sym("call"), "rt_w2p_in_jit_call_p"], 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_jit_spawn"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7n], 4n],
        [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), [sym("val->i64"), sym("args")]]],
        [
          sym("while"),
          [sym("=="), [sym("and"), sym("cur"), 7n], 1n],
          [
            sym("set!"),
            sym("cur"),
            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("cur"), 7n],
          [
            sym("progn"),
            [sym("call-void"), "rt_err_expects", [sym("data"), "rt_d_w2p_spawn_list"], sym("cur")],
            [sym("ret"), [null]]
          ]
        ]
      ],
      [
        sym("impl"),
        [sym("static"), [sym("progn")]],
        [sym("linux"), [sym("call-void"), "rt_lib_stop_check"]],
        [sym("apple"), [sym("call-void"), "rt_lib_stop_check"]],
        [sym("android"), [sym("call-void"), "rt_lib_stop_check"]]
      ],
      [sym("call-void"), "rt_w2p_reap_dead_threads"],
      [sym("call-void"), "rt_w2p_enter_multicore"],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_err"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_down"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_normal"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_error"]],
      [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_noproc"]],
      [sym("call"), "rt_w2p_actor_ensure_self"],
      [
        sym("let"),
        [[sym("amsg"), sym("i64"), [sym("call"), "rt_wire_encode", sym("args"), 256n]]],
        [
          sym("let"),
          [
            [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]],
            [sym("act"), sym("i64"), [sym("call"), "rt_perm_alloc_try", 120n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("act"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
              [sym("call-void"), "rt_gc_oom"],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("impl"),
            [
              sym("apple"),
              [
                sym("let*"),
                [
                  [sym("semi"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]],
                  [sym("nsz"), sym("i64"), [sym("if"), [sym("u>"), sym("semi"), 2097152n], 2097152n, sym("semi")]],
                  [
                    sym("tc"),
                    sym("i64"),
                    [sym("call"), "rt_w2p_alloc_thread_tc", sym("lid"), 1n, sym("nsz"), 0n, 0n, 0n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("tc"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let-mv"),
                  [
                    [sym("c_fn"), sym("val")],
                    [sym("cap_b"), sym("i64")],
                    [sym("cap_bump"), sym("i64")],
                    [sym("cap_e"), sym("i64")]
                  ],
                  [sym("call"), "rt_w2p_copy_capture", sym("fn"), sym("tc")],
                  [
                    sym("if"),
                    [sym("<"), sym("cap_b"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
                      [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
                      [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                      [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                      [
                        sym("let"),
                        [
                          [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]],
                          [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120n]],
                          [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136n]]
                        ],
                        [sym("if"), [sym("!="), sym("ns0"), 0n], [sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]],
                        [
                          sym("if"),
                          [sym("and"), [sym("!="), sym("rb0"), 0n], [sym(">"), sym("rc0"), 0n]],
                          [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3n]]
                        ]
                      ],
                      [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                      [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("cap_b"), 0n],
                    [
                      sym("let"),
                      [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                      [sym("store"), sym("i64"), sym("tp"), 40n, sym("cap_b")],
                      [sym("store"), sym("i64"), sym("tp"), 48n, sym("cap_e")],
                      [sym("store"), sym("i64"), sym("tp"), 56n, sym("cap_bump")],
                      [sym("store"), sym("i64"), sym("tp"), 64n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 72n, 0n]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
                    [sym("memset"), sym("ap"), [sym("trunc"), sym("i8"), 0n], 120n],
                    [sym("store"), sym("i64"), sym("ap"), 0n, sym("lid")],
                    [sym("store-rel"), sym("i64"), sym("ap"), 40n, 1n],
                    [sym("store"), sym("i64"), sym("ap"), 64n, 0n],
                    [sym("store"), sym("i64"), sym("ap"), 72n, 0n],
                    [sym("store"), sym("val"), sym("ap"), 80n, sym("c_fn")],
                    [sym("store"), sym("i64"), sym("ap"), 88n, sym("amsg")],
                    [sym("store"), sym("i64"), sym("ap"), 96n, sym("cap_b")],
                    [sym("store"), sym("i64"), sym("ap"), 104n, sym("cap_bump")],
                    [sym("store"), sym("i64"), sym("ap"), 112n, sym("cap_e")]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                      [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023n]],
                      [
                        sym("slot"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), sym("bkt"), 3n]]]
                      ]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("alk")],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("act")],
                      8n,
                      [sym("load"), sym("i64"), sym("slot"), 0n]
                    ],
                    [sym("store-rel"), sym("i64"), sym("slot"), 0n, sym("act")],
                    [sym("call-void"), "rt_spin_unlock", sym("alk")]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("tid"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_pal_thread_spawn_tc_lib",
                          [sym("sym-addr"), "rt_w2p_actor_child_entry"],
                          sym("act"),
                          sym("tc"),
                          [sym("ptr->i64"), [sym("alloca"), 8n]],
                          1n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("tid"), 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_actor_unlink", sym("act")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, 0n],
                        [
                          sym("let"),
                          [[sym("lcur"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n]]],
                          [
                            sym("while"),
                            [sym("and"), [sym("!="), sym("lcur"), 0n], [sym("!="), sym("lcur"), 1n]],
                            [
                              sym("let"),
                              [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lcur")], 0n]]],
                              [sym("call-void"), "rt_w2p_msg_free", sym("lcur")],
                              [sym("set!"), sym("lcur"), sym("nxt")]
                            ]
                          ]
                        ],
                        [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
                        [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                        [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                        [
                          sym("let"),
                          [
                            [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]],
                            [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120n]],
                            [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136n]]
                          ],
                          [sym("if"), [sym("!="), sym("ns0"), 0n], [sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]],
                          [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("rb0"), 0n], [sym(">"), sym("rc0"), 0n]],
                            [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3n]]
                          ]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                        [
                          sym("if"),
                          [sym(">"), sym("cap_b"), 0n],
                          [sym("sys-void"), sym("munmap"), sym("cap_b"), [sym("-"), sym("cap_e"), sym("cap_b")]]
                        ],
                        [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [
                          sym("nid"),
                          sym("i64"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                        ],
                        [
                          sym("raw"),
                          sym("i64"),
                          [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("lid"), 4294967295n]]
                        ],
                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, 4168n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("raw")],
                      [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("portable"),
              [
                sym("let"),
                [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2097152n, 3n, 34n, -1n, 0n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096n, 0n], 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                    [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("semi"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]],
                    [sym("nsz"), sym("i64"), [sym("if"), [sym("u>"), sym("semi"), 2097152n], 2097152n, sym("semi")]],
                    [
                      sym("tc"),
                      sym("i64"),
                      [
                        sym("call"),
                        "rt_w2p_alloc_thread_tc",
                        sym("lid"),
                        1n,
                        sym("nsz"),
                        [sym("+"), sym("stk"), 131072n],
                        0n,
                        0n,
                        0n
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tc"), 0n],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                      [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("let-mv"),
                    [
                      [sym("c_fn"), sym("val")],
                      [sym("cap_b"), sym("i64")],
                      [sym("cap_bump"), sym("i64")],
                      [sym("cap_e"), sym("i64")]
                    ],
                    [sym("call"), "rt_w2p_copy_capture", sym("fn"), sym("tc")],
                    [
                      sym("if"),
                      [sym("<"), sym("cap_b"), 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
                        [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                        [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                        [
                          sym("let"),
                          [
                            [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]],
                            [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120n]],
                            [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136n]]
                          ],
                          [sym("if"), [sym("!="), sym("ns0"), 0n], [sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]],
                          [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("rb0"), 0n], [sym(">"), sym("rc0"), 0n]],
                            [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3n]]
                          ]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                        [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">"), sym("cap_b"), 0n],
                      [
                        sym("let"),
                        [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                        [sym("store"), sym("i64"), sym("tp"), 40n, sym("cap_b")],
                        [sym("store"), sym("i64"), sym("tp"), 48n, sym("cap_e")],
                        [sym("store"), sym("i64"), sym("tp"), 56n, sym("cap_bump")],
                        [sym("store"), sym("i64"), sym("tp"), 64n, 0n],
                        [sym("store"), sym("i64"), sym("tp"), 72n, 0n]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
                      [sym("memset"), sym("ap"), [sym("trunc"), sym("i8"), 0n], 120n],
                      [sym("store"), sym("i64"), sym("ap"), 0n, sym("lid")],
                      [sym("store-rel"), sym("i64"), sym("ap"), 40n, 1n],
                      [sym("store"), sym("i64"), sym("ap"), 64n, sym("stk")],
                      [sym("store"), sym("i64"), sym("ap"), 72n, 2097152n],
                      [sym("store"), sym("val"), sym("ap"), 80n, sym("c_fn")],
                      [sym("store"), sym("i64"), sym("ap"), 88n, sym("amsg")],
                      [sym("store"), sym("i64"), sym("ap"), 96n, sym("cap_b")],
                      [sym("store"), sym("i64"), sym("ap"), 104n, sym("cap_bump")],
                      [sym("store"), sym("i64"), sym("ap"), 112n, sym("cap_e")]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                        [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023n]],
                        [
                          sym("slot"),
                          sym("ptr"),
                          [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), sym("bkt"), 3n]]]
                        ]
                      ],
                      [sym("call-void"), "rt_spin_lock", sym("alk")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("act")],
                        8n,
                        [sym("load"), sym("i64"), sym("slot"), 0n]
                      ],
                      [sym("store-rel"), sym("i64"), sym("slot"), 0n, sym("act")],
                      [sym("call-void"), "rt_spin_unlock", sym("alk")]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("tid"),
                          sym("i64"),
                          [
                            sym("call"),
                            "rt_pal_spawn_thread",
                            [sym("sym-addr"), "rt_w2p_actor_child_entry"],
                            sym("act"),
                            sym("stk"),
                            2097152n,
                            sym("tc"),
                            1n
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("u>"), sym("tid"), -4096n],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_w2p_actor_unlink", sym("act")],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n, 0n],
                          [
                            sym("let"),
                            [[sym("lcur"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 16n, 1n]]],
                            [
                              sym("while"),
                              [sym("and"), [sym("!="), sym("lcur"), 0n], [sym("!="), sym("lcur"), 1n]],
                              [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lcur")], 0n]]],
                                [sym("call-void"), "rt_w2p_msg_free", sym("lcur")],
                                [sym("set!"), sym("lcur"), sym("nxt")]
                              ]
                            ]
                          ],
                          [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
                          [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0n],
                          [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                          [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                          [
                            sym("let"),
                            [
                              [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16n]],
                              [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120n]],
                              [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136n]]
                            ],
                            [sym("if"), [sym("!="), sym("ns0"), 0n], [sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]],
                            [
                              sym("if"),
                              [sym("and"), [sym("!="), sym("rb0"), 0n], [sym(">"), sym("rc0"), 0n]],
                              [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3n]]
                            ]
                          ],
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                          [
                            sym("if"),
                            [sym(">"), sym("cap_b"), 0n],
                            [sym("sys-void"), sym("munmap"), sym("cap_b"), [sym("-"), sym("cap_e"), sym("cap_b")]]
                          ],
                          [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [
                        sym("let*"),
                        [
                          [
                            sym("nid"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                          ],
                          [
                            sym("raw"),
                            sym("i64"),
                            [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("lid"), 4294967295n]]
                          ],
                          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16n]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n, 4168n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n, sym("raw")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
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
      "rt_w2p_sb_cap_err_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_sb_cap_err"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_w2p_err_type_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_err_type"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_w2p_send_remote",
      [[sym("raw_pid"), sym("i64")], [sym("dst_node"), sym("i64")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("peer"), sym("i64"), [sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]],
        [
          sym("if"),
          [sym("=="), sym("peer"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg"), 1n]],
            [
              sym("plen"),
              sym("i64"),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16n], 4294967295n]
            ],
            [sym("hdr"), sym("ptr"), [sym("alloca"), 16n]],
            [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
          ],
          [
            sym("if"),
            [sym("<"), sym("now"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [[sym("dl"), sym("i64"), [sym("+"), sym("now"), 999999999n]]],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w2p_tcp_lock_until", [sym("+"), sym("peer"), 16n], sym("dl")], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n]]],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]],
                  [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("store"), sym("i32"), sym("hdr"), 0n, [sym("trunc"), sym("i32"), sym("plen")]],
              [sym("store"), sym("i64"), sym("hdr"), 4n, sym("raw_pid")],
              [
                sym("let*"),
                [
                  [
                    sym("ok1"),
                    sym("i64"),
                    [sym("call"), "rt_w2p_tcp_write_until", sym("fd"), [sym("ptr->i64"), sym("hdr")], 12n, sym("dl")]
                  ],
                  [
                    sym("ok2"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("ok1"), 0n],
                      [
                        sym("call"),
                        "rt_w2p_tcp_write_until",
                        sym("fd"),
                        [sym("+"), sym("enc"), 24n],
                        sym("plen"),
                        sym("dl")
                      ],
                      -1n
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("ok2"), 0n],
                  [
                    sym("progn"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8n, -1n],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]],
                    [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16n]],
                [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                [sym("ret"), sym("msg")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_send",
      [[sym("pid"), sym("val")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]
        ],
        [sym("tailcall"), "rt_w2p_sb_cap_err_val"]
      ],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_pid"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 264n]], 0n],
              0n
            ],
            [sym("call"), "rt_w2p_actor_ensure_self"]
          ],
          [
            sym("let"),
            [
              [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
              [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
              [
                sym("my_node"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0n]],
              [sym("tailcall"), "rt_w2p_send_remote", sym("raw_pid"), sym("dst_node"), sym("msg")]
            ],
            [
              sym("let*"),
              [
                [sym("mw"), sym("i64"), [sym("val->i64"), sym("msg")]],
                [sym("is_fx"), sym("b1"), [sym("=="), [sym("and"), sym("mw"), 7n], 0n]],
                [sym("is_nil"), sym("b1"), [sym("=="), sym("mw"), 7n]],
                [sym("is_t"), sym("b1"), [sym("=="), sym("mw"), [sym("val->i64"), [sym("true")]]]],
                [sym("enc"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("or"), sym("is_fx"), sym("is_nil"), sym("is_t")],
                [
                  sym("progn"),
                  [sym("set!"), sym("enc"), [sym("call"), "rt_w2p_msg_alloc", 0n]],
                  [
                    sym("if"),
                    [sym("=="), sym("enc"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("enc")],
                    16n,
                    [sym("if"), sym("is_t"), [sym("or"), [sym("shl"), 1n, 59n], 1n], [sym("shl"), 1n, 59n]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("enc")],
                    24n,
                    [sym("if"), sym("is_t"), 0n, sym("mw")]
                  ]
                ],
                [sym("set!"), sym("enc"), [sym("call"), "rt_wire_encode", sym("msg"), 256n]]
              ],
              [
                sym("let"),
                [[sym("act"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), sym("act"), 0n],
                    [sym("=="), [sym("call"), "rt_w2p_actor_send_if_alive", sym("act"), sym("enc")], 0n]
                  ],
                  [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                ]
              ],
              [sym("ret"), sym("msg")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_recv_mbox_impl",
      [[sym("dl_ns"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [
        sym("let"),
        [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69720n]], 0n], 0n],
          [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc0")]
        ],
        [
          sym("let"),
          [
            [
              sym("act"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 264n]], 0n]
            ],
            [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
          ],
          [
            sym("if"),
            [sym("=="), sym("act"), 0n],
            [sym("set!"), sym("act"), [sym("call"), "rt_w2p_actor_ensure_self"]]
          ],
          [
            sym("while"),
            [sym("=="), 1n, 1n],
            [
              sym("let*"),
              [
                [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 24n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("m"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), [sym("load-acq"), sym("i64"), sym("ap"), 16n], 0n],
                    [
                      sym("let"),
                      [[sym("raw"), sym("i64"), [sym("xchg"), sym("i64"), sym("ap"), 16n, 0n]]],
                      [
                        sym("if"),
                        [sym("!="), sym("raw"), 0n],
                        [
                          sym("if"),
                          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("raw")], 0n], 0n],
                          [sym("set!"), sym("m"), sym("raw")],
                          [
                            sym("let"),
                            [[sym("rev"), sym("i64"), 0n], [sym("c"), sym("i64"), sym("raw")]],
                            [
                              sym("while"),
                              [sym("!="), sym("c"), 0n],
                              [
                                sym("let"),
                                [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 0n, sym("rev")],
                                [sym("set!"), sym("rev"), sym("c")],
                                [sym("set!"), sym("c"), sym("nx")]
                              ]
                            ],
                            [
                              sym("store"),
                              sym("i64"),
                              sym("ap"),
                              24n,
                              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rev")], 0n]
                            ],
                            [sym("set!"), sym("m"), sym("rev")]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("m"), 0n],
                    [
                      sym("progn"),
                      [sym("if"), [sym("=="), sym("dl_ns"), 0n], [sym("ret"), [null], 0n]],
                      [
                        sym("let"),
                        [[sym("s1"), sym("i64"), [sym("+"), [sym("xadd"), sym("i64"), sym("ap"), 32n, 1n], 1n]]],
                        [
                          sym("if"),
                          [sym("!="), [sym("load-acq"), sym("i64"), sym("ap"), 16n], 0n],
                          [sym("progn"), [sym("xadd"), sym("i64"), sym("ap"), 32n, -1n], [sym("continue")]]
                        ],
                        [
                          sym("impl"),
                          [sym("static"), [sym("progn")]],
                          [
                            sym("linux"),
                            [
                              sym("if"),
                              [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                                0n
                              ],
                              [
                                sym("progn"),
                                [sym("xadd"), sym("i64"), sym("ap"), 32n, -1n],
                                [sym("call-void"), "rt_lib_stop_check"],
                                [sym("ret"), [null], 0n]
                              ]
                            ]
                          ],
                          [
                            sym("apple"),
                            [
                              sym("if"),
                              [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                                0n
                              ],
                              [
                                sym("progn"),
                                [sym("xadd"), sym("i64"), sym("ap"), 32n, -1n],
                                [sym("call-void"), "rt_lib_stop_check"],
                                [sym("ret"), [null], 0n]
                              ]
                            ]
                          ],
                          [
                            sym("android"),
                            [
                              sym("if"),
                              [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                                0n
                              ],
                              [
                                sym("progn"),
                                [sym("xadd"), sym("i64"), sym("ap"), 32n, -1n],
                                [sym("call-void"), "rt_lib_stop_check"],
                                [sym("ret"), [null], 0n]
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("dl_ns"), 0n],
                          [
                            sym("let"),
                            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                            [
                              sym("if"),
                              [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
                              [sym("progn"), [sym("xadd"), sym("i64"), sym("ap"), 32n, -1n], [sym("ret"), [null], 0n]]
                            ],
                            [
                              sym("let*"),
                              [
                                [sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]],
                                [sym("sec"), sym("i64"), [sym("udiv"), sym("rem"), 1000000000n]],
                                [sym("nsec"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("sec"), 1000000000n]]],
                                [sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                              ],
                              [sym("store"), sym("i64"), sym("tsp"), 0n, sym("sec")],
                              [sym("store"), sym("i64"), sym("tsp"), 8n, sym("nsec")],
                              [
                                sym("sys-void"),
                                sym("futex"),
                                [sym("+"), sym("act"), 32n],
                                128n,
                                [sym("and"), sym("s1"), 4294967295n],
                                sym("ts_i"),
                                0n,
                                0n
                              ]
                            ]
                          ],
                          [
                            sym("sys-void"),
                            sym("futex"),
                            [sym("+"), sym("act"), 32n],
                            128n,
                            [sym("and"), sym("s1"), 4294967295n],
                            0n,
                            0n,
                            0n
                          ]
                        ],
                        [sym("xadd"), sym("i64"), sym("ap"), 32n, -1n]
                      ],
                      [sym("continue")]
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("ap"),
                  24n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n]
                ]
              ],
              [
                sym("let"),
                [[sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16n]]],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("fl"), [sym("shl"), 1n, 59n]], 0n],
                  [
                    sym("let"),
                    [[sym("imm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24n]]],
                    [sym("call-void"), "rt_w2p_msg_free", sym("m")],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("fl"), 1n], 0n],
                      [sym("ret"), [sym("true")], 1n],
                      [sym("ret"), [sym("i64->val"), sym("imm")], 1n]
                    ]
                  ]
                ]
              ],
              [
                sym("let-mv"),
                [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                [sym("call"), "rt_wire_decode", sym("m")],
                [sym("call-void"), "rt_w2p_msg_free", sym("m")],
                [
                  sym("let"),
                  [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                  [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69720n]], 0n], 0n],
                    [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")]
                  ]
                ],
                [sym("if"), [sym("!="), sym("ok"), 0n], [sym("ret"), sym("mv"), 1n]]
              ]
            ]
          ],
          [sym("ret"), [null], 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_recv",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]
        ],
        [sym("tailcall"), "rt_w2p_sb_cap_err_val"]
      ],
      [
        sym("let"),
        [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
        [
          sym("if"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7n], 1n],
          [
            sym("let"),
            [
              [
                sym("hd"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 8n]
              ],
              [
                sym("tl"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 16n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), [sym("val->i64"), sym("hd")], 7n], 1n],
              [sym("tailcall"), "rt_w2p_err_type_val"]
            ],
            [sym("tc-store"), sym("root-stash"), sym("tl")],
            [
              sym("ret"),
              [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hd")], 1n]], 8n]
            ]
          ]
        ]
      ],
      [
        sym("let-mv"),
        [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
        [sym("call"), "rt_w2p_recv_mbox_impl", -1n],
        [sym("ret"), sym("mv")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_recv_timeout",
      [[sym("ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]
        ],
        [sym("tailcall"), "rt_w2p_sb_cap_err_val"]
      ],
      [
        sym("let"),
        [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wm"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
          [
            sym("if"),
            [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7n], 1n],
            [
              sym("let*"),
              [
                [
                  sym("env"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 8n]
                ],
                [
                  sym("tl"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1n]], 16n]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("env")], 7n], 1n],
                [sym("tailcall"), "rt_w2p_err_type_val"]
              ],
              [sym("tc-store"), sym("root-stash"), sym("tl")],
              [
                sym("let*"),
                [
                  [
                    sym("hd"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("env")], 1n]], 8n]
                  ],
                  [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]]]
                ],
                [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("hd")]]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [[sym("m"), sym("i64"), [sym("sar"), sym("wm"), 3n]], [sym("dl"), sym("i64"), 0n]],
          [
            sym("if"),
            [sym(">"), sym("m"), 0n],
            [
              sym("let"),
              [
                [sym("mc"), sym("i64"), [sym("if"), [sym(">"), sym("m"), 4611686018427n], 4611686018427n, sym("m")]],
                [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
              ],
              [
                sym("if"),
                [sym(">="), sym("now"), 0n],
                [sym("set!"), sym("dl"), [sym("+"), sym("now"), [sym("*"), sym("mc"), 1000000n]]]
              ]
            ]
          ],
          [
            sym("let-mv"),
            [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
            [sym("call"), "rt_w2p_recv_mbox_impl", sym("dl")],
            [sym("if"), [sym("=="), sym("ok"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [
                [sym("mv_keep"), sym("val"), sym("mv")],
                [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]]]
              ],
              [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_recv_stash_take",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]
        ],
        [sym("tailcall"), "rt_w2p_sb_cap_err_val"]
      ],
      [
        sym("let"),
        [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
        [sym("tc-store"), sym("root-stash"), [null]],
        [sym("ret"), [sym("if"), [sym("=="), [sym("val->i64"), sym("st")], 0n], [null], sym("st")]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_recv_stash_put",
      [[sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]
        ],
        [sym("tailcall"), "rt_w2p_sb_cap_err_val"]
      ],
      [
        sym("if"),
        [sym("!="), [sym("val->i64"), sym("lst")], 7n],
        [
          sym("progn"),
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("lst")], 7n], 1n],
            [sym("tailcall"), "rt_w2p_err_type_val"]
          ],
          [
            sym("let"),
            [[sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
            [
              sym("if"),
              [sym(">"), sym("ad"), 0n],
              [
                sym("let"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("lst")], 1n]],
                  [
                    sym("a0"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 63424n]], 0n]
                  ],
                  [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("u>="), sym("obj"), sym("a0")], [sym("u<"), sym("obj"), sym("cur_hp")]],
                  [
                    sym("let"),
                    [
                      [
                        sym("top"),
                        sym("ptr"),
                        [
                          sym("i64->ptr"),
                          [sym("+"), [sym("+"), sym("tc"), 63424n], [sym("shl"), [sym("-"), sym("ad"), 1n], 5n]]
                        ]
                      ]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("top"),
                      16n,
                      [sym("or"), [sym("load"), sym("i64"), sym("top"), 16n], 1n]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tc-store"), sym("root-stash"), sym("lst")],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_b_recv_deadline",
      [[sym("ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]
        ],
        [sym("tailcall"), "rt_w2p_sb_cap_err_val"]
      ],
      [
        sym("let"),
        [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]]],
        [sym("if"), [sym("=="), sym("wm"), 7n], [sym("ret"), [sym("i64->val"), -8n]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wm"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("sar"), sym("wm"), 3n]]],
          [sym("if"), [sym("<="), sym("m"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
          [
            sym("let"),
            [
              [sym("mc"), sym("i64"), [sym("if"), [sym(">"), sym("m"), 1000000000n], 1000000000n, sym("m")]],
              [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
            ],
            [sym("if"), [sym("<"), sym("now"), 0n], [sym("ret"), [sym("i64->val"), 0n]]],
            [
              sym("let*"),
              [
                [sym("dl"), sym("i64"), [sym("+"), sym("now"), [sym("*"), sym("mc"), 1000000n]]],
                [sym("mx"), sym("i64"), 1152921504606846975n],
                [sym("clamped"), sym("i64"), [sym("if"), [sym("u>"), sym("dl"), sym("mx")], sym("mx"), sym("dl")]]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("clamped"), 3n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_recv_mbox_raw",
      [[sym("dl"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("=="), [sym("and"), [sym("tc-load"), sym("caps-mask")], 32n], 0n]
        ],
        [sym("tailcall"), "rt_w2p_sb_cap_err_val"]
      ],
      [
        sym("let"),
        [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dl")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wd"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let-mv"),
          [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
          [sym("call"), "rt_w2p_recv_mbox_impl", [sym("sar"), sym("wd"), 3n]],
          [sym("if"), [sym("=="), sym("ok"), 0n], [sym("ret"), [null]]],
          [
            sym("let"),
            [
              [sym("mv_keep"), sym("val"), sym("mv")],
              [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]]]
            ],
            [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_monitor",
      [[sym("pid"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 32n],
      [
        sym("let"),
        [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5n]], 0n], 248n],
              72n
            ]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_pid"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("call-void"), "rt_w2p_enter_multicore"],
        [
          sym("let*"),
          [
            [sym("self_act"), sym("i64"), [sym("call"), "rt_w2p_actor_ensure_self"]],
            [
              sym("raw_pid"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pid")], 5n]], 8n]
            ],
            [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32n]],
            [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295n]],
            [
              sym("my_node"),
              sym("i64"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0n]],
            [
              sym("let"),
              [[sym("target"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
              [
                sym("if"),
                [sym("!="), sym("target"), 0n],
                [
                  sym("let"),
                  [
                    [sym("mn"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]],
                    [sym("mlk"), sym("i64"), [sym("+"), sym("target"), 48n]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("mn"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("mlk")],
                  [
                    sym("if"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 40n], 0n],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("mn")],
                        0n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("mn")],
                        8n,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 56n]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 56n, sym("mn")],
                      [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                      [sym("ret"), [sym("true")]]
                    ]
                  ],
                  [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                  [sym("call-void"), "rt_w2p_mon_free", sym("mn")]
                ]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("np"),
                sym("val"),
                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_noproc"]]
              ],
              [sym("dn"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_down"]]],
              [
                sym("msg_val"),
                sym("val"),
                [
                  sym("call"),
                  "rt_b_cons",
                  sym("dn"),
                  [sym("call"), "rt_b_cons", sym("pid"), [sym("call"), "rt_b_cons", sym("np"), [null]]]
                ]
              ],
              [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg_val"), 0n]]
            ],
            [sym("call-void"), "rt_w2p_actor_push_msg", sym("self_act"), sym("enc")],
            [sym("ret"), [sym("true")]]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Returns Wave 2 Parallel distributed TCP actor transport: node-listen, node-connect,
 * ALIEN_NODE_COOKIE ALNODE02 HMAC-SHA256 mutual auth handshake, and framed wire dispatch.
 */
export function xaAirRtW2pTcpRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_env_get",
      [[sym("key_ptr"), sym("i64")], [sym("key_len"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("ep"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
          ]
        ],
        [sym("if"), [sym("=="), sym("ep"), 0n], [sym("ret"), 0n, 0n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("ent"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]]],
            [sym("if"), [sym("=="), sym("ent"), 0n], [sym("ret"), 0n, 0n]],
            [
              sym("let"),
              [[sym("match"), sym("i64"), 1n], [sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("key_len")],
                [
                  sym("let"),
                  [
                    [
                      sym("ce"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], sym("i")]]
                    ],
                    [
                      sym("ck"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("key_ptr")], sym("i")]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("ce"), 0n], [sym("!="), sym("ce"), sym("ck")]],
                    [sym("progn"), [sym("set!"), sym("match"), 0n], [sym("break")]]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("match"), 0n],
                [
                  sym("let"),
                  [[sym("vptr"), sym("i64"), [sym("+"), sym("ent"), sym("key_len")]], [sym("vlen"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("vptr")], sym("vlen")]],
                      0n
                    ],
                    [sym("set!"), sym("vlen"), [sym("+"), sym("vlen"), 1n]]
                  ],
                  [sym("ret"), sym("vptr"), sym("vlen")]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("ep"), [sym("+"), sym("ep"), 8n]]
        ],
        [sym("ret"), 0n, 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_cookie_get",
      null,
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
        [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "rt_d_w2p_env_cookie"]], 18n],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("vp"), 0n], [sym("<"), sym("vl"), 16n], [sym(">"), sym("vl"), 256n]],
          [sym("ret"), 0n, 0n]
        ],
        [sym("ret"), sym("vp"), sym("vl")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_parse_ipv4",
      [[sym("s_ptr"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("slen"), 9n],
        [
          sym("let"),
          [
            [sym("lc"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w2p_localhost"]]],
            [sym("eq_p"), sym("i64"), 1n],
            [sym("k"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), 9n],
            [
              sym("if"),
              [
                sym("!="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("k")]],
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("lc")], sym("k")]]
              ],
              [sym("progn"), [sym("set!"), sym("eq_p"), 0n], [sym("break")]]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [sym("if"), [sym("!="), sym("eq_p"), 0n], [sym("ret"), 16777343n]]
        ]
      ],
      [
        sym("let"),
        [
          [sym("out"), sym("i64"), 0n],
          [sym("shift"), sym("i64"), 0n],
          [sym("pos"), sym("i64"), 0n],
          [sym("oct"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("oct"), 4n],
          [sym("if"), [sym(">="), sym("pos"), sym("slen")], [sym("ret"), -1n]],
          [
            sym("let"),
            [
              [
                sym("d0"),
                sym("i64"),
                [
                  sym("-"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                  48n
                ]
              ]
            ],
            [sym("if"), [sym("or"), [sym("<"), sym("d0"), 0n], [sym(">"), sym("d0"), 9n]], [sym("ret"), -1n]],
            [
              sym("let"),
              [[sym("val_o"), sym("i64"), sym("d0")]],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
              [
                sym("while"),
                [sym("<"), sym("pos"), sym("slen")],
                [
                  sym("let"),
                  [
                    [
                      sym("d"),
                      sym("i64"),
                      [
                        sym("-"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                        48n
                      ]
                    ]
                  ],
                  [sym("if"), [sym("or"), [sym("<"), sym("d"), 0n], [sym(">"), sym("d"), 9n]], [sym("break")]],
                  [sym("set!"), sym("val_o"), [sym("+"), [sym("*"), sym("val_o"), 10n], sym("d")]],
                  [sym("if"), [sym(">"), sym("val_o"), 255n], [sym("ret"), -1n]],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ]
              ],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), [sym("shl"), sym("val_o"), sym("shift")]]],
              [sym("set!"), sym("shift"), [sym("+"), sym("shift"), 8n]],
              [sym("set!"), sym("oct"), [sym("+"), sym("oct"), 1n]],
              [
                sym("if"),
                [sym("<"), sym("oct"), 4n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym(">="), sym("pos"), sym("slen")],
                      [
                        sym("!="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                        46n
                      ]
                    ],
                    [sym("ret"), -1n]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
                ]
              ]
            ]
          ]
        ],
        [sym("if"), [sym("!="), sym("pos"), sym("slen")], [sym("ret"), -1n]],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_bind_addr",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
        [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "rt_d_w2p_env_bind"]], 16n],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("vp"), 0n], [sym("=="), sym("vl"), 0n]],
          [sym("ret"), 16777343n]
        ],
        [
          sym("let"),
          [[sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", sym("vp"), sym("vl")]]],
          [
            sym("if"),
            [sym("<"), sym("ip"), 0n],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_bind"]]
          ],
          [sym("ret"), sym("ip")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_hmac_sha256_raw",
      [
        [sym("k_ptr"), sym("i64")],
        [sym("k_len"), sym("i64")],
        [sym("m_ptr"), sym("i64")],
        [sym("m_len"), sym("i64")],
        [sym("out32"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_hmac_sha256_raw",
        sym("k_ptr"),
        sym("k_len"),
        sym("m_ptr"),
        sym("m_len"),
        sym("out32")
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_mac",
      [
        [sym("lbl8_ptr"), sym("i64")],
        [sym("n1_ptr"), sym("i64")],
        [sym("n2_ptr"), sym("i64")],
        [sym("out32"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
        [sym("call"), "rt_w2p_cookie_get"],
        [sym("if"), [sym("=="), sym("ck_p"), 0n], [sym("ret"), 0n]],
        [
          sym("let"),
          [[sym("buf"), sym("ptr"), [sym("alloca"), 72n]]],
          [sym("memcpy"), sym("buf"), [sym("i64->ptr"), sym("lbl8_ptr")], 8n],
          [sym("memcpy"), [sym("ptr+"), sym("buf"), 8n], [sym("i64->ptr"), sym("n1_ptr")], 32n],
          [sym("memcpy"), [sym("ptr+"), sym("buf"), 40n], [sym("i64->ptr"), sym("n2_ptr")], 32n],
          [
            sym("call-void"),
            "rt_w2p_hmac_sha256_raw",
            sym("ck_p"),
            sym("ck_l"),
            [sym("ptr->i64"), sym("buf")],
            72n,
            sym("out32")
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_ct_eq",
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("acc"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("set!"),
            sym("acc"),
            [
              sym("or"),
              sym("acc"),
              [
                sym("xor"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("a")], sym("i")]],
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("b")], sym("i")]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("acc"), 0n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_hs_reg",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
          [sym("v"), sym("i64"), [sym("+"), sym("fd"), 1n]],
          [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]]]],
                [
                  sym("if"),
                  [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], 0n],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("sp"), 0n, 0n, sym("v")],
                    [sym("if"), sym("ok"), [sym("ret"), 1n]]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("start"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hs_next"]], 0n, 1n],
                  31n
                ]
              ],
              [sym("d"), sym("i64"), 0n],
              [sym("ev_done"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("d"), 32n],
              [
                sym("let*"),
                [
                  [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("start"), sym("d")], 31n]],
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("idx"), 3n]]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("sp"), 0n, sym("cur"), [sym("or"), sym("cur"), sym("e_bit")]],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                        [sym("store-rel"), sym("i64"), sym("sp"), 0n, [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]],
                        [
                          sym("let"),
                          [[sym("wt"), sym("i64"), 0n]],
                          [
                            sym("while"),
                            [
                              sym("and"),
                              [sym("<"), sym("wt"), 100000n],
                              [sym("!="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], 0n]
                            ],
                            [sym("sys-void"), sym("sched_yield")],
                            [sym("set!"), sym("wt"), [sym("+"), sym("wt"), 1n]]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], 0n],
                          [
                            sym("let-mv"),
                            [[sym("o2"), sym("i64")], [sym("ok2"), sym("b1")]],
                            [sym("cas"), sym("i64"), sym("sp"), 0n, 0n, sym("v")],
                            [sym("if"), sym("ok2"), [sym("ret"), 1n]]
                          ]
                        ],
                        [sym("set!"), sym("ev_done"), 1n],
                        [sym("break")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("d"), [sym("+"), sym("d"), 1n]]
            ],
            [sym("if"), [sym("=="), sym("ev_done"), 0n], [sym("ret"), 0n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_hs_rel",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
          [sym("v"), sym("i64"), [sym("+"), sym("fd"), 1n]],
          [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]],
          [sym("d_bit"), sym("i64"), [sym("shl"), 1n, 41n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 32n],
          [
            sym("let*"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]]],
              [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), sym("cur"), sym("v")],
                [sym("=="), sym("cur"), [sym("or"), sym("v"), sym("e_bit")]],
                [sym("=="), sym("cur"), [sym("or"), sym("v"), sym("d_bit")]]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]],
                [
                  sym("if"),
                  [sym("=="), sym("cur"), sym("v")],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("sp"), 0n, sym("v"), 0n],
                    [sym("if"), sym("ok"), [sym("ret"), 1n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("cur"), sym("e_bit")], 0n],
                  [sym("progn"), [sym("sys-void"), sym("sched_yield")], [sym("continue")]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("cur"), sym("d_bit")], 0n],
                  [sym("progn"), [sym("store-rel"), sym("i64"), sym("sp"), 0n, 0n], [sym("ret"), 0n]]
                ],
                [sym("ret"), 0n]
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
      "rt_w2p_cpend_claim",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_conn_pend"]],
          [
            sym("s0"),
            sym("i64"),
            [
              sym("and"),
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cpend_next"]], 0n, 1n],
              255n
            ]
          ],
          [sym("idx"), sym("i64"), [sym("if"), [sym("=="), sym("s0"), 0n], 1n, sym("s0")]],
          [sym("d"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("d"), 255n],
          [
            sym("let*"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 3n]]]],
              [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("and"), [sym("shr"), sym("cur"), 62n], 1n], 0n],
              [
                sym("let*"),
                [
                  [sym("ng"), sym("i64"), [sym("and"), [sym("+"), [sym("shr"), sym("cur"), 48n], 1n], 8191n]],
                  [sym("nv"), sym("i64"), [sym("or"), [sym("shl"), sym("ng"), 48n], [sym("shl"), 1n, 62n]]]
                ],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [sym("cas"), sym("i64"), sym("sp"), 0n, sym("cur"), sym("nv")],
                  [sym("if"), sym("ok"), [sym("ret"), [sym("or"), [sym("shl"), sym("ng"), 8n], sym("idx")]]]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
          [sym("if"), [sym(">="), sym("idx"), 256n], [sym("set!"), sym("idx"), 1n]],
          [sym("set!"), sym("d"), [sym("+"), sym("d"), 1n]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_read_exact",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), 0n],
          [sym("pfd"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("apfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ats"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("impl"),
            [sym("static"), [sym("progn")]],
            [
              sym("linux"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("ret"), 0n]
              ],
              [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
              [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
              [sym("store"), sym("i64"), sym("ts"), 8n, 100000000n],
              [
                sym("let"),
                [
                  [
                    sym("prc"),
                    sym("i64"),
                    [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ]
            ],
            [
              sym("android"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("ret"), 0n]
              ],
              [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
              [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
              [sym("store"), sym("i64"), sym("ts"), 8n, 100000000n],
              [
                sym("let"),
                [
                  [
                    sym("prc"),
                    sym("i64"),
                    [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1n, [sym("ptr->i64"), sym("ts")], 0n, 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ]
            ],
            [
              sym("apple"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("ret"), 0n]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("apfd")],
                0n,
                [sym("trunc"), sym("i32"), sym("fd")]
              ],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("apfd")], 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("apfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ats")], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ats")], 8n, 100000000n],
              [
                sym("let"),
                [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("apfd"), 1n, sym("ats"), 0n, 8n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ]
            ]
          ],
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
                  [sym("+"), sym("buf"), sym("off")],
                  [sym("-"), sym("n"), sym("off")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), 0n]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tcp_write_until",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("cnt"), sym("i64")],
        [sym("dl_ns"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), 0n],
          [sym("pfd"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("cnt")],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sys"),
                  sym("sendto"),
                  sym("fd"),
                  [sym("+"), sym("buf"), sym("off")],
                  [sym("-"), sym("cnt"), sym("off")],
                  16448n,
                  0n,
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("rc"), 0n],
              [sym("progn"), [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]], [sym("continue")]]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [sym("if"), [sym("!="), sym("rc"), -11n], [sym("ret"), -1n]],
            [
              sym("let"),
              [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
                [sym("ret"), -1n]
              ],
              [
                sym("let"),
                [[sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]]],
                [sym("store"), sym("i64"), sym("ts"), 0n, [sym("udiv"), sym("rem"), 1000000000n]],
                [sym("store"), sym("i64"), sym("ts"), 8n, [sym("urem"), sym("rem"), 1000000000n]],
                [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
                [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 4n]],
                [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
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
                  [sym("if"), [sym("<="), sym("prc"), 0n], [sym("ret"), -1n]],
                  [
                    sym("let"),
                    [
                      [
                        sym("rev"),
                        sym("i64"),
                        [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6n]], 65535n]
                      ]
                    ],
                    [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56n], 0n], [sym("ret"), -1n]]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tcp_lock_until",
      [[sym("lock_ptr"), sym("i64")], [sym("dl_ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lock_ptr")]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("=="), [sym("load-acq"), sym("i64"), sym("lp"), 0n], 0n],
            [
              sym("let-mv"),
              [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
              [sym("cas"), sym("i64"), sym("lp"), 0n, 0n, 1n],
              [sym("if"), sym("ok"), [sym("ret"), 0n]]
            ]
          ],
          [
            sym("let"),
            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("now"), 0n], [sym(">="), sym("now"), sym("dl_ns")]],
              [sym("ret"), -1n]
            ],
            [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
            [sym("store"), sym("i64"), sym("ts"), 8n, 100000n],
            [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n]
          ]
        ],
        [sym("ret"), -1n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_nsec_server_hs",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tv"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("store"), sym("i64"), sym("tv"), 0n, 5n],
        [sym("store"), sym("i64"), sym("tv"), 8n, 0n],
        [
          sym("if"),
          [
            sym("<"),
            [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let-mv"),
          [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
          [sym("call"), "rt_w2p_cookie_get"],
          [sym("if"), [sym("=="), sym("ck_p"), 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("sbuf"), sym("ptr"), [sym("alloca"), 40n]],
            [sym("ns_p"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("sbuf")], 8n]],
            [sym("cbuf"), sym("ptr"), [sym("alloca"), 64n]],
            [sym("nc_p"), sym("i64"), [sym("ptr->i64"), sym("cbuf")]],
            [sym("cmac_p"), sym("i64"), [sym("+"), sym("nc_p"), 32n]],
            [sym("exp_p"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
            [sym("smac_p"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]
          ],
          [
            sym("memcpy"),
            sym("sbuf"),
            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]]],
            8n
          ],
          [
            sym("if"),
            [sym("!="), [sym("sys"), sym("getrandom"), sym("ns_p"), 32n, 0n], 32n],
            [sym("ret"), 0n]
          ],
          [
            sym("let"),
            [[sym("wn1"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
            [sym("if"), [sym("<"), sym("wn1"), 0n], [sym("ret"), 0n]],
            [
              sym("if"),
              [
                sym("<"),
                [
                  sym("call"),
                  "rt_w2p_tcp_write_until",
                  sym("fd"),
                  [sym("ptr->i64"), sym("sbuf")],
                  40n,
                  [sym("+"), sym("wn1"), 5000000000n]
                ],
                0n
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("rrc"), sym("i64"), -4n]],
            [
              sym("while"),
              [sym("=="), sym("rrc"), -4n],
              [sym("set!"), sym("rrc"), [sym("sys"), sym("recvfrom"), sym("fd"), sym("nc_p"), 64n, 256n, 0n, 0n]]
            ],
            [sym("if"), [sym("!="), sym("rrc"), 64n], [sym("ret"), 0n]]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("call"),
                "rt_w2p_mac",
                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_c"]],
                sym("ns_p"),
                sym("nc_p"),
                sym("exp_p")
              ],
              0n
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w2p_ct_eq", sym("exp_p"), sym("cmac_p"), 32n], 0n],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("call"),
                "rt_w2p_mac",
                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_s"]],
                sym("nc_p"),
                sym("ns_p"),
                sym("smac_p")
              ],
              0n
            ],
            [sym("ret"), 0n]
          ],
          [sym("if"), [sym("=="), [sym("call"), "rt_w2p_hs_rel", sym("fd")], 0n], [sym("ret"), 0n]],
          [
            sym("let*"),
            [
              [sym("cnt_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_tcp_conn_cnt"]]],
              [sym("prev"), sym("i64"), [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, 1n]]
            ],
            [
              sym("if"),
              [sym("u>="), sym("prev"), 128n],
              [
                sym("progn"),
                [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, -1n],
                [
                  sym("let"),
                  [[sym("wn_c"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                  [
                    sym("if"),
                    [sym(">="), sym("wn_c"), 0n],
                    [
                      sym("call"),
                      "rt_w2p_tcp_write_until",
                      sym("fd"),
                      [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]],
                      8n,
                      [sym("+"), sym("wn_c"), 5000000000n]
                    ]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("let"),
              [[sym("wn2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("<"), sym("wn2"), 0n],
                  [
                    sym("<"),
                    [
                      sym("call"),
                      "rt_w2p_tcp_write_until",
                      sym("fd"),
                      sym("smac_p"),
                      32n,
                      [sym("+"), sym("wn2"), 5000000000n]
                    ],
                    0n
                  ]
                ],
                [sym("progn"), [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, -1n], [sym("ret"), 0n]]
              ]
            ],
            [sym("store"), sym("i64"), sym("tv"), 0n, 30n],
            [sym("store"), sym("i64"), sym("tv"), 8n, 0n],
            [
              sym("if"),
              [
                sym("<"),
                [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
                0n
              ],
              [sym("progn"), [sym("xadd"), sym("i64"), sym("cnt_p"), 0n, -1n], [sym("ret"), 0n]]
            ],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_nsec_client_hs",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tv"), sym("ptr"), [sym("alloca"), 16n]]],
        [sym("store"), sym("i64"), sym("tv"), 0n, 5n],
        [sym("store"), sym("i64"), sym("tv"), 8n, 0n],
        [
          sym("if"),
          [
            sym("<"),
            [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
            0n
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let-mv"),
          [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
          [sym("call"), "rt_w2p_cookie_get"],
          [sym("if"), [sym("=="), sym("ck_p"), 0n], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("sbuf"), sym("ptr"), [sym("alloca"), 40n]],
            [sym("ns_p"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("sbuf")], 8n]],
            [sym("cbuf"), sym("ptr"), [sym("alloca"), 64n]],
            [sym("nc_p"), sym("i64"), [sym("ptr->i64"), sym("cbuf")]],
            [sym("cmac_p"), sym("i64"), [sym("+"), sym("nc_p"), 32n]],
            [sym("smac_rx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]],
            [sym("smac_exp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32n]]]
          ],
          [
            sym("let"),
            [[sym("r1"), sym("i64"), -4n]],
            [
              sym("while"),
              [sym("=="), sym("r1"), -4n],
              [
                sym("set!"),
                sym("r1"),
                [sym("sys"), sym("recvfrom"), sym("fd"), [sym("ptr->i64"), sym("sbuf")], 40n, 256n, 0n, 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("r1"), 40n],
              [
                sym("progn"),
                [sym("if"), [sym("=="), sym("r1"), 0n], [sym("ret"), 2n]],
                [sym("if"), [sym(">"), sym("r1"), 0n], [sym("ret"), 4n]],
                [sym("if"), [sym("=="), sym("r1"), -11n], [sym("ret"), 3n]],
                [sym("ret"), 5n]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load"), sym("i64"), sym("sbuf"), 0n],
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]]],
                0n
              ]
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [sym("!="), [sym("sys"), sym("getrandom"), sym("nc_p"), 32n, 0n], 32n],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("call"),
                "rt_w2p_mac",
                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_c"]],
                sym("ns_p"),
                sym("nc_p"),
                sym("cmac_p")
              ],
              0n
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("let"),
            [[sym("wn3"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
            [sym("if"), [sym("<"), sym("wn3"), 0n], [sym("ret"), 0n]],
            [
              sym("if"),
              [
                sym("<"),
                [
                  sym("call"),
                  "rt_w2p_tcp_write_until",
                  sym("fd"),
                  sym("nc_p"),
                  64n,
                  [sym("+"), sym("wn3"), 5000000000n]
                ],
                0n
              ],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("r2"), sym("i64"), -4n]],
            [
              sym("while"),
              [sym("=="), sym("r2"), -4n],
              [
                sym("set!"),
                sym("r2"),
                [sym("sys"), sym("recvfrom"), sym("fd"), sym("smac_rx"), 32n, 256n, 0n, 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("r2"), 32n],
              [sym("ret"), [sym("if"), [sym(">"), sym("r2"), 0n], 2n, 0n]]
            ]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("call"),
                "rt_w2p_mac",
                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_s"]],
                sym("nc_p"),
                sym("ns_p"),
                sym("smac_exp")
              ],
              0n
            ],
            [sym("ret"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_w2p_ct_eq", sym("smac_exp"), sym("smac_rx"), 32n], 0n],
            [sym("ret"), 0n]
          ],
          [sym("store"), sym("i64"), sym("tv"), 0n, 0n],
          [sym("store"), sym("i64"), sym("tv"), 8n, 0n],
          [
            sym("if"),
            [
              sym("<"),
              [sym("sys"), sym("setsockopt"), sym("fd"), 1n, 20n, [sym("ptr->i64"), sym("tv")], 16n],
              0n
            ],
            [sym("ret"), 0n]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_peer_lookup",
      [[sym("nid"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("plk"), sym("i64"), [sym("sym-addr"), "rt_peer_lock"]],
          [sym("bkt"), sym("i64"), [sym("and"), sym("nid"), 255n]],
          [sym("bkts"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_peer_buckets"]]]
        ],
        [sym("call-void"), "rt_spin_lock", sym("plk")],
        [
          sym("let"),
          [[sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8n, 0n]]],
          [
            sym("while"),
            [sym("!="), sym("cur"), 0n],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("nid")],
              [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("plk")], [sym("ret"), sym("cur")]]
            ],
            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("plk")],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_validate_wire",
      [
        [sym("cur"), sym("i64")],
        [sym("end"), sym("i64")],
        [sym("depth"), sym("i64")],
        [sym("sym_bgt_ptr"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym(">="), sym("depth"), 256n], [sym("u>="), sym("cur"), sym("end")]],
        [sym("ret"), 0n]
      ],
      [
        sym("let*"),
        [
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("sym_bgt_ptr")]],
          [sym("nb"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]]
        ],
        [sym("if"), [sym("<"), sym("nb"), 0n], [sym("ret"), 0n]],
        [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb")]
      ],
      [
        sym("let"),
        [
          [
            sym("op"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cur")], 0n]]
          ]
        ],
        [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]],
        [
          sym("if"),
          [sym("=="), sym("op"), 1n],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
              [sym("if"), [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")], [sym("ret"), 0n]],
              [sym("ret"), [sym("+"), sym("cur"), 8n]]
            ]
          ]
        ],
        [sym("if"), [sym("=="), sym("op"), 0n], [sym("ret"), sym("cur")]],
        [
          sym("if"),
          [sym("=="), sym("op"), 5n],
          [
            sym("let"),
            [
              [sym("c"), sym("i64"), sym("cur")],
              [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("sym_bgt_ptr")]],
              [sym("d1"), sym("i64"), [sym("+"), sym("depth"), 1n]]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [[sym("handled"), sym("i64"), 0n]],
                [
                  sym("if"),
                  [sym("and"), [sym("<"), sym("d1"), 256n], [sym("u<"), sym("c"), sym("end")]],
                  [
                    sym("let"),
                    [
                      [
                        sym("eop"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c")], 0n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("eop"), 0n],
                      [
                        sym("let"),
                        [[sym("nb1"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]]],
                        [sym("if"), [sym("<"), sym("nb1"), 0n], [sym("ret"), 0n]],
                        [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb1")],
                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]],
                        [sym("set!"), sym("handled"), 1n]
                      ],
                      [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("eop"), 1n], [sym("u<="), [sym("+"), sym("c"), 9n], sym("end")]],
                        [
                          sym("let"),
                          [
                            [sym("nb1"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]],
                            [sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 1n]]
                          ],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("<"), sym("nb1"), 0n],
                              [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3n], 3n], sym("xv")]
                            ],
                            [sym("ret"), 0n]
                          ],
                          [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb1")],
                          [sym("set!"), sym("c"), [sym("+"), sym("c"), 9n]],
                          [sym("set!"), sym("handled"), 1n]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("handled"), 0n],
                  [
                    sym("set!"),
                    sym("c"),
                    [sym("call"), "rt_w2p_validate_wire", sym("c"), sym("end"), sym("d1"), sym("sym_bgt_ptr")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>="), sym("c"), sym("end")]],
                [sym("ret"), 0n]
              ],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c")], 0n]],
                  5n
                ],
                [
                  sym("let"),
                  [[sym("nb2"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]]],
                  [sym("if"), [sym("<"), sym("nb2"), 0n], [sym("ret"), 0n]],
                  [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb2")],
                  [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("<"), sym("d1"), 256n],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c")], 0n]],
                      0n
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("nb3"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("bp"), 8n], 1n]]],
                    [sym("if"), [sym("<"), sym("nb3"), 0n], [sym("ret"), 0n]],
                    [sym("store"), sym("i64"), sym("bp"), 8n, sym("nb3")],
                    [sym("ret"), [sym("+"), sym("c"), 1n]]
                  ],
                  [
                    sym("ret"),
                    [sym("call"), "rt_w2p_validate_wire", sym("c"), sym("end"), sym("d1"), sym("sym_bgt_ptr")]
                  ]
                ]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 3n],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("n"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
              ],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]],
                  0n,
                  [sym("+"), sym("p0"), sym("n")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 4n],
          [
            sym("progn"),
            [
              sym("let"),
              [[sym("bgt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 0n]]],
              [sym("if"), [sym("<="), sym("bgt"), 0n], [sym("ret"), 0n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 0n, [sym("-"), sym("bgt"), 1n]]
            ],
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("n"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]]
              ],
              [
                sym("if"),
                [sym("or"), [sym("u>"), sym("n"), 4096n], [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]]],
                [sym("ret"), 0n]
              ],
              [sym("ret"), [sym("+"), sym("p0"), sym("n")]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 6n], [sym("=="), sym("op"), 7n]],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [
                  sym("cnt0"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]],
                [sym("rem"), sym("i64"), [sym("-"), sym("end"), sym("p0")]]
              ],
              [
                sym("if"),
                [sym("=="), sym("op"), 7n],
                [
                  sym("let"),
                  [
                    [
                      sym("mb"),
                      sym("i64"),
                      [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 16n], sym("cnt0")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("mb"), 0n], [sym("u>"), sym("cnt0"), [sym("shr"), sym("rem"), 1n]]],
                    [sym("ret"), 0n]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 16n, sym("mb")],
                  [sym("set!"), sym("cnt0"), [sym("shl"), sym("cnt0"), 1n]]
                ],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("cnt0"), sym("rem")],
                    [sym("u>"), sym("cnt0"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 8n]]
                  ],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("let"),
                [[sym("c"), sym("i64"), sym("p0")], [sym("i"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("cnt0")],
                  [
                    sym("set!"),
                    sym("c"),
                    [
                      sym("call"),
                      "rt_w2p_validate_wire",
                      sym("c"),
                      sym("end"),
                      [sym("+"), sym("depth"), 1n],
                      sym("sym_bgt_ptr")
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("c"), 0n], [sym("ret"), 0n]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ],
                [sym("ret"), sym("c")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 8n], [sym("=="), sym("op"), 11n]],
          [
            sym("ret"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8n], sym("end")], 0n, [sym("+"), sym("cur"), 8n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 2n],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 12n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [sym("sg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                [
                  sym("nl"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 12n]],
                [sym("lb"), sym("i64"), [sym("shl"), sym("nl"), 2n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("and"), [sym("!="), sym("sg"), 1n], [sym("!="), sym("sg"), -1n]],
                  [sym("=="), sym("nl"), 0n],
                  [sym("u>"), sym("nl"), 65536n],
                  [sym("u>"), sym("lb"), [sym("-"), sym("end"), sym("p0")]]
                ],
                [sym("ret"), 0n]
              ],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("p0")], [sym("-"), sym("nl"), 1n], 4n, 0n],
                  0n
                ],
                [sym("ret"), 0n]
              ],
              [sym("ret"), [sym("+"), sym("p0"), sym("lb")]]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("op"), 12n],
            [sym("=="), sym("op"), 21n],
            [sym("=="), sym("op"), 15n],
            [sym("=="), sym("op"), 16n],
            [sym("=="), sym("op"), 17n],
            [sym("=="), sym("op"), 18n]
          ],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let*"),
              [
                [
                  sym("cnt"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ],
                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4n]],
                [
                  sym("eb"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
                    8n,
                    [sym("if"), [sym("or"), [sym("=="), sym("op"), 16n], [sym("=="), sym("op"), 17n]], 4n, 1n]
                  ]
                ],
                [
                  sym("maxc"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 12n], [sym("=="), sym("op"), 21n]],
                    33554430n,
                    [
                      sym("if"),
                      [sym("or"), [sym("=="), sym("op"), 16n], [sym("=="), sym("op"), 17n]],
                      134217724n,
                      [sym("if"), [sym("=="), sym("op"), 15n], 67108864n, 268435456n]
                    ]
                  ]
                ],
                [sym("db"), sym("i64"), [sym("*"), sym("cnt"), sym("eb")]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("u>"), sym("cnt"), sym("maxc")],
                  [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("p0")]]
                ],
                [sym("ret"), 0n]
              ],
              [sym("ret"), [sym("+"), sym("p0"), sym("db")]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 13n], [sym("=="), sym("op"), 14n]],
          [
            sym("progn"),
            [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4n], sym("end")], [sym("ret"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("nf"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0n]]
                ]
              ],
              [sym("if"), [sym("u>"), sym("nf"), 33554432n], [sym("ret"), 0n]],
              [
                sym("let"),
                [
                  [
                    sym("c"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w2p_validate_wire",
                      [sym("+"), sym("cur"), 4n],
                      sym("end"),
                      [sym("+"), sym("depth"), 1n],
                      sym("sym_bgt_ptr")
                    ]
                  ],
                  [sym("db"), sym("i64"), [sym("shl"), sym("nf"), 3n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("c"), 0n], [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("c")]]],
                  [sym("ret"), 0n]
                ],
                [sym("ret"), [sym("+"), sym("c"), sym("db")]]
              ]
            ]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tcl_reserve",
      [[sym("fd"), sym("i64")], [sym("tok"), sym("i64")], [sym("plen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("raw_ab"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119n], -4096n]],
          [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
          [
            sym("ab"),
            sym("i64"),
            [sym("if"), [sym("<="), sym("raw_ab"), sym("nsz")], sym("nsz"), sym("raw_ab")]
          ],
          [sym("idx"), sym("i64"), [sym("and"), sym("tok"), 255n]],
          [sym("gen"), sym("i64"), [sym("shr"), sym("tok"), 8n]],
          [
            sym("cslot"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3n]]]
          ],
          [sym("gptr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]]],
          [sym("bms"), sym("i64"), 1n],
          [sym("waited"), sym("i64"), 0n],
          [sym("t0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
          [sym("pfd"), sym("ptr"), [sym("alloca"), 8n]],
          [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("avail"), sym("ptr"), [sym("alloca"), 8n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("c_ok"), sym("i64"), 0n], [sym("after_c"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("idx"), 0n],
              [sym("set!"), sym("c_ok"), 1n],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let*"),
                  [
                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("cslot"), 0n]],
                    [sym("cgen"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n]],
                    [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("cgen"), sym("gen")],
                    [sym("progn"), [sym("set!"), sym("c_ok"), 1n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("cnt"), 0n], [sym("u>"), [sym("+"), sym("cnt"), sym("ab")], 16777216n]],
                    [sym("break")]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [sym("cas"), sym("i64"), sym("cslot"), 0n, sym("cur"), [sym("+"), sym("cur"), sym("ab")]],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("set!"), sym("c_ok"), 1n],
                        [sym("set!"), sym("after_c"), [sym("+"), sym("cnt"), sym("ab")]],
                        [sym("break")]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("c_ok"), 0n],
              [
                sym("let*"),
                [
                  [sym("gp"), sym("i64"), [sym("xadd"), sym("i64"), sym("gptr"), 0n, sym("ab")]],
                  [sym("gtot"), sym("i64"), [sym("+"), sym("gp"), sym("ab")]],
                  [
                    sym("cap"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("idx"), 0n], [sym("u<="), sym("after_c"), 262144n]],
                      301989888n,
                      268435456n
                    ]
                  ]
                ],
                [sym("if"), [sym("u<="), sym("gtot"), sym("cap")], [sym("ret"), 1n]],
                [sym("xadd"), sym("i64"), sym("gptr"), 0n, [sym("-"), 0n, sym("ab")]],
                [
                  sym("if"),
                  [sym("!="), sym("idx"), 0n],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [
                      sym("let*"),
                      [
                        [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("cslot"), 0n]],
                        [sym("cgen"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n]],
                        [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775n]]
                      ],
                      [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("cgen"), sym("gen")], [sym("u<"), sym("cnt"), sym("ab")]],
                        [sym("break")]
                      ],
                      [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("cslot"), 0n, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                        [sym("if"), sym("ok"), [sym("break")]]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("t0"), 0n], [sym(">="), sym("now"), 0n]],
                [sym("if"), [sym(">="), [sym("-"), sym("now"), sym("t0")], 30000000000n], [sym("ret"), 0n]],
                [sym("if"), [sym(">="), sym("waited"), 30000n], [sym("ret"), 0n]]
              ]
            ],
            [sym("store"), sym("i32"), sym("pfd"), 0n, [sym("trunc"), sym("i32"), sym("fd")]],
            [
              sym("impl"),
              [sym("apple"), [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 0n]]],
              [sym("portable"), [sym("store"), sym("i16"), sym("pfd"), 4n, [sym("trunc"), sym("i16"), 8192n]]]
            ],
            [sym("store"), sym("i16"), sym("pfd"), 6n, [sym("trunc"), sym("i16"), 0n]],
            [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
            [sym("store"), sym("i64"), sym("ts"), 8n, [sym("*"), sym("bms"), 1000000n]],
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
              [sym("if"), [sym("<"), sym("prc"), 0n], [sym("ret"), 0n]],
              [
                sym("if"),
                [sym(">"), sym("prc"), 0n],
                [
                  sym("let"),
                  [
                    [
                      sym("rev"),
                      sym("i64"),
                      [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6n]], 65535n]
                    ]
                  ],
                  [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56n], 0n], [sym("ret"), 0n]],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("rev"), 8192n], 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), sym("avail"), 0n, 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("irc"),
                            sym("i64"),
                            [sym("sys"), sym("ioctl"), sym("fd"), 21531n, [sym("ptr->i64"), sym("avail")]]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("and"),
                            [sym(">="), sym("irc"), 0n],
                            [sym("u<"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("avail"), 0n]], sym("plen")]
                          ],
                          [sym("ret"), 0n]
                        ]
                      ],
                      [sym("store"), sym("i64"), sym("ts"), 0n, 0n],
                      [sym("store"), sym("i64"), sym("ts"), 8n, [sym("*"), sym("bms"), 1000000n]],
                      [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0n]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("waited"), [sym("+"), sym("waited"), sym("bms")]],
            [sym("set!"), sym("bms"), [sym("shl"), sym("bms"), 1n]],
            [sym("if"), [sym(">"), sym("bms"), 50n], [sym("set!"), sym("bms"), 50n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tcp_conn_loop",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cnt_a_i"), sym("i64"), [sym("sym-addr"), "rt_tcp_conn_cnt"]],
          [sym("hs_ok"), sym("i64"), 0n],
          [sym("tok"), sym("i64"), 0n],
          [sym("claimed"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("u<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cnt_a_i")], 0n], 128n],
          [sym("set!"), sym("hs_ok"), [sym("call"), "rt_w2p_nsec_server_hs", sym("fd")]]
        ],
        [
          sym("if"),
          [sym("!="), sym("hs_ok"), 1n],
          [sym("call"), "rt_w2p_hs_rel", sym("fd")],
          [
            sym("progn"),
            [sym("set!"), sym("tok"), [sym("call"), "rt_w2p_cpend_claim"]],
            [sym("set!"), sym("claimed"), 1n],
            [
              sym("let"),
              [
                [sym("hdr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                [sym("bgt_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_w2p_read_exact", sym("fd"), sym("hdr_i"), 12n], 0n],
                  [sym("break")]
                ],
                [
                  sym("let*"),
                  [
                    [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("hdr_i")]],
                    [sym("plen"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), 0n]]],
                    [sym("dst_pid"), sym("i64"), [sym("load"), sym("i64"), sym("hp"), 4n]]
                  ],
                  [sym("if"), [sym("u>"), sym("plen"), 16777216n], [sym("break")]],
                  [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w2p_tcl_reserve", sym("fd"), sym("tok"), sym("plen")], 0n],
                    [sym("break")]
                  ],
                  [
                    sym("let"),
                    [[sym("msg"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", sym("plen")]]],
                    [
                      sym("if"),
                      [sym("=="), sym("msg"), 0n],
                      [
                        sym("let*"),
                        [
                          [sym("raw_ab"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119n], -4096n]],
                          [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
                          [
                            sym("ab"),
                            sym("i64"),
                            [sym("if"), [sym("<="), sym("raw_ab"), sym("nsz")], sym("nsz"), sym("raw_ab")]
                          ],
                          [sym("cidx"), sym("i64"), [sym("and"), sym("tok"), 255n]],
                          [sym("cgen0"), sym("i64"), [sym("shr"), sym("tok"), 8n]]
                        ],
                        [
                          sym("xadd"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                          0n,
                          [sym("-"), 0n, sym("ab")]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("cidx"), 0n],
                          [
                            sym("let"),
                            [
                              [
                                sym("csp"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("cidx"), 3n]]]
                              ]
                            ],
                            [
                              sym("while"),
                              [sym("=="), 1n, 1n],
                              [
                                sym("let*"),
                                [
                                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("csp"), 0n]],
                                  [sym("cg"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48n], 8191n]],
                                  [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775n]]
                                ],
                                [
                                  sym("if"),
                                  [sym("or"), [sym("!="), sym("cg"), sym("cgen0")], [sym("u<"), sym("cnt"), sym("ab")]],
                                  [sym("break")]
                                ],
                                [
                                  sym("let-mv"),
                                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                  [sym("cas"), sym("i64"), sym("csp"), 0n, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                                  [sym("if"), sym("ok"), [sym("break")]]
                                ]
                              ]
                            ]
                          ]
                        ],
                        [sym("break")]
                      ]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("msg")],
                      16n,
                      [
                        sym("or"),
                        [sym("shl"), 1n, 62n],
                        [sym("shl"), 1n, 61n],
                        [sym("shl"), sym("tok"), 32n],
                        sym("plen")
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym(">"), sym("plen"), 0n],
                        [
                          sym("=="),
                          [sym("call"), "rt_w2p_read_exact", sym("fd"), [sym("+"), sym("msg"), 24n], sym("plen")],
                          0n
                        ]
                      ],
                      [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 0n, 1024n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 8n, 262144n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 16n, 65536n],
                    [
                      sym("let"),
                      [
                        [
                          sym("vend"),
                          sym("i64"),
                          [
                            sym("call"),
                            "rt_w2p_validate_wire",
                            [sym("+"), sym("msg"), 24n],
                            [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")],
                            0n,
                            sym("bgt_i")
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("!="), sym("vend"), [sym("+"), [sym("+"), sym("msg"), 24n], sym("plen")]],
                        [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                      ]
                    ],
                    [
                      sym("let"),
                      [
                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("dst_pid"), 32n]],
                        [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295n]],
                        [
                          sym("my_node"),
                          sym("i64"),
                          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("dst_node"), sym("my_node")],
                        [
                          sym("let"),
                          [[sym("act"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
                          [
                            sym("if"),
                            [
                              sym("or"),
                              [sym("=="), sym("act"), 0n],
                              [sym("=="), [sym("call"), "rt_w2p_actor_send_if_alive", sym("act"), sym("msg")], 0n]
                            ],
                            [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
                          ]
                        ],
                        [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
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
          [sym("and"), [sym("!="), sym("claimed"), 0n], [sym("!="), [sym("and"), sym("tok"), 255n], 0n]],
          [
            sym("let*"),
            [
              [sym("idx"), sym("i64"), [sym("and"), sym("tok"), 255n]],
              [
                sym("sp"),
                sym("ptr"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3n]]]
              ]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0n]]],
                [
                  sym("let-mv"),
                  [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                  [
                    sym("cas"),
                    sym("i64"),
                    sym("sp"),
                    0n,
                    sym("cur"),
                    [sym("and"), sym("cur"), [sym("xor"), -1n, [sym("shl"), 1n, 62n]]]
                  ],
                  [sym("if"), sym("ok"), [sym("break")]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("hs_ok"), 1n],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cnt_a_i")], 0n, -1n]
        ],
        [sym("sys-void"), sym("close"), sym("fd")],
        [
          sym("let*"),
          [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n]],
            [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n]],
            [sym("tid"), sym("i64"), [sym("call"), "rt_pal_thread_handle"]]
          ],
          [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_tcp_accept_loop",
      [[sym("lfd"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4n]]],
          [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("pts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8n, 50000000n],
        [
          sym("impl"),
          [sym("apple"), [sym("call-void"), "rt_pal_fcntl_nonblock", sym("lfd"), 1n]],
          [sym("portable"), [sym("progn")]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("call-void"), "rt_w2p_reap_dead_threads"],
          [
            sym("impl"),
            [
              sym("apple"),
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("break")]
              ],
              [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), sym("pfd")],
                0n,
                [sym("trunc"), sym("i32"), sym("lfd")]
              ],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4n, [sym("trunc"), sym("i16"), 1n]],
              [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pts")], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pts")], 8n, 100000000n],
              [
                sym("let"),
                [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1n, sym("pts"), 0n, 8n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("prc"), 0n], [sym("=="), sym("prc"), -4n]],
                  [sym("continue")]
                ]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
                  0n
                ],
                [sym("break")]
              ]
            ],
            [sym("portable"), [sym("progn")]]
          ],
          [
            sym("let"),
            [[sym("cfd"), sym("i64"), [sym("sys"), sym("accept4"), sym("lfd"), 0n, 0n, 524288n]]],
            [sym("if"), [sym("=="), sym("cfd"), -4n], [sym("continue")]],
            [
              sym("impl"),
              [sym("apple"), [sym("if"), [sym("=="), sym("cfd"), -11n], [sym("continue")]]],
              [sym("portable"), [sym("progn")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("cfd"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), sym("cfd"), -9n],
                    [sym("=="), sym("cfd"), -22n],
                    [sym("=="), sym("cfd"), -88n]
                  ],
                  [sym("break")]
                ],
                [sym("sys-void"), sym("nanosleep"), sym("ts_i"), 0n],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_w2p_hs_reg", sym("cfd")], 0n],
              [sym("progn"), [sym("sys-void"), sym("close"), sym("cfd")], [sym("continue")]]
            ],
            [sym("sys-void"), sym("setsockopt"), sym("cfd"), 6n, 1n, sym("one_i"), 4n],
            [
              sym("impl"),
              [
                sym("apple"),
                [
                  sym("let"),
                  [[sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("tc"), 0n],
                    [
                      sym("progn"),
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")],
                      [sym("continue")]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("tid"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_pal_thread_spawn_tc_lib",
                          [sym("sym-addr"), "rt_w2p_tcp_conn_loop"],
                          sym("cfd"),
                          sym("tc"),
                          [sym("ptr->i64"), [sym("alloca"), 8n]],
                          1n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("tid"), 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                        [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                        [sym("sys-void"), sym("close"), sym("cfd")]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("let"),
                  [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2097152n, 3n, 34n, -1n, 0n]]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                    [
                      sym("progn"),
                      [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                      [sym("sys-void"), sym("close"), sym("cfd")],
                      [sym("continue")]
                    ]
                  ],
                  [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
                  [
                    sym("let"),
                    [
                      [
                        sym("tc"),
                        sym("i64"),
                        [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 131072n], 0n, 0n, 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("tc"), 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                        [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                        [sym("sys-void"), sym("close"), sym("cfd")],
                        [sym("continue")]
                      ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, sym("stk")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 2097152n],
                    [
                      sym("let"),
                      [
                        [
                          sym("tid"),
                          sym("i64"),
                          [
                            sym("call"),
                            "rt_pal_spawn_thread",
                            [sym("sym-addr"), "rt_w2p_tcp_conn_loop"],
                            sym("cfd"),
                            sym("stk"),
                            2097152n,
                            sym("tc"),
                            1n
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("u>"), sym("tid"), -4096n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                          [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                          [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                          [sym("sys-void"), sym("close"), sym("cfd")]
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
          sym("let"),
          [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
          [
            sym("call-void"),
            "rt_w2p_dead_push",
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n],
            sym("tc"),
            [sym("call"), "rt_pal_thread_handle"]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_node_listen",
      [[sym("node_id"), sym("val")], [sym("port"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let"),
        [
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wp"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3n]],
            [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("ni"), 0n], [sym("=="), sym("ni"), 4294967295n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_id0"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("ni"), 0n],
              [sym("u>"), sym("ni"), 4294967295n],
              [sym("<"), sym("pi"), 0n],
              [sym(">"), sym("pi"), 65535n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let-mv"),
            [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
            [sym("call"), "rt_w2p_cookie_get"],
            [
              sym("if"),
              [sym("=="), sym("ck_p"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_cookie"]],
                [sym("ret"), [null]]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("baddr"), sym("i64"), [sym("call"), "rt_w2p_bind_addr"]]],
            [sym("call-void"), "rt_w2p_enter_multicore"],
            [sym("call"), "rt_w2p_actor_ensure_self"],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n, sym("ni")],
            [
              sym("store-rel"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]],
              0n,
              sym("pi")
            ],
            [
              sym("let"),
              [[sym("lid"), sym("i64"), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295n]]],
              [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("ni"), 32n], sym("lid")]]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 524289n, 0n]]],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("one"), sym("ptr"), [sym("alloca"), 4n]], [sym("sa"), sym("ptr"), [sym("alloca"), 16n]]],
                [sym("store"), sym("i32"), sym("one"), 0n, [sym("trunc"), sym("i32"), 1n]],
                [sym("sys-void"), sym("setsockopt"), sym("fd"), 1n, 2n, [sym("ptr->i64"), sym("one")], 4n],
                [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0n], 16n],
                [sym("store"), sym("i16"), sym("sa"), 0n, [sym("trunc"), sym("i16"), 2n]],
                [sym("store"), sym("i8"), sym("sa"), 2n, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8n]]],
                [sym("store"), sym("i8"), sym("sa"), 3n, [sym("trunc"), sym("i8"), sym("pi")]],
                [sym("store"), sym("i32"), sym("sa"), 4n, [sym("trunc"), sym("i32"), sym("baddr")]],
                [
                  sym("if"),
                  [sym("<"), [sym("sys"), sym("bind"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16n], 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), [sym("sys"), sym("listen"), sym("fd"), 64n], 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, sym("fd")],
                [
                  sym("impl"),
                  [
                    sym("apple"),
                    [
                      sym("let"),
                      [[sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]]],
                      [
                        sym("if"),
                        [sym("=="), sym("tc"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [
                        sym("let"),
                        [
                          [
                            sym("tid"),
                            sym("i64"),
                            [
                              sym("call"),
                              "rt_pal_thread_spawn_tc_lib",
                              [sym("sym-addr"), "rt_w2p_tcp_accept_loop"],
                              sym("fd"),
                              sym("tc"),
                              [sym("ptr->i64"), [sym("alloca"), 8n]],
                              1n
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("<"), sym("tid"), 0n],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                            [sym("ret"), [null]]
                          ]
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("true")]]
                  ],
                  [
                    sym("portable"),
                    [
                      sym("let"),
                      [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2097152n, 3n, 34n, -1n, 0n]]],
                      [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                          [sym("ret"), [null]]
                        ]
                      ],
                      [sym("sys-void"), sym("mprotect"), sym("stk"), 4096n, 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("tc"),
                            sym("i64"),
                            [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 131072n], 0n, 0n, 0n]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("tc"), 0n],
                          [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                            [sym("ret"), [null]]
                          ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584n, sym("stk")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592n, 2097152n],
                        [
                          sym("let"),
                          [
                            [
                              sym("tid"),
                              sym("i64"),
                              [
                                sym("call"),
                                "rt_pal_spawn_thread",
                                [sym("sym-addr"), "rt_w2p_tcp_accept_loop"],
                                sym("fd"),
                                sym("stk"),
                                2097152n,
                                sym("tc"),
                                1n
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("u>"), sym("tid"), -4096n],
                            [
                              sym("progn"),
                              [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                              [sym("sys-void"), sym("munmap"), sym("stk"), 2097152n],
                              [sym("sys-void"), sym("close"), sym("fd")],
                              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                              [sym("ret"), [null]]
                            ]
                          ]
                        ]
                      ],
                      [sym("ret"), [sym("true")]]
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
      "rt_b_node_connect",
      [[sym("node_id"), sym("val")], [sym("host"), sym("val")], [sym("port"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 8n],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let"),
        [
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("host")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wp"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3n]],
            [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("ni"), 0n], [sym("=="), sym("ni"), 4294967295n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_id0"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("ni"), 0n],
              [sym("u>"), sym("ni"), 4294967295n],
              [sym("<"), sym("pi"), 1n],
              [sym(">"), sym("pi"), 65535n]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let-mv"),
            [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
            [sym("call"), "rt_w2p_cookie_get"],
            [
              sym("if"),
              [sym("=="), sym("ck_p"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_cookie"]],
                [sym("ret"), [null]]
              ]
            ]
          ],
          [sym("call-void"), "rt_w2p_enter_multicore"],
          [sym("call"), "rt_w2p_actor_ensure_self"],
          [
            sym("let*"),
            [
              [sym("ho"), sym("i64"), [sym("-"), [sym("val->i64"), sym("host")], 2n]],
              [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8n]],
              [sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16n], sym("hlen")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("ip"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2n, 524289n, 0n]]],
              [
                sym("if"),
                [sym("<"), sym("fd"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("one"), sym("ptr"), [sym("alloca"), 4n]], [sym("sa"), sym("ptr"), [sym("alloca"), 16n]]],
                [sym("store"), sym("i32"), sym("one"), 0n, [sym("trunc"), sym("i32"), 1n]],
                [sym("sys-void"), sym("setsockopt"), sym("fd"), 6n, 1n, [sym("ptr->i64"), sym("one")], 4n],
                [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0n], 16n],
                [sym("store"), sym("i16"), sym("sa"), 0n, [sym("trunc"), sym("i16"), 2n]],
                [sym("store"), sym("i8"), sym("sa"), 2n, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8n]]],
                [sym("store"), sym("i8"), sym("sa"), 3n, [sym("trunc"), sym("i8"), sym("pi")]],
                [sym("store"), sym("i32"), sym("sa"), 4n, [sym("trunc"), sym("i32"), sym("ip")]],
                [
                  sym("while"),
                  [sym("=="), 1n, 1n],
                  [
                    sym("let"),
                    [[sym("crc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16n]]],
                    [sym("if"), [sym("=="), sym("crc"), -4n], [sym("continue")]],
                    [
                      sym("if"),
                      [sym("<"), sym("crc"), 0n],
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [sym("break")]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("hrc"), sym("i64"), [sym("call"), "rt_w2p_nsec_client_hs", sym("fd")]]],
                  [
                    sym("if"),
                    [sym("!="), sym("hrc"), 1n],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [
                        sym("let"),
                        [[sym("emsg"), sym("val"), [sym("data"), "rt_d_w2p_msg_auth"]]],
                        [
                          sym("if"),
                          [sym("=="), sym("hrc"), 2n],
                          [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_cap"]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("hrc"), 3n],
                          [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_to"]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("hrc"), 4n],
                          [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_sh"]]
                        ],
                        [
                          sym("if"),
                          [sym("=="), sym("hrc"), 5n],
                          [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_rst"]]
                        ],
                        [sym("call-void"), "rt_fatal_str", sym("emsg")]
                      ],
                      [sym("ret"), [null]]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("plk"), sym("i64"), [sym("sym-addr"), "rt_peer_lock"]],
                    [sym("bkt"), sym("i64"), [sym("and"), sym("ni"), 255n]],
                    [sym("bkts_i"), sym("i64"), [sym("sym-addr"), "rt_peer_buckets"]],
                    [sym("new_p"), sym("i64"), 0n]
                  ],
                  [sym("call-void"), "rt_spin_lock", sym("plk")],
                  [sym("call-void"), "rt_w2p_tc_lock_set", 64n],
                  [
                    sym("let"),
                    [
                      [
                        sym("cur"),
                        sym("i64"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n]
                      ]
                    ],
                    [
                      sym("while"),
                      [sym("!="), sym("cur"), 0n],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n], sym("ni")],
                        [sym("break")]
                      ],
                      [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("cur"), 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 64n],
                        [sym("call-void"), "rt_spin_unlock", sym("plk")],
                        [sym("call-void"), "rt_spin_lock", [sym("+"), sym("cur"), 16n]],
                        [
                          sym("let"),
                          [[sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n, sym("fd")],
                          [sym("if"), [sym(">="), sym("old_fd"), 0n], [sym("sys-void"), sym("close"), sym("old_fd")]]
                        ],
                        [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("cur"), 16n]],
                        [sym("ret"), [sym("true")]]
                      ]
                    ],
                    [sym("set!"), sym("new_p"), [sym("call"), "rt_perm_alloc_try", 32n]],
                    [
                      sym("if"),
                      [sym("=="), sym("new_p"), 0n],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 64n],
                        [sym("call-void"), "rt_spin_unlock", sym("plk")],
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("call-void"), "rt_gc_oom"],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("new_p")]]],
                      [sym("store"), sym("i64"), sym("np"), 0n, sym("ni")],
                      [sym("store-rel"), sym("i64"), sym("np"), 8n, sym("fd")],
                      [sym("store"), sym("i64"), sym("np"), 16n, 0n],
                      [
                        sym("store"),
                        sym("i64"),
                        sym("np"),
                        24n,
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n]
                      ],
                      [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8n, 0n, sym("new_p")]
                    ],
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 64n],
                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                    [sym("ret"), [sym("true")]]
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
 * Returns the pool sizing helpers: the worker cap, the pmap-vec chunking width, growth of a running pool toward a
 * job's task count, and the park-time heap trim of idle workers.
 */
export function xaAirRtW2pPoolGrowRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w2p_pool_cap_of",
      [[sym("ncpu"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lim"), sym("i64"), 7n]],
        [sym("impl"), [sym("static"), [sym("set!"), sym("lim"), 15n]], [sym("portable"), [sym("progn")]]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("<="), sym("ncpu"), 1n],
            1n,
            [sym("if"), [sym(">"), sym("ncpu"), sym("lim")], sym("lim"), [sym("-"), sym("ncpu"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_chunk_workers",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("cap"),
            sym("i64"),
            [
              sym("shr"),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
              8n
            ]
          ]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [sym(">"), sym("cap"), 15n],
            15n,
            [sym("if"), [sym("<"), sym("cap"), 1n], 1n, sym("cap")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_grow",
      [[sym("want"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("iv"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n]
          ],
          [sym("cap"), sym("i64"), [sym("shr"), sym("iv"), 8n]],
          [sym("tgt"), sym("i64"), [sym("if"), [sym("<"), sym("want"), sym("cap")], sym("want"), sym("cap")]]
        ],
        [
          sym("if"),
          [
            sym("<="),
            sym("tgt"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("let"),
          [[sym("plk"), sym("i64"), [sym("sym-addr"), "rt_pool_lock"]]],
          [sym("call-void"), "rt_spin_lock", sym("plk")],
          [
            sym("let-mv"),
            [[sym("wsz0"), sym("i64")], [sym("mfl0"), sym("i64")]],
            [sym("call"), "rt_w2p_pool_nursery_sz"],
            [
              sym("let"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                ],
                [
                  sym("nid"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0n]
                ],
                [sym("failed"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("nw"), sym("tgt")],
                [
                  sym("let"),
                  [
                    [sym("blk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 2228224n, 3n, 34n, -1n, 0n]],
                    [sym("ns"), sym("i64"), 0n],
                    [sym("wsz"), sym("i64"), sym("wsz0")],
                    [sym("mfl"), sym("i64"), sym("mfl0")]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("blk"), 0n], [sym("u>"), sym("blk"), -4096n]],
                    [sym("progn"), [sym("set!"), sym("failed"), 1n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [sym("<"), [sym("sys"), sym("mprotect"), sym("blk"), 4096n, 0n], 0n],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
                      [sym("set!"), sym("failed"), 1n],
                      [sym("break")]
                    ]
                  ],
                  [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0n, sym("wsz"), 3n, sym("mfl"), -1n, 0n]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                      [sym("!="), sym("mfl"), 34n]
                    ],
                    [
                      sym("progn"),
                      [sym("set!"), sym("wsz"), 16777216n],
                      [sym("set!"), sym("mfl"), 34n],
                      [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0n, sym("wsz"), 3n, 34n, -1n, 0n]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
                      [sym("set!"), sym("failed"), 1n],
                      [sym("break")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("mfl"), 16418n],
                    [sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("wsz"), 0n]
                  ],
                  [
                    sym("let"),
                    [[sym("os"), sym("i64"), 0n], [sym("oe"), sym("i64"), 0n]],
                    [
                      sym("if"),
                      [sym("=="), sym("mfl"), 16418n],
                      [
                        sym("let*"),
                        [
                          [sym("osz"), sym("i64"), [sym("shl"), sym("wsz"), 1n]],
                          [sym("om"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("osz"), 3n, 16418n, -1n, 0n]]
                        ],
                        [
                          sym("if"),
                          [sym("and"), [sym(">"), sym("om"), 0n], [sym("u<="), sym("om"), -4096n]],
                          [
                            sym("progn"),
                            [sym("set!"), sym("os"), sym("om")],
                            [sym("set!"), sym("oe"), [sym("+"), sym("om"), sym("osz")]]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("let*"),
                      [
                        [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]],
                        [sym("tc"), sym("i64"), [sym("+"), sym("blk"), 2097152n]],
                        [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]
                      ],
                      [sym("store"), sym("i64"), sym("tp"), 0n, sym("tc")],
                      [
                        sym("store"),
                        sym("i64"),
                        sym("tp"),
                        8n,
                        [sym("or"), [sym("shl"), sym("nid"), 32n], [sym("and"), sym("lid"), 4294967295n]]
                      ],
                      [sym("store"), sym("i64"), sym("tp"), 16n, sym("ns")],
                      [sym("store"), sym("i64"), sym("tp"), 24n, [sym("+"), sym("ns"), sym("wsz")]],
                      [sym("store"), sym("i64"), sym("tp"), 32n, sym("wsz")],
                      [sym("store"), sym("i64"), sym("tp"), 40n, sym("os")],
                      [sym("store"), sym("i64"), sym("tp"), 48n, sym("oe")],
                      [sym("store"), sym("i64"), sym("tp"), 56n, sym("os")],
                      [sym("store"), sym("i64"), sym("tp"), 64n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 72n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 80n, sym("wsz")],
                      [sym("store"), sym("i64"), sym("tp"), 120n, 0n],
                      [sym("store"), sym("i64"), sym("tp"), 136n, 0n],
                      [sym("store"), sym("val"), sym("tp"), 232n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 240n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 248n, [null]],
                      [sym("store"), sym("val"), sym("tp"), 256n, [null]],
                      [sym("store"), sym("i64"), sym("tp"), 272n, 2n],
                      [sym("store"), sym("i64"), sym("tp"), 504n, [sym("+"), sym("blk"), 131072n]],
                      [sym("store"), sym("val"), sym("tp"), 65480n, [null]],
                      [sym("store"), sym("i64"), sym("tp"), 69648n, 0n],
                      [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
                        0n,
                        [sym("+"), sym("nw"), 1n]
                      ],
                      [
                        sym("let"),
                        [[sym("tid"), sym("i64"), 0n]],
                        [
                          sym("impl"),
                          [
                            sym("apple"),
                            [
                              sym("let*"),
                              [
                                [sym("hout"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                                [
                                  sym("rc"),
                                  sym("i64"),
                                  [
                                    sym("call"),
                                    "rt_pal_thread_spawn_tc_lib",
                                    [sym("sym-addr"), "rt_pool_worker_entry"],
                                    0n,
                                    sym("tc"),
                                    sym("hout"),
                                    0n
                                  ]
                                ]
                              ],
                              [
                                sym("set!"),
                                sym("tid"),
                                [
                                  sym("if"),
                                  [sym("<"), sym("rc"), 0n],
                                  sym("rc"),
                                  [
                                    sym("if"),
                                    [
                                      sym("=="),
                                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
                                      0n
                                    ],
                                    0n,
                                    [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout")], 0n], [sym("shl"), 1n, 63n]]
                                  ]
                                ]
                              ]
                            ]
                          ],
                          [
                            sym("android"),
                            [
                              sym("let*"),
                              [
                                [sym("hout"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
                                [
                                  sym("rc"),
                                  sym("i64"),
                                  [
                                    sym("call"),
                                    "rt_pal_thread_spawn_tc",
                                    [sym("sym-addr"), "rt_pool_worker_entry"],
                                    0n,
                                    sym("tc"),
                                    sym("hout")
                                  ]
                                ]
                              ],
                              [
                                sym("set!"),
                                sym("tid"),
                                [
                                  sym("if"),
                                  [sym("<"), sym("rc"), 0n],
                                  sym("rc"),
                                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout")], 0n]
                                ]
                              ]
                            ]
                          ],
                          [
                            sym("portable"),
                            [
                              sym("set!"),
                              sym("tid"),
                              [
                                sym("call"),
                                "rt_pal_spawn_thread",
                                [sym("sym-addr"), "rt_pool_worker_entry"],
                                0n,
                                sym("blk"),
                                2097152n,
                                sym("tc"),
                                0n
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym("u>"), sym("tid"), -4096n],
                          [
                            sym("progn"),
                            [
                              sym("store-rel"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
                              0n,
                              sym("nw")
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
                              [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("ns"), sym("wsz")],
                            [sym("sys-void"), sym("munmap"), sym("blk"), 2228224n],
                            [sym("set!"), sym("failed"), 1n],
                            [sym("break")]
                          ]
                        ],
                        [
                          sym("impl"),
                          [sym("static"), [sym("progn")]],
                          [
                            sym("linux"),
                            [
                              sym("let"),
                              [
                                [
                                  sym("ep"),
                                  sym("ptr"),
                                  [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("nw"), 4n]]]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("ep"), 0n, sym("tid")],
                              [sym("store"), sym("i64"), sym("ep"), 8n, sym("tc")]
                            ]
                          ],
                          [
                            sym("android"),
                            [
                              sym("let"),
                              [
                                [
                                  sym("ep"),
                                  sym("ptr"),
                                  [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("nw"), 4n]]]
                                ]
                              ],
                              [sym("store"), sym("i64"), sym("ep"), 0n, sym("tid")],
                              [sym("store"), sym("i64"), sym("ep"), 8n, sym("tc")]
                            ]
                          ],
                          [
                            sym("apple"),
                            [
                              sym("if"),
                              [sym("!="), sym("tid"), 0n],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("ep"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_lib_pool_thr"], [sym("shl"), sym("nw"), 4n]]]
                                  ]
                                ],
                                [sym("store"), sym("i64"), sym("ep"), 0n, sym("tid")],
                                [sym("store"), sym("i64"), sym("ep"), 8n, sym("tc")]
                              ]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("nw"), [sym("+"), sym("nw"), 1n]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("failed"), 0n],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]],
                  0n,
                  [sym("or"), 1n, [sym("shl"), sym("nw"), 8n]]
                ]
              ],
              [sym("call-void"), "rt_spin_unlock", sym("plk")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w2p_pool_park_trim",
      [[sym("trim_gen"), sym("i64")], [sym("gen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("impl"), [sym("static"), [sym("progn")]], [sym("portable"), [sym("ret"), -1n]]],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("trim_gen"), 0n], [sym("=="), sym("trim_gen"), sym("gen")]],
        [sym("ret"), sym("trim_gen")]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0n],
          0n
        ],
        [sym("ret"), -1n]
      ],
      [
        sym("let*"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
          [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
          [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
          [sym("ks"), sym("i64"), [sym("and"), [sym("+"), sym("ns"), 3145727n], -2097152n]],
          [sym("nlen"), sym("i64"), [sym("and"), [sym("-"), sym("ne"), sym("ks")], -4096n]],
          [sym("olen"), sym("i64"), [sym("and"), [sym("-"), sym("oe"), sym("os")], -4096n]]
        ],
        [sym("if"), [sym("=="), sym("ns"), 0n], [sym("ret"), -1n]],
        [
          sym("if"),
          [sym("and"), [sym("u>"), sym("ne"), sym("ks")], [sym(">"), sym("nlen"), 0n]],
          [
            sym("if"),
            [sym("!="), [sym("sys"), sym("madvise"), sym("ks"), sym("nlen"), 4n], 0n],
            [sym("ret"), -1n]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("os"), 0n],
            [sym("u>"), sym("oe"), sym("os")],
            [sym(">"), sym("olen"), 0n]
          ],
          [
            sym("if"),
            [sym("!="), [sym("sys"), sym("madvise"), sym("os"), sym("olen"), 4n], 0n],
            [sym("ret"), -1n]
          ]
        ],
        [sym("ret"), sym("gen")]
      ]
    ]
  ];
}

/** Public export concatenating all Wave 2 Parallel Alien-S v2 routine groups for AIR runtime assembly. */
export function xaAirRtW2pRoutines(): unknown {
  return xaAirRtW2pConcat([
    xaAirRtW2pLockCodecRoutines(),
    xaAirRtW2pSymRoutines(),
    xaAirRtW2pPoolRoutines(),
    xaAirRtW2pActorRoutines(),
    xaAirRtW2pTcpRoutines(),
    xaAirRtW2pPoolGrowRoutines()
  ]);
}

