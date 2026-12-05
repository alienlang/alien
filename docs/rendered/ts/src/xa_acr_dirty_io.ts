// [Alien pure view (ts) | 16 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)

/** Tail-recursively reverse-prepend elements of rxs onto acc. */
// local
function xaAcrDioRevPrepend(rxs: unknown, acc: unknown): unknown {
  if ((rxs === null)) {
    return acc;
  } else {
    return xaAcrDioRevPrepend(tail(rxs), cons(head(rxs), acc));
  }
}

/** Tail-recursively fold a list of form groups into a single reversed accumulator. */
// local
function xaAcrDioConcatRev(groups: unknown, acc: unknown): unknown {
  if ((groups === null)) {
    return acc;
  } else {
    return xaAcrDioConcatRev(tail(groups), xaAcrDioRevPrepend(head(groups), acc));
  }
}

/** Flatten a list of Alien-S v2 form groups preserving declaration order. */
// local
function xaAcrDioConcat(groups: unknown): unknown {
  return reverse(xaAcrDioConcatRev(groups, null));
}

/** Emit forward normalized x86-64 .data IR for dirty I/O pool state and 8 FS closures. */
export function xaAcrDioDataIr(): unknown {
  return reverse(
    (() => {
      const __th_1 = xaAsm(
        null,
        align8(),
        label("acr_dio_inited"),
        quadData(0n),
        label("acr_dio_init_lock"),
        quadData(0n),
        label("acr_dio_nworkers"),
        quadData(0n),
        label("acr_dio_q_lock"),
        quadData(0n),
        label("acr_dio_q_head"),
        quadData(0n),
        label("acr_dio_q_tail"),
        quadData(0n),
        label("acr_dio_q_futex"),
        quadData(0n),
        label("acr_dio_base"),
        quadData(0n),
        label("acr_dio_queued"),
        quadData(0n),
        label("acr_dio_running"),
        quadData(0n),
        label("acr_dio_slow"),
        quadData(0n),
        label("acr_dio_readers"),
        quadData(0n),
        label("acr_dio_stdin_mode"),
        quadData(0n),
        label("acr_dio_proc_refs"),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        quadData(0n),
        label("acr_dio_fast_inited"),
        quadData(0n),
        label("acr_dio_fast_init_lock"),
        quadData(0n),
        label("acr_dio_fast_nworkers"),
        quadData(0n),
        label("acr_dio_fast_q_lock"),
        quadData(0n),
        label("acr_dio_fast_q_head"),
        quadData(0n),
        label("acr_dio_fast_q_tail"),
        quadData(0n),
        label("acr_dio_fast_q_futex"),
        quadData(0n),
        label("acr_dio_fast_base"),
        quadData(0n),
        label("acr_dio_fast_queued"),
        quadData(0n),
        label("acr_dio_fast_running"),
        quadData(0n),
        label("acr_dio_fast_slow"),
        quadData(0n),
        label("acr_dio_fast_readers"),
        quadData(0n)
      );
      const __th_2 = xaRtDataBclo("rt_acr_clo_io_read_file", "rt_acr_io_read_file", 1n, __th_1);
      const __th_3 = xaRtDataBclo("rt_acr_clo_io_write_file", "rt_acr_io_write_file", 2n, __th_2);
      const __th_4 = xaRtDataBclo("rt_acr_clo_io_append_file", "rt_acr_io_append_file", 2n, __th_3);
      const __th_5 = xaRtDataBclo("rt_acr_clo_io_bytes_write_file", "rt_acr_io_bytes_write_file", 3n, __th_4);
      const __th_6 = xaRtDataBclo("rt_acr_clo_io_sys_stat", "rt_acr_io_sys_stat", 1n, __th_5);
      const __th_7 = xaRtDataBclo("rt_acr_clo_io_sys_mkdir", "rt_acr_io_sys_mkdir", 1n, __th_6);
      const __th_8 = xaRtDataBclo("rt_acr_clo_io_sys_rename", "rt_acr_io_sys_rename", 2n, __th_7);
      const __th_9 = xaRtDataBclo("rt_acr_clo_io_sys_unlink", "rt_acr_io_sys_unlink", 1n, __th_8);
      const __th_10 = xaRtDataBclo("rt_acr_clo_io_read_line", "rt_acr_io_read_line", 0n, __th_9);
      const __th_11 = xaRtDataBclo("rt_acr_clo_io_sys_exec", "rt_acr_io_sys_exec", 2n, __th_10);
      const __th_12 = xaRtDataBclo("rt_acr_clo_io_proc_spawn", "rt_acr_io_proc_spawn", 1n, __th_11);
      const __th_13 = xaRtDataBclo("rt_acr_clo_io_proc_write", "rt_acr_io_proc_write", 2n, __th_12);
      const __th_14 = xaRtDataBclo("rt_acr_clo_io_proc_read_line", "rt_acr_io_proc_read_line", 1n, __th_13);
      const __th_15 = xaRtDataBclo("rt_acr_clo_io_proc_wait", "rt_acr_io_proc_wait", 1n, __th_14);
      const __th_16 = xaRtDataBclo("rt_acr_clo_io_sys_lstat", "rt_acr_io_sys_lstat", 1n, __th_15);
      const __th_17 = xaRtDataBclo("rt_acr_clo_io_sys_readlink", "rt_acr_io_sys_readlink", 1n, __th_16);
      const __th_18 = xaRtDataBclo("rt_acr_clo_io_sys_getcwd", "rt_acr_io_sys_getcwd", 0n, __th_17);
      const __th_19 = xaRtDataBclo("rt_acr_clo_io_sys_readdir", "rt_acr_io_sys_readdir", 1n, __th_18);
      return xaRtDataBclo("rt_acr_clo_io_shm_ring_call", "rt_acr_io_shm_ring_call", 3n, __th_19);
    })()
  );
}

/** Return the exact list of static .data labels defined by xa-acr-dio-data-ir. */
export function xaAcrDioDataLabels(): unknown {
  return [
    "acr_dio_inited",
    "acr_dio_init_lock",
    "acr_dio_nworkers",
    "acr_dio_q_lock",
    "acr_dio_q_head",
    "acr_dio_q_tail",
    "acr_dio_q_futex",
    "acr_dio_base",
    "acr_dio_queued",
    "acr_dio_running",
    "acr_dio_slow",
    "acr_dio_readers",
    "acr_dio_stdin_mode",
    "acr_dio_proc_refs",
    "acr_dio_fast_inited",
    "acr_dio_fast_init_lock",
    "acr_dio_fast_nworkers",
    "acr_dio_fast_q_lock",
    "acr_dio_fast_q_head",
    "acr_dio_fast_q_tail",
    "acr_dio_fast_q_futex",
    "acr_dio_fast_base",
    "acr_dio_fast_queued",
    "acr_dio_fast_running",
    "acr_dio_fast_slow",
    "acr_dio_fast_readers",
    "rt_acr_clo_io_read_file",
    "rt_acr_clo_io_write_file",
    "rt_acr_clo_io_append_file",
    "rt_acr_clo_io_bytes_write_file",
    "rt_acr_clo_io_sys_stat",
    "rt_acr_clo_io_sys_mkdir",
    "rt_acr_clo_io_sys_rename",
    "rt_acr_clo_io_sys_unlink",
    "rt_acr_clo_io_read_line",
    "rt_acr_clo_io_sys_exec",
    "rt_acr_clo_io_proc_spawn",
    "rt_acr_clo_io_proc_write",
    "rt_acr_clo_io_proc_read_line",
    "rt_acr_clo_io_proc_wait",
    "rt_acr_clo_io_sys_lstat",
    "rt_acr_clo_io_sys_readlink",
    "rt_acr_clo_io_sys_getcwd",
    "rt_acr_clo_io_sys_readdir",
    "rt_acr_clo_io_shm_ring_call"
  ];
}

/** Return the exact quad-label relocation targets referenced by xa-acr-dio-data-ir. */
export function xaAcrDioRelocTargets(): unknown {
  return [
    "rt_acr_io_read_file",
    "rt_acr_io_write_file",
    "rt_acr_io_append_file",
    "rt_acr_io_bytes_write_file",
    "rt_acr_io_sys_stat",
    "rt_acr_io_sys_mkdir",
    "rt_acr_io_sys_rename",
    "rt_acr_io_sys_unlink",
    "rt_acr_io_read_line",
    "rt_acr_io_sys_exec",
    "rt_acr_io_proc_spawn",
    "rt_acr_io_proc_write",
    "rt_acr_io_proc_read_line",
    "rt_acr_io_proc_wait",
    "rt_acr_io_sys_lstat",
    "rt_acr_io_sys_readlink",
    "rt_acr_io_sys_getcwd",
    "rt_acr_io_sys_readdir",
    "rt_acr_io_shm_ring_call"
  ];
}

/**
 * Emit forward normalized x86-64 ASM IR for raw Linux epoll and eventfd2 syscalls.
 * Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_wait=232, eventfd2=290.
 */
export function xaAcrDioAsmIr(): unknown {
  return reverse(
    xaAsm(
      null,
      label("rt_acr_sys_epoll_create1"),
      movRi(0n, 291n),
      syscall(),
      ret(),
      label("rt_acr_sys_epoll_ctl"),
      movRr(10n, 1n),
      movRi(0n, 233n),
      syscall(),
      ret(),
      label("rt_acr_sys_epoll_wait"),
      movRr(10n, 1n),
      movRi(0n, 232n),
      syscall(),
      ret(),
      label("rt_acr_sys_eventfd2"),
      movRi(0n, 290n),
      syscall(),
      ret()
    )
  );
}

/** Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls. */
export function xaAcrDioAsmRoots(): unknown {
  return [
    ["rt_acr_sys_epoll_create1", ["i64"], ["i64"]],
    ["rt_acr_sys_epoll_ctl", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_sys_eventfd2", ["i64", "i64"], ["i64"]]
  ];
}

/** Return static AIR (data ...) forms for dirty I/O env key, empty string, and errors. */
// local
function xaAcrDioDataForms(): unknown {
  return [
    [sym("data"), "acr_d_env_dirty_workers", "raw", "ALIEN_ACR_DIRTY_WORKERS="],
    [sym("data"), "acr_d_dio_empty", "string", ""],
    [sym("data"), "acr_d_dio_stdin_path", "raw", "/proc/self/fd/0"],
    [sym("data"), "acr_d_msg_dio_init_err", "string", "ACR dirty I/O pool initialization error\n"],
    [sym("data"), "acr_d_dio_usrbin", "string", "/usr/bin/"],
    [sym("data"), "acr_d_dio_bin", "string", "/bin/"],
    [sym("data"), "acr_d_dio_usrlocbin", "string", "/usr/local/bin/"],
    [sym("data"), "acr_d_dio_sexec_pre", "string", "sys-exec: cannot execute '"],
    [sym("data"), "acr_d_dio_pspawn_pre", "string", "proc-spawn: cannot execute '"],
    [
      sym("data"),
      "acr_d_dio_sexec_post",
      "string",
      "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)"
    ],
    [sym("data"), "acr_d_dio_sexec_post2", "string", "'"],
    [sym("data"), "acr_d_dio_nl", "string", "\n"],
    [sym("data"), "acr_d_dio_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"],
    [sym("data"), "acr_d_dio_proc_handle", "string", "proc: invalid or closed handle\n"],
    [sym("data"), "acr_d_dio_proc_full", "string", "proc-spawn: process table full\n"]
  ];
}

/** Return Alien-S v2 routines for detached off-heap buffer helpers and dirty worker pool. */
// local
function xaAcrDioPoolRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_dio_memcpy",
      [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("n")]
    ],
    [
      sym("routine"),
      "rt_acr_dio_detach_cstr",
      [[sym("src"), sym("i64")], [sym("slen"), sym("i64")], [sym("stack_buf"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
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
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("k")]],
              0n
            ],
            [sym("ret"), 0n, 0n]
          ],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ]
      ],
      [
        sym("if"),
        [sym("<"), sym("slen"), 4096n],
        [
          sym("progn"),
          [sym("call-void"), "rt_acr_dio_memcpy", sym("stack_buf"), sym("src"), sym("slen")],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), sym("stack_buf")],
            sym("slen"),
            [sym("trunc"), sym("i8"), 0n]
          ],
          [sym("ret"), sym("stack_buf"), 0n]
        ],
        [
          sym("let*"),
          [
            [sym("cap"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("slen"), 1n], 4095n], -4096n]],
            [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
            [sym("ret"), 0n, 0n]
          ],
          [sym("call-void"), "rt_acr_dio_memcpy", sym("buf"), sym("src"), sym("slen")],
          [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("slen"), [sym("trunc"), sym("i8"), 0n]],
          [sym("ret"), sym("buf"), sym("cap")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_detach_bytes",
      [[sym("src"), sym("i64")], [sym("dlen"), sym("i64")], [sym("stack_buf"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("<="), sym("dlen"), 4096n],
        [
          sym("progn"),
          [sym("call-void"), "rt_acr_dio_memcpy", sym("stack_buf"), sym("src"), sym("dlen")],
          [sym("ret"), sym("stack_buf"), 0n]
        ],
        [
          sym("let*"),
          [
            [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 4095n], -4096n]],
            [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
            [sym("ret"), 0n, 0n]
          ],
          [sym("call-void"), "rt_acr_dio_memcpy", sym("buf"), sym("src"), sym("dlen")],
          [sym("ret"), sym("buf"), sym("cap")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_free_buf",
      [[sym("buf"), sym("i64")], [sym("cap"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("and"), [sym("!="), sym("buf"), 0n], [sym(">"), sym("cap"), 0n]],
        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_read_stream",
      [[sym("fd"), sym("i64")], [sym("scratch"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cap"), sym("i64"), 4096n],
          [sym("buf"), sym("i64"), sym("scratch")],
          [sym("is_mmap"), sym("i64"), 0n],
          [sym("off"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("buf"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("buf"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
              [sym("ret"), 0n, 0n, 0n, 1n]
            ],
            [sym("set!"), sym("is_mmap"), 1n]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("=="), sym("off"), sym("cap")],
            [
              sym("let*"),
              [[sym("ncap"), sym("i64"), [sym("*"), sym("cap"), 2n]]],
              [
                sym("if"),
                [sym("u>"), sym("ncap"), 268435456n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), sym("is_mmap"), 0n],
                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                  ],
                  [sym("ret"), 0n, 0n, 0n, 1n]
                ]
              ],
              [
                sym("let"),
                [[sym("nbuf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("ncap"), 3n, 34n, -1n, 0n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("nbuf"), 0n], [sym("u>"), sym("nbuf"), -4096n]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("!="), sym("is_mmap"), 0n],
                      [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                    ],
                    [sym("ret"), 0n, 0n, 0n, 1n]
                  ]
                ],
                [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                [
                  sym("if"),
                  [sym("!="), sym("is_mmap"), 0n],
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                ],
                [sym("set!"), sym("buf"), sym("nbuf")],
                [sym("set!"), sym("cap"), sym("ncap")],
                [sym("set!"), sym("is_mmap"), 1n]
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
                  [sym("-"), sym("cap"), sym("off")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("<"), sym("rc"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("is_mmap"), 0n],
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                ],
                [sym("ret"), 0n, 0n, 0n, 1n]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [
          sym("ret"),
          sym("buf"),
          sym("off"),
          [sym("if"), [sym("!="), sym("is_mmap"), 0n], sym("cap"), 0n],
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_read_stream_slow",
      [[sym("fd"), sym("i64")], [sym("scratch"), sym("i64")], [sym("job"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1n, sym("job")], 0n],
        [sym("ret"), 0n, 0n, 0n, 1n]
      ],
      [
        sym("let"),
        [
          [sym("cap"), sym("i64"), 4096n],
          [sym("buf"), sym("i64"), sym("scratch")],
          [sym("is_mmap"), sym("i64"), 0n],
          [sym("off"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), sym("buf"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("buf"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
              [sym("ret"), 0n, 0n, 0n, 1n]
            ],
            [sym("set!"), sym("is_mmap"), 1n]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), sym("is_mmap"), 0n],
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
              ],
              [sym("ret"), 0n, 0n, 0n, 1n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("off"), sym("cap")],
            [
              sym("let*"),
              [[sym("ncap"), sym("i64"), [sym("*"), sym("cap"), 2n]]],
              [
                sym("if"),
                [sym("u>"), sym("ncap"), 268435456n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), sym("is_mmap"), 0n],
                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                  ],
                  [sym("ret"), 0n, 0n, 0n, 1n]
                ]
              ],
              [
                sym("let"),
                [[sym("nbuf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("ncap"), 3n, 34n, -1n, 0n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("nbuf"), 0n], [sym("u>"), sym("nbuf"), -4096n]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("!="), sym("is_mmap"), 0n],
                      [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                    ],
                    [sym("ret"), 0n, 0n, 0n, 1n]
                  ]
                ],
                [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                [
                  sym("if"),
                  [sym("!="), sym("is_mmap"), 0n],
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                ],
                [sym("set!"), sym("buf"), sym("nbuf")],
                [sym("set!"), sym("cap"), sym("ncap")],
                [sym("set!"), sym("is_mmap"), 1n]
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
                  [sym("-"), sym("cap"), sym("off")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("rc"), -11n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1n, sym("job")], 0n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("!="), sym("is_mmap"), 0n],
                      [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                    ],
                    [sym("ret"), 0n, 0n, 0n, 1n]
                  ]
                ],
                [sym("continue")]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("rc"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("is_mmap"), 0n],
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                ],
                [sym("ret"), 0n, 0n, 0n, 1n]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [
          sym("ret"),
          sym("buf"),
          sym("off"),
          [sym("if"), [sym("!="), sym("is_mmap"), 0n], sym("cap"), 0n],
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_stat_at",
      [
        [sym("dirfd"), sym("i64")],
        [sym("cpath"), sym("i64")],
        [sym("stx_flags"), sym("i64")],
        [sym("fstat_flags"), sym("i64")],
        [sym("out_i"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("android"),
          [
            sym("let"),
            [[sym("buf"), sym("ptr"), [sym("alloca"), 256n]]],
            [sym("memset"), sym("buf"), 0n, 256n],
            [
              sym("let"),
              [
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
                sym("let"),
                [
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
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_i")], 0n, sym("mode")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("out_i")],
                  8n,
                  [sym("load"), sym("i64"), sym("buf"), 48n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("out_i")],
                  16n,
                  [sym("load"), sym("i64"), sym("buf"), 88n]
                ],
                [sym("ret"), 0n]
              ]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("buf"), sym("ptr"), [sym("alloca"), 256n]]],
            [sym("memset"), sym("buf"), 0n, 256n],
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
                    [sym("i64->ptr"), sym("out_i")],
                    0n,
                    [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("buf"), 28n]], 65535n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("out_i")],
                    8n,
                    [sym("load"), sym("i64"), sym("buf"), 40n]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("out_i")],
                    16n,
                    [sym("load"), sym("i64"), sym("buf"), 112n]
                  ],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("=="), sym("rc"), -38n], [sym("=="), sym("rc"), -1n]],
                [
                  sym("progn"),
                  [sym("memset"), sym("buf"), 0n, 256n],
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
                    [sym("=="), sym("rc"), 0n],
                    [
                      sym("let"),
                      [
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
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_i")], 0n, sym("mode")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("out_i")],
                        8n,
                        [sym("load"), sym("i64"), sym("buf"), 48n]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("out_i")],
                        16n,
                        [sym("load"), sym("i64"), sym("buf"), 88n]
                      ],
                      [sym("ret"), 0n]
                    ]
                  ]
                ]
              ],
              [sym("ret"), sym("rc")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_stat_fd",
      [[sym("fd"), sym("i64")], [sym("out_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("emp_c"),
            sym("i64"),
            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "acr_d_dio_empty"]], 2n], 16n]
          ]
        ],
        [sym("tailcall"), "rt_acr_dio_stat_at", sym("fd"), sym("emp_c"), 4096n, 4096n, sym("out_i")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_stat_path",
      [[sym("cpath"), sym("i64")], [sym("out_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_dio_stat_at", -100n, sym("cpath"), 2048n, 0n, sym("out_i")]
    ],
    [
      sym("routine"),
      "rt_acr_dio_sb_rem",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2n], [sym("ret"), -1n]],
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
        [sym("if"), [sym("u>"), sym("used_sb"), sym("mlft")], [sym("ret"), 0n]],
        [sym("ret"), [sym("-"), sym("mlft"), sym("used_sb")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_detach_argv",
      [[sym("argv"), sym("val")], [sym("stack_buf"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("argv")], 7n], 1n],
        [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), 0n, 0n]]
      ],
      [
        sym("let"),
        [
          [sym("cur"), sym("val"), sym("argv")],
          [sym("argc"), sym("i64"), 0n],
          [sym("str_tot"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7n], 1n],
          [
            sym("if"),
            [sym(">="), sym("argc"), 256n],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n, 0n]]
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
              sym("let"),
              [
                [
                  sym("slen"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("elem")], 2n]], 8n]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("argc"), 0n], [sym(">="), sym("slen"), 480n]],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n, 0n]]
              ],
              [sym("set!"), sym("str_tot"), [sym("+"), [sym("+"), sym("str_tot"), sym("slen")], 1n]],
              [sym("set!"), sym("argc"), [sym("+"), sym("argc"), 1n]],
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
          [sym("!="), [sym("val->i64"), sym("cur")], 7n],
          [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), 0n, 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("hdr_bytes"), sym("i64"), [sym("shl"), [sym("+"), sym("argc"), 1n], 3n]],
            [sym("need"), sym("i64"), [sym("+"), sym("hdr_bytes"), sym("str_tot")]],
            [sym("buf"), sym("i64"), 0n],
            [sym("cap"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("<="), sym("need"), 4096n],
            [sym("set!"), sym("buf"), sym("stack_buf")],
            [
              sym("progn"),
              [sym("set!"), sym("cap"), [sym("and"), [sym("+"), sym("need"), 4095n], -4096n]],
              [sym("set!"), sym("buf"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
                [sym("ret"), 0n, 0n]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("c2"), sym("val"), sym("argv")],
              [sym("idx"), sym("i64"), 0n],
              [sym("off"), sym("i64"), sym("hdr_bytes")]
            ],
            [
              sym("while"),
              [sym("<"), sym("idx"), sym("argc")],
              [
                sym("let*"),
                [
                  [
                    sym("el"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 8n]
                  ],
                  [sym("eo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("el")], 2n]],
                  [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("eo")], 8n]],
                  [sym("dst"), sym("i64"), [sym("+"), sym("buf"), sym("off")]]
                ],
                [sym("call-void"), "rt_acr_dio_memcpy", sym("dst"), [sym("+"), sym("eo"), 16n], sym("slen")],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], sym("slen"), [sym("trunc"), sym("i8"), 0n]],
                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("buf")], sym("idx"), 8n, 0n, sym("dst")],
                [sym("set!"), sym("off"), [sym("+"), [sym("+"), sym("off"), sym("slen")], 1n]],
                [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1n]],
                [
                  sym("set!"),
                  sym("c2"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1n]], 16n]
                ]
              ]
            ],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("buf")], sym("argc"), 8n, 0n, 0n],
            [sym("ret"), sym("buf"), sym("cap")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_grow_buf",
      [
        [sym("old_p"), sym("i64")],
        [sym("used"), sym("i64")],
        [sym("cap"), sym("i64")],
        [sym("other_cap"), sym("i64")],
        [sym("sb_rem"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("ncap"), 0n], [sym("u>"), sym("ncap"), 536870880n]],
          [sym("ret"), -1n]
        ],
        [
          sym("if"),
          [sym(">="), sym("sb_rem"), 0n],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), sym("ncap"), sym("sb_rem")],
              [sym("u>"), sym("other_cap"), sym("sb_rem")],
              [sym("u>"), [sym("+"), sym("ncap"), sym("other_cap")], sym("sb_rem")]
            ],
            [sym("ret"), -2n]
          ]
        ],
        [
          sym("let"),
          [[sym("nbuf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0n]]],
          [sym("if"), [sym("<="), sym("nbuf"), 0n], [sym("ret"), -1n]],
          [
            sym("if"),
            [sym(">"), sym("used"), 0n],
            [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("old_p"), sym("used")]
          ],
          [sym("sys-void"), sym("munmap"), sym("old_p"), sym("cap")],
          [sym("ret"), sym("nbuf")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_wait_fd",
      [[sym("fd"), sym("i64")], [sym("events"), sym("i64")], [sym("job"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]],
          [sym("blocked"), sym("i64"), 0n],
          [sym("rc"), sym("i64"), 1n]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
            [sym("progn"), [sym("set!"), sym("rc"), 0n], [sym("break")]]
          ],
          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0n, [sym("trunc"), sym("i32"), sym("fd")]],
          [
            sym("store"),
            sym("i16"),
            [sym("i64->ptr"), sym("pfd")],
            4n,
            [sym("trunc"), sym("i16"), sym("events")]
          ],
          [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 20000000n],
          [
            sym("let"),
            [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1n, sym("ts"), 0n, 8n]]],
            [sym("if"), [sym(">"), sym("prc"), 0n], [sym("break")]],
            [sym("if"), [sym("and"), [sym("<"), sym("prc"), 0n], [sym("!="), sym("prc"), -4n]], [sym("break")]],
            [
              sym("if"),
              [sym("=="), sym("prc"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), sym("blocked"), 0n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("blocked"), 1n],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, 1n]
                  ]
                ],
                [sym("call-void"), "rt_acr_dio_maybe_grow"]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("blocked"), 0n],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
        ],
        [sym("ret"), sym("rc")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_rl_lookahead",
      [[sym("fd"), sym("i64")], [sym("job"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("bp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]], [sym("seen_cr"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("fd"), 0n],
                  [sym("call"), "rt_acr_dio_stdin_read1", sym("bp"), sym("job")],
                  [sym("sys"), sym("read"), sym("fd"), sym("bp"), 1n]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -2n], [sym("ret"), 4n]],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("rc"), -11n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1n, sym("job")], 0n],
                  [sym("ret"), 4n]
                ],
                [sym("continue")]
              ]
            ],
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
      "rt_acr_dio_stdin_mode",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("cell"), sym("i64"), [sym("sym-addr"), "acr_dio_stdin_mode"]],
          [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_init_lock"]],
          [sym("m"), sym("i64"), 0n]
        ],
        [sym("set!"), sym("m"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0n]],
        [sym("if"), [sym("!="), sym("m"), 0n], [sym("ret"), sym("m")]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [sym("set!"), sym("m"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0n]],
        [
          sym("if"),
          [sym("=="), sym("m"), 0n],
          [
            sym("let*"),
            [
              [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
              [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", 0n, sym("st_i")]],
              [
                sym("fmt"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("<"), sym("src"), 0n],
                  -1n,
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n], 61440n]
                ]
              ]
            ],
            [sym("set!"), sym("m"), 4n],
            [sym("if"), [sym("=="), sym("fmt"), 49152n], [sym("set!"), sym("m"), 3n]],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("fmt"), 4096n], [sym("=="), sym("fmt"), 8192n]],
              [
                sym("let"),
                [[sym("fl"), sym("i64"), [sym("sys"), sym("fcntl"), 0n, 3n, 0n]]],
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("fl"), 0n], [sym("!="), [sym("and"), sym("fl"), 2048n], 0n]],
                  [sym("set!"), sym("m"), 2n],
                  [
                    sym("let"),
                    [
                      [
                        sym("nfd"),
                        sym("i64"),
                        [
                          sym("sys"),
                          sym("openat"),
                          -100n,
                          [sym("val->i64"), [sym("data"), "acr_d_dio_stdin_path"]],
                          526592n,
                          0n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">"), sym("nfd"), 0n],
                      [sym("set!"), sym("m"), [sym("or"), [sym("shl"), sym("nfd"), 8n], 2n]]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">="), sym("fmt"), 0n],
                [sym("!="), sym("fmt"), 49152n],
                [sym("!="), sym("fmt"), 4096n],
                [sym("!="), sym("fmt"), 8192n]
              ],
              [sym("set!"), sym("m"), 1n]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0n, sym("m")]
          ]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("lk")],
        [sym("ret"), sym("m")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_stdin_read1",
      [[sym("bp"), sym("i64")], [sym("job"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("m"), sym("i64"), [sym("call"), "rt_acr_dio_stdin_mode"]],
          [sym("kind"), sym("i64"), [sym("and"), sym("m"), 255n]],
          [sym("fd"), sym("i64"), [sym("shr"), sym("m"), 8n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("=="), sym("kind"), 4n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", 0n, 1n, sym("job")], 0n],
                [sym("ret"), -2n]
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
                  sym("if"),
                  [sym("=="), sym("kind"), 3n],
                  [sym("sys"), sym("recvfrom"), sym("fd"), sym("bp"), 1n, 64n, 0n, 0n],
                  [sym("sys"), sym("read"), sym("fd"), sym("bp"), 1n]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("rc"), -11n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1n, sym("job")], 0n],
                  [sym("ret"), -2n]
                ],
                [sym("continue")]
              ]
            ],
            [sym("if"), [sym(">"), sym("rc"), 0n], [sym("ret"), 1n]],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("ret"), 0n]],
            [sym("ret"), -1n]
          ]
        ],
        [sym("ret"), -1n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_rl_poison",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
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
      "rt_acr_dio_fd_read_line",
      [
        [sym("fd"), sym("i64")],
        [sym("ctx"), sym("i64")],
        [sym("sb_rem"), sym("i64")],
        [sym("job"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("and"), [sym(">="), sym("sb_rem"), 0n], [sym("u>"), 65536n, sym("sb_rem")]],
        [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 2n], [sym("ret")]]
      ],
      [
        sym("let"),
        [[sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]]],
        [
          sym("if"),
          [sym("<="), sym("buf"), 0n],
          [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n], [sym("ret")]]
        ],
        [
          sym("let"),
          [
            [sym("cap"), sym("i64"), 65536n],
            [sym("n"), sym("i64"), 0n],
            [sym("got"), sym("i64"), 0n],
            [sym("lim"), sym("i64"), 0n]
          ],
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
                    [sym("set!"), sym("lim"), [sym("call"), "rt_acr_dio_rl_lookahead", sym("fd"), sym("job")]],
                    [sym("break")]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1n]]],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym(">="), sym("sb_rem"), 0n],
                      [sym("u>"), [sym("+"), sym("cap"), sym("ncap")], sym("sb_rem")]
                    ],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 2n],
                      [sym("ret")]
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
                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                        [sym("ret")]
                      ]
                    ],
                    [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("n")],
                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                    [sym("set!"), sym("buf"), sym("nbuf")],
                    [sym("set!"), sym("cap"), sym("ncap")]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), sym("n"), 4095n], 0n],
                [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n]
              ],
              [sym("progn"), [sym("set!"), sym("got"), 0n], [sym("break")]]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), sym("ctx"), 0n],
                    [sym("call"), "rt_acr_dio_stdin_read1", [sym("+"), sym("buf"), sym("n")], sym("job")],
                    [sym("sys"), sym("read"), sym("fd"), [sym("+"), sym("buf"), sym("n")], 1n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("rc"), -2n],
                [sym("progn"), [sym("set!"), sym("got"), 0n], [sym("break")]]
              ],
              [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
              [
                sym("if"),
                [sym("=="), sym("rc"), -11n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1n, sym("job")], 0n],
                    [sym("progn"), [sym("set!"), sym("got"), 0n], [sym("break")]]
                  ],
                  [sym("continue")]
                ]
              ],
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
              [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
              [sym("call-void"), "rt_acr_dio_rl_poison", sym("ctx")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 3n],
              [sym("ret")]
            ]
          ],
          [sym("if"), [sym("=="), sym("lim"), 4n], [sym("set!"), sym("got"), 0n]],
          [
            sym("if"),
            [sym("=="), sym("got"), 0n],
            [
              sym("progn"),
              [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
              [sym("ret")]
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
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("buf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("n")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, sym("cap")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, 1n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_readdir",
      [[sym("cpath"), sym("i64")], [sym("scratch"), sym("i64")], [sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("dirp"), sym("i64"), [sym("call-ext-raw"), "opendir", 0n, sym("cpath")]]],
            [
              sym("if"),
              [sym("=="), sym("dirp"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("let"),
              [
                [sym("cap"), sym("i64"), 4096n],
                [sym("out"), sym("i64"), sym("scratch")],
                [sym("is_mmap"), sym("i64"), 0n],
                [sym("used"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("=="), sym("out"), 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("out"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("out"), 0n], [sym("u>"), sym("out"), -4096n]],
                    [
                      sym("progn"),
                      [sym("call-ext-raw-void"), "closedir", 0n, sym("dirp")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                      [sym("ret")]
                    ]
                  ],
                  [sym("set!"), sym("is_mmap"), 1n]
                ]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let"),
                  [[sym("ent"), sym("i64"), [sym("call-ext-raw"), "readdir", 0n, sym("dirp")]]],
                  [sym("if"), [sym("=="), sym("ent"), 0n], [sym("break")]],
                  [
                    sym("let*"),
                    [
                      [
                        sym("nlen"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("ent")], 18n]]
                      ],
                      [sym("name_p"), sym("i64"), [sym("+"), sym("ent"), 21n]],
                      [sym("skip"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("nlen"), 1n],
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0n]],
                          46n
                        ]
                      ],
                      [sym("set!"), sym("skip"), 1n]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), sym("nlen"), 2n],
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0n]],
                          46n
                        ],
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 1n]],
                          46n
                        ]
                      ],
                      [sym("set!"), sym("skip"), 1n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("skip"), 0n],
                      [
                        sym("let"),
                        [[sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("used"), sym("nlen")], 1n]]],
                        [
                          sym("if"),
                          [sym("u>"), sym("need"), sym("cap")],
                          [
                            sym("let"),
                            [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1n]]],
                            [
                              sym("while"),
                              [sym("u<"), sym("ncap"), sym("need")],
                              [sym("set!"), sym("ncap"), [sym("shl"), sym("ncap"), 1n]]
                            ],
                            [
                              sym("if"),
                              [sym("u>"), sym("ncap"), 268435456n],
                              [
                                sym("progn"),
                                [
                                  sym("if"),
                                  [sym("!="), sym("is_mmap"), 0n],
                                  [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                ],
                                [sym("call-ext-raw-void"), "closedir", 0n, sym("dirp")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                                [sym("ret")]
                              ]
                            ],
                            [
                              sym("let"),
                              [[sym("nout"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("ncap"), 3n, 34n, -1n, 0n]]],
                              [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("nout"), 0n], [sym("u>"), sym("nout"), -4096n]],
                                [
                                  sym("progn"),
                                  [
                                    sym("if"),
                                    [sym("!="), sym("is_mmap"), 0n],
                                    [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                  ],
                                  [sym("call-ext-raw-void"), "closedir", 0n, sym("dirp")],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                                  [sym("ret")]
                                ]
                              ],
                              [sym("call-void"), "rt_acr_dio_memcpy", sym("nout"), sym("out"), sym("used")],
                              [
                                sym("if"),
                                [sym("!="), sym("is_mmap"), 0n],
                                [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                              ],
                              [sym("set!"), sym("out"), sym("nout")],
                              [sym("set!"), sym("cap"), sym("ncap")],
                              [sym("set!"), sym("is_mmap"), 1n]
                            ]
                          ]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("nlen"), 0n],
                          [
                            sym("call-void"),
                            "rt_acr_dio_memcpy",
                            [sym("+"), sym("out"), sym("used")],
                            sym("name_p"),
                            sym("nlen")
                          ]
                        ],
                        [
                          sym("store"),
                          sym("i8"),
                          [sym("i64->ptr"), [sym("+"), sym("out"), [sym("+"), sym("used"), sym("nlen")]]],
                          0n,
                          [sym("trunc"), sym("i8"), 0n]
                        ],
                        [sym("set!"), sym("used"), sym("need")]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-ext-raw-void"), "closedir", 0n, sym("dirp")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("out")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("used")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("job")],
                72n,
                [sym("if"), [sym("!="), sym("is_mmap"), 0n], sym("cap"), 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
              [sym("ret")]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 540672n, 589824n]],
              [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100n, sym("cpath"), sym("oflags"), 0n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("fd"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("let"),
              [
                [sym("dbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
                [sym("cap"), sym("i64"), 4096n],
                [sym("out"), sym("i64"), sym("scratch")],
                [sym("is_mmap"), sym("i64"), 0n],
                [sym("used"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("=="), sym("out"), 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("out"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("out"), 0n], [sym("u>"), sym("out"), -4096n]],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                      [sym("ret")]
                    ]
                  ],
                  [sym("set!"), sym("is_mmap"), 1n]
                ]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let"),
                  [[sym("nread"), sym("i64"), [sym("sys"), sym("getdents64"), sym("fd"), sym("dbuf"), 4096n]]],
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
                          [sym("ent"), sym("i64"), [sym("+"), sym("dbuf"), sym("pos")]],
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
                              [[sym("nlen"), sym("i64"), 0n]],
                              [
                                sym("while"),
                                [
                                  sym("!="),
                                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], sym("nlen")]],
                                  0n
                                ],
                                [sym("set!"), sym("nlen"), [sym("+"), sym("nlen"), 1n]]
                              ],
                              [
                                sym("let"),
                                [[sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("used"), sym("nlen")], 1n]]],
                                [
                                  sym("if"),
                                  [sym("u>"), sym("need"), sym("cap")],
                                  [
                                    sym("let"),
                                    [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1n]]],
                                    [
                                      sym("while"),
                                      [sym("u<"), sym("ncap"), sym("need")],
                                      [sym("set!"), sym("ncap"), [sym("shl"), sym("ncap"), 1n]]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("u>"), sym("ncap"), 268435456n],
                                      [
                                        sym("progn"),
                                        [
                                          sym("if"),
                                          [sym("!="), sym("is_mmap"), 0n],
                                          [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                        ],
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                                        [sym("ret")]
                                      ]
                                    ],
                                    [
                                      sym("let"),
                                      [[sym("nout"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("ncap"), 3n, 34n, -1n, 0n]]],
                                      [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("nout"), 0n], [sym("u>"), sym("nout"), -4096n]],
                                        [
                                          sym("progn"),
                                          [
                                            sym("if"),
                                            [sym("!="), sym("is_mmap"), 0n],
                                            [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                          ],
                                          [sym("sys-void"), sym("close"), sym("fd")],
                                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                                          [sym("ret")]
                                        ]
                                      ],
                                      [sym("call-void"), "rt_acr_dio_memcpy", sym("nout"), sym("out"), sym("used")],
                                      [
                                        sym("if"),
                                        [sym("!="), sym("is_mmap"), 0n],
                                        [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                      ],
                                      [sym("set!"), sym("out"), sym("nout")],
                                      [sym("set!"), sym("cap"), sym("ncap")],
                                      [sym("set!"), sym("is_mmap"), 1n]
                                    ]
                                  ]
                                ]
                              ],
                              [
                                sym("call-void"),
                                "rt_acr_dio_memcpy",
                                [sym("+"), sym("out"), sym("used")],
                                sym("name_p"),
                                [sym("+"), sym("nlen"), 1n]
                              ],
                              [sym("set!"), sym("used"), [sym("+"), [sym("+"), sym("used"), sym("nlen")], 1n]]
                            ]
                          ]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("sys-void"), sym("close"), sym("fd")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("out")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("used")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("job")],
                72n,
                [sym("if"), [sym("!="), sym("is_mmap"), 0n], sym("cap"), 0n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_fail_job",
      [
        [sym("job"), sym("i64")],
        [sym("cmd0"), sym("i64")],
        [sym("in_rd"), sym("i64")],
        [sym("in_wr"), sym("i64")],
        [sym("out_rd"), sym("i64")],
        [sym("out_wr"), sym("i64")],
        [sym("err_rd"), sym("i64")],
        [sym("err_wr"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("sys-void"), sym("close"), sym("in_rd")],
      [sym("sys-void"), sym("close"), sym("in_wr")],
      [sym("sys-void"), sym("close"), sym("out_rd")],
      [sym("sys-void"), sym("close"), sym("out_wr")],
      [sym("sys-void"), sym("close"), sym("err_rd")],
      [sym("sys-void"), sym("close"), sym("err_wr")],
      [
        sym("let"),
        [
          [sym("ob"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]],
          [sym("eb"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536n, 0n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("ob"), 0n], [sym("<="), sym("eb"), 0n]],
          [
            sym("progn"),
            [sym("if"), [sym(">"), sym("ob"), 0n], [sym("sys-void"), sym("munmap"), sym("ob"), 65536n]],
            [sym("if"), [sym(">"), sym("eb"), 0n], [sym("sys-void"), sym("munmap"), sym("eb"), 65536n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
            [sym("ret")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("el"), sym("i64"), [sym("call"), "rt_w1s_exec_fail_text", sym("eb"), 65536n, sym("cmd0")]],
            [sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]]
          ],
          [sym("store"), sym("i64"), sym("jp"), 56n, 127n],
          [sym("store"), sym("i64"), sym("jp"), 64n, sym("ob")],
          [sym("store"), sym("i64"), sym("jp"), 72n, 0n],
          [sym("store"), sym("i64"), sym("jp"), 80n, 65536n],
          [sym("store"), sym("i64"), sym("jp"), 96n, sym("eb")],
          [sym("store"), sym("i64"), sym("jp"), 104n, sym("el")],
          [sym("store"), sym("i64"), sym("jp"), 112n, 65536n],
          [sym("store"), sym("i64"), sym("jp"), 88n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_sys_exec",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("av_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
          [sym("in_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
          [sym("sin_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
          [sym("sb_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n]],
          [sym("p1"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("p2"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("p3"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("r1"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p1"), 524288n]]
        ],
        [
          sym("if"),
          [sym("<"), sym("r1"), 0n],
          [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n], [sym("ret")]]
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
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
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
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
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
                sym("let"),
                [[sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0n]]],
                [
                  sym("set!"),
                  sym("pid"),
                  [
                    sym("call"),
                    "rt_pal_spawn_exec_search",
                    sym("cmd0"),
                    sym("av_buf"),
                    0n,
                    sym("in_rd"),
                    sym("out_wr"),
                    sym("err_wr")
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_w1s_exec_fail_p", sym("pid")], 0n],
                  [
                    sym("progn"),
                    [
                      sym("call-void"),
                      "rt_acr_dio_exec_fail_job",
                      sym("job"),
                      sym("cmd0"),
                      sym("in_rd"),
                      sym("in_wr"),
                      sym("out_rd"),
                      sym("out_wr"),
                      sym("err_rd"),
                      sym("err_wr")
                    ],
                    [sym("ret")]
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
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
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
                [sym("!="), sym("in_rd"), 0n],
                [sym("sys-void"), sym("dup3"), sym("in_rd"), 0n, 0n],
                [sym("sys-void"), sym("fcntl"), 0n, 2n, 0n]
              ],
              [
                sym("if"),
                [sym("!="), sym("out_wr"), 1n],
                [sym("sys-void"), sym("dup3"), sym("out_wr"), 1n, 0n],
                [sym("sys-void"), sym("fcntl"), 1n, 2n, 0n]
              ],
              [
                sym("if"),
                [sym("!="), sym("err_wr"), 2n],
                [sym("sys-void"), sym("dup3"), sym("err_wr"), 2n, 0n],
                [sym("sys-void"), sym("fcntl"), 2n, 2n, 0n]
              ],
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
                        [sym("data"), "acr_d_dio_usrbin"],
                        sym("cmd0"),
                        sym("pbuf"),
                        sym("av_buf"),
                        sym("envp")
                      ],
                      [
                        sym("call-void"),
                        "rt_w1s_exec_try_pfx",
                        [sym("data"), "acr_d_dio_bin"],
                        sym("cmd0"),
                        sym("pbuf"),
                        sym("av_buf"),
                        sym("envp")
                      ],
                      [
                        sym("call-void"),
                        "rt_w1s_exec_try_pfx",
                        [sym("data"), "acr_d_dio_usrlocbin"],
                        sym("cmd0"),
                        sym("pbuf"),
                        sym("av_buf"),
                        sym("envp")
                      ]
                    ]
                  ]
                ],
                [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_sexec_pre"]],
                [sym("call-void"), "rt_write_all", 2n, sym("cmd0"), sym("clen")],
                [
                  sym("if"),
                  [sym("!="), sym("has_slash"), 0n],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_sexec_post2"]],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_sexec_post"]]
                ],
                [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_nl"]],
                [sym("sys-void"), sym("exit_group"), 127n]
              ]
            ]
          ],
          [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
          [sym("sys-void"), sym("close"), sym("in_rd")],
          [sym("sys-void"), sym("close"), sym("out_wr")],
          [sym("sys-void"), sym("close"), sym("err_wr")],
          [
            sym("let"),
            [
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
              [sym("blocked"), sym("i64"), 0n],
              [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]],
              [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24n]]],
              [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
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
                [sym("!="), [sym("or"), [sym("or"), sym("out_open"), sym("err_open")], sym("in_open")], 0n],
                [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n], [sym("break")]],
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
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 20000000n],
                [
                  sym("let"),
                  [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 3n, sym("ts"), 0n, 8n]]],
                  [sym("if"), [sym("=="), sym("prc"), -4n], [sym("continue")]],
                  [sym("if"), [sym("<"), sym("prc"), 0n], [sym("break")]],
                  [
                    sym("if"),
                    [sym("=="), sym("prc"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), sym("blocked"), 0n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("blocked"), 1n],
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, 1n]
                        ]
                      ],
                      [sym("call-void"), "rt_acr_dio_maybe_grow"],
                      [sym("continue")]
                    ]
                  ],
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
                              [sym("sys"), sym("write"), sym("in_wr"), [sym("+"), sym("in_buf"), sym("sin_off")], sym("rem_in")]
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
                              [
                                sym("call"),
                                "rt_acr_dio_grow_buf",
                                sym("out_buf"),
                                sym("out_used"),
                                sym("out_cap"),
                                sym("err_cap"),
                                sym("sb_rem")
                              ]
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
                              [
                                sym("call"),
                                "rt_acr_dio_grow_buf",
                                sym("err_buf"),
                                sym("err_used"),
                                sym("err_cap"),
                                sym("out_cap"),
                                sym("sb_rem")
                              ]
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
            [
              sym("if"),
              [sym("!="), sym("blocked"), 0n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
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
                [sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), -1n],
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
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  88n,
                  [sym("if"), [sym("=="), sym("grow_rc"), -2n], 2n, 1n]
                ],
                [sym("ret")]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0n, 0n],
            [sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), -1n],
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
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("code")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("out_buf")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, sym("out_used")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, sym("out_cap")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 96n, sym("err_buf")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n, sym("err_used")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 112n, sym("err_cap")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_publish_child",
      [[sym("job"), sym("i64")], [sym("pid"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n]],
          [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]],
          [sym("marked"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_spin_lock", sym("mlk")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n, sym("pid")],
        [
          sym("if"),
          [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
          [sym("set!"), sym("marked"), 1n]
        ],
        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
        [sym("if"), [sym("!="), sym("marked"), 0n], [sym("sys-void"), sym("kill"), sym("pid"), 9n]],
        [sym("ret"), sym("marked")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_cancelled",
      [[sym("job"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n]]],
        [sym("if"), [sym("=="), sym("act"), 0n], [sym("ret"), 0n]],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192n], 2n],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_unpublish_child",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n, -1n],
      [
        sym("let"),
        [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n]]],
        [
          sym("if"),
          [sym("!="), sym("act"), 0n],
          [
            sym("let"),
            [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]]],
            [sym("call-void"), "rt_spin_lock", sym("mlk")],
            [sym("call-void"), "rt_spin_unlock", sym("mlk")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_reap_child",
      [
        [sym("job"), sym("i64")],
        [sym("pid"), sym("i64")],
        [sym("wst"), sym("i64")],
        [sym("slot"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("si"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]], [sym("wrc"), sym("i64"), 0n]],
        [
          sym("impl"),
          [
            sym("apple"),
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("si")], 0n, [sym("trunc"), sym("i32"), 0n]],
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("si")], 12n, [sym("trunc"), sym("i32"), 0n]],
            [
              sym("let"),
              [[sym("nh"), sym("i64"), [sym("call"), "rt_pal_waitid_exited_nowait_nohang", sym("pid"), sym("si")]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("nh"), -4n],
                  [
                    sym("and"),
                    [sym("=="), sym("nh"), 0n],
                    [
                      sym("=="),
                      [sym("load"), sym("i32"), [sym("i64->ptr"), sym("si")], 12n],
                      [sym("trunc"), sym("i32"), 0n]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]]],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, 1n],
                  [sym("call-void"), "rt_acr_dio_maybe_grow"],
                  [
                    sym("while"),
                    [sym("=="), [sym("call"), "rt_pal_waitid_exited_nowait", sym("pid"), sym("si")], -4n],
                    [sym("set!"), sym("pid"), sym("pid")]
                  ],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                ]
              ]
            ]
          ],
          [
            sym("portable"),
            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("si")], 0n, [sym("trunc"), sym("i32"), 0n]],
            [
              sym("let"),
              [[sym("nh"), sym("i64"), [sym("sys"), sym("waitid"), 1n, sym("pid"), sym("si"), 16777221n, 0n]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("=="), sym("nh"), -4n],
                  [
                    sym("and"),
                    [sym("=="), sym("nh"), 0n],
                    [
                      sym("=="),
                      [sym("load"), sym("i32"), [sym("i64->ptr"), sym("si")], 0n],
                      [sym("trunc"), sym("i32"), 0n]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]]],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, 1n],
                  [sym("call-void"), "rt_acr_dio_maybe_grow"],
                  [
                    sym("while"),
                    [sym("=="), [sym("sys"), sym("waitid"), 1n, sym("pid"), sym("si"), 16777220n, 0n], -4n],
                    [sym("set!"), sym("pid"), sym("pid")]
                  ],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
        [
          sym("if"),
          [sym(">="), sym("slot"), 0n],
          [
            sym("let"),
            [
              [
                sym("ref_addr"),
                sym("i64"),
                [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3n]]
              ],
              [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
            [
              sym("while"),
              [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ref_addr")], 0n], 0n],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [sym("set!"), sym("wrc"), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0n, 0n]],
          [sym("if"), [sym("!="), sym("wrc"), -4n], [sym("break")]]
        ],
        [sym("ret"), sym("wrc")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_proc_spawn",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("av_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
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
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 4n],
            [sym("ret")]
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
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 4n],
              [sym("ret")]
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
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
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
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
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
                    0n,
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
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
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
                          [sym("data"), "acr_d_dio_usrbin"],
                          sym("cmd0"),
                          sym("pbuf"),
                          sym("av_buf"),
                          sym("envp")
                        ],
                        [
                          sym("call-void"),
                          "rt_w1s_exec_try_pfx",
                          [sym("data"), "acr_d_dio_bin"],
                          sym("cmd0"),
                          sym("pbuf"),
                          sym("av_buf"),
                          sym("envp")
                        ],
                        [
                          sym("call-void"),
                          "rt_w1s_exec_try_pfx",
                          [sym("data"), "acr_d_dio_usrlocbin"],
                          sym("cmd0"),
                          sym("pbuf"),
                          sym("av_buf"),
                          sym("envp")
                        ]
                      ]
                    ]
                  ],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_pspawn_pre"]],
                  [sym("call-void"), "rt_write_all", 2n, sym("cmd0"), sym("clen")],
                  [
                    sym("if"),
                    [sym("!="), sym("has_slash"), 0n],
                    [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_sexec_post2"]],
                    [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_sexec_post"]]
                  ],
                  [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "acr_d_dio_nl"]],
                  [sym("sys-void"), sym("exit_group"), 127n]
                ]
              ]
            ],
            [sym("sys-void"), sym("close"), sym("in_rd")],
            [sym("sys-void"), sym("close"), sym("out_wr")],
            [sym("sys-void"), sym("fcntl"), sym("in_wr"), 4n, 2048n],
            [sym("sys-void"), sym("fcntl"), sym("out_rd"), 4n, 2048n],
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
              [sym("store"), sym("i64"), sym("sp"), 0n, sym("handle_i")],
              [
                sym("xadd"),
                sym("i64"),
                [
                  sym("i64->ptr"),
                  [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot_idx"), 3n]]
                ],
                0n,
                1n
              ]
            ],
            [sym("call-void"), "rt_w1s_proc_unlock"],
            [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
            [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
            [
              sym("xadd"),
              sym("i64"),
              [
                sym("i64->ptr"),
                [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot_idx"), 3n]]
              ],
              0n,
              -1n
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("handle_i")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("handle_i")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 6n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_proc_write",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
          [sym("dbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
          [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
          [sym("slot"), sym("i64"), [sym("and"), sym("hi"), 63n]],
          [
            sym("sp_i"),
            sym("i64"),
            [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), sym("slot"), 5n]]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("dlen"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_proc_lock"],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0n], sym("hi")],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 5n],
                [sym("ret")]
              ]
            ],
            [
              sym("let"),
              [[sym("old_fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16n]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16n, -1n],
              [sym("call-void"), "rt_w1s_proc_unlock"],
              [sym("if"), [sym(">="), sym("old_fd"), 0n], [sym("sys-void"), sym("close"), sym("old_fd")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
              [sym("ret")]
            ]
          ]
        ],
        [sym("call-void"), "rt_w1s_proc_lock"],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0n], sym("hi")],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_proc_unlock"],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 5n],
            [sym("ret")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16n]],
            [sym("pid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("fd"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_proc_unlock"],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
            ]
          ],
          [
            sym("let"),
            [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030n, 0n]]],
            [
              sym("if"),
              [sym("<"), sym("dupfd"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("xadd"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3n]]],
              0n,
              1n
            ],
            [sym("call-void"), "rt_w1s_proc_unlock"],
            [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [sym("call"), "rt_acr_dio_write_all", sym("dupfd"), sym("dbuf"), sym("dlen"), sym("job")]
                ]
              ],
              [sym("sys-void"), sym("close"), sym("dupfd")],
              [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
              [
                sym("xadd"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3n]]],
                0n,
                -1n
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("job")],
                88n,
                [sym("if"), [sym("<"), sym("rc"), 0n], 1n, 0n]
              ],
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("hi")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 6n]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_proc_read_line",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
          [sym("sb_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
          [sym("slot"), sym("i64"), [sym("and"), sym("hi"), 63n]],
          [
            sym("sp_i"),
            sym("i64"),
            [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), sym("slot"), 5n]]
          ]
        ],
        [sym("call-void"), "rt_w1s_proc_lock"],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0n], sym("hi")],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_proc_unlock"],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 5n],
            [sym("ret")]
          ]
        ],
        [
          sym("let"),
          [
            [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 24n]],
            [sym("pid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("fd"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_proc_unlock"],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("shr"), sym("fd"), 32n], 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1s_proc_unlock"],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 3n],
              [sym("ret")]
            ]
          ],
          [
            sym("let"),
            [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030n, 0n]]],
            [
              sym("if"),
              [sym("<"), sym("dupfd"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("xadd"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3n]]],
              0n,
              1n
            ],
            [sym("call-void"), "rt_w1s_proc_unlock"],
            [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
            [sym("call-void"), "rt_acr_dio_fd_read_line", sym("dupfd"), sym("hi"), sym("sb_rem"), sym("job")],
            [sym("sys-void"), sym("close"), sym("dupfd")],
            [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
            [
              sym("xadd"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3n]]],
              0n,
              -1n
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 0n],
                  [
                    sym("let"),
                    [
                      [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
                      [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("rbuf"), 0n], [sym(">"), sym("rcap"), 0n]],
                      [sym("sys-void"), sym("munmap"), sym("rbuf"), sym("rcap")]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, 0n],
                [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("hi")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 6n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_write_nonblock",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64")],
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
            [sym("if"), [sym("=="), sym("rc"), -11n], [sym("ret"), 1n, sym("off")]],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), -1n, sym("off")]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), 0n, sym("off")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_write_all",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("job"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("off"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n], [sym("ret"), -1n]],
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
            [
              sym("if"),
              [sym("=="), sym("rc"), -11n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 4n, sym("job")], 0n],
                  [sym("ret"), -1n]
                ],
                [sym("continue")]
              ]
            ],
            [sym("if"), [sym("<="), sym("rc"), 0n], [sym("ret"), -1n]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_cancel_proc",
      [[sym("job"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("a0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
          [sym("r0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
          [sym("e0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("hi")],
        [sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("a0")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("r0")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, sym("e0")]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_proc_wait",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
          [sym("slot"), sym("i64"), [sym("and"), sym("hi"), 63n]],
          [
            sym("sp_i"),
            sym("i64"),
            [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), sym("slot"), 5n]]
          ]
        ],
        [sym("call-void"), "rt_w1s_proc_lock"],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0n], sym("hi")],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1s_proc_unlock"],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 5n],
            [sym("ret")]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("pid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8n]],
            [sym("in_w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16n]],
            [sym("out_raw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 24n]],
            [
              sym("out_r"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("out_raw"), 0n], -1n, [sym("and"), sym("out_raw"), 2147483647n]]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0n, -1n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16n, -1n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 24n, -1n],
          [sym("call-void"), "rt_w1s_proc_unlock"],
          [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
          [sym("if"), [sym(">="), sym("in_w"), 0n], [sym("sys-void"), sym("close"), sym("in_w")]],
          [
            sym("if"),
            [sym(">="), sym("out_r"), 0n],
            [
              sym("let"),
              [[sym("dbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2048n]]]],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n], [sym("break")]],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("out_r"), sym("dbuf"), 2048n]]],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("=="), sym("rc"), -11n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("out_r"), 1n, sym("job")], 0n],
                        [sym("break")]
                      ],
                      [sym("continue")]
                    ]
                  ],
                  [sym("if"), [sym("<="), sym("rc"), 0n], [sym("break")]]
                ]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]], [sym("wrc"), sym("i64"), 0n]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0n, 0n],
            [
              sym("set!"),
              sym("wrc"),
              [sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), sym("slot")]
            ],
            [sym("if"), [sym(">="), sym("out_r"), 0n], [sym("sys-void"), sym("close"), sym("out_r")]],
            [sym("call-void"), "rt_w1s_proc_lock"],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0n, 0n],
            [sym("call-void"), "rt_w1s_proc_unlock"],
            [
              sym("if"),
              [sym("<"), sym("wrc"), 0n],
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n], [sym("ret")]]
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
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("code")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_write_slow",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
          [sym("buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
          [sym("mflags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n]],
          [sym("cpath"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 96n]],
          [sym("oflags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n]],
          [sym("mode"), sym("i64"), [sym("and"), sym("mflags"), 4095n]],
          [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]],
          [sym("qcnt"), sym("i64"), [sym("sym-addr"), "acr_dio_queued"]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
          [sym("blocked"), sym("i64"), 0n],
          [sym("off"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("fd"), 0n],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), sym("blocked"), 0n],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("ofd"),
                sym("i64"),
                [sym("sys"), sym("openat"), -100n, sym("cpath"), sym("oflags"), sym("mode")]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("ofd"), 0n],
              [sym("progn"), [sym("set!"), sym("fd"), sym("ofd")], [sym("break")]]
            ],
            [sym("if"), [sym("=="), sym("ofd"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("!="), sym("ofd"), -6n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("blocked"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("blocked"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("blocked"), 1n],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, 1n]
              ]
            ],
            [sym("call-void"), "rt_acr_dio_maybe_grow"],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 20000000n],
            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("blocked"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0n], 0n],
              [
                sym("let"),
                [
                  [
                    sym("ofd2"),
                    sym("i64"),
                    [sym("sys"), sym("openat"), -100n, sym("cpath"), sym("oflags"), sym("mode")]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("ofd2"), 0n],
                  [sym("progn"), [sym("set!"), sym("fd"), sym("ofd2")], [sym("break")]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("ofd2"), -6n], [sym("!="), sym("ofd2"), -4n]],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("!="), sym("blocked"), 0n],
                      [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                    [sym("ret")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("blocked"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, -1n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 8n],
                [sym("ret")]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), sym("blocked"), 0n],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
              ],
              [sym("sys-void"), sym("close"), sym("fd")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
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
                  sym("write"),
                  sym("fd"),
                  [sym("+"), sym("buf"), sym("off")],
                  [sym("-"), sym("n"), sym("off")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("=="), sym("rc"), -11n],
              [
                sym("progn"),
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0n, [sym("trunc"), sym("i32"), sym("fd")]],
                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4n, [sym("trunc"), sym("i16"), 4n]],
                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6n, [sym("trunc"), sym("i16"), 0n]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 20000000n],
                [
                  sym("let"),
                  [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1n, sym("ts"), 0n, 8n]]],
                  [sym("if"), [sym(">"), sym("prc"), 0n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("=="), sym("prc"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), sym("blocked"), 0n],
                        [
                          sym("progn"),
                          [sym("set!"), sym("blocked"), 1n],
                          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, 1n]
                        ]
                      ],
                      [sym("call-void"), "rt_acr_dio_maybe_grow"],
                      [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("!="), sym("blocked"), 0n],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                          ],
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                          [sym("ret")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0n], 0n],
                        [
                          sym("progn"),
                          [
                            sym("if"),
                            [sym("!="), sym("blocked"), 0n],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                          ],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("fd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("off")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 8n],
                          [sym("ret")]
                        ]
                      ]
                    ]
                  ],
                  [sym("continue")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("<="), sym("rc"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym("!="), sym("blocked"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
                ],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("blocked"), 0n],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
        ],
        [
          sym("if"),
          [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
          [
            sym("progn"),
            [sym("sys-void"), sym("close"), sym("fd")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("mflags"), 65536n], 0n],
          [sym("sys-void"), sym("fchmod"), sym("fd"), sym("mode")]
        ],
        [sym("sys-void"), sym("close"), sym("fd")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_exec_job",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("op"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n]],
          [sym("arg0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]],
          [sym("arg1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n]],
          [sym("arg2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n]],
          [sym("arg3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n]],
          [sym("nofollow"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 131072n, 32768n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 1n],
          [
            sym("let*"),
            [
              [sym("sb"), sym("i64"), sym("arg3")],
              [
                sym("oflags"),
                sym("i64"),
                [sym("or"), 526336n, [sym("if"), [sym("=="), sym("sb"), 2n], sym("nofollow"), 0n]]
              ],
              [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100n, sym("arg0"), sym("oflags"), 0n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("fd"), 0n],
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n], [sym("ret")]]
            ],
            [
              sym("let*"),
              [
                [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
                [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                [
                  sym("mode"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("<"), sym("src"), 0n],
                    0n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
                  ]
                ],
                [
                  sym("fsize"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("<"), sym("src"), 0n],
                    0n,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 8n]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("src"), 0n], [sym("=="), [sym("and"), sym("mode"), 61440n], 16384n]],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                  [sym("ret")]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("sb"), 2n],
                      [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                      [sym("ret")]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 7n],
                  [sym("ret")]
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
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
                      [sym("ret")]
                    ]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("b"), sym("i64")], [sym("n"), sym("i64")], [sym("c"), sym("i64")], [sym("e"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_read_stream", sym("fd"), sym("arg1")],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("b")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("n")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, sym("c")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, sym("e")],
                    [sym("ret")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("u>"), sym("fsize"), 268435456n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                  [sym("ret")]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("<="), sym("fsize"), 4096n], [sym("!="), sym("arg1"), 0n]],
                [
                  sym("let"),
                  [[sym("off"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("off"), sym("fsize")],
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
                            [sym("+"), sym("arg1"), sym("off")],
                            [sym("-"), sym("fsize"), sym("off")]
                          ]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                      [
                        sym("if"),
                        [sym("<"), sym("rc"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                          [sym("ret")]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                      [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                  ],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("arg1")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("off")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
                  [sym("ret")]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("fsize"), 4095n], -4096n]],
                  [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                    [sym("ret")]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("off"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("off"), sym("fsize")],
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
                            [sym("-"), sym("fsize"), sym("off")]
                          ]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                      [
                        sym("if"),
                        [sym("<"), sym("rc"), 0n],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                          [sym("sys-void"), sym("close"), sym("fd")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                          [sym("ret")]
                        ]
                      ],
                      [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                      [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                  ],
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("buf")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("off")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, sym("cap")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
                  [sym("ret")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 2n], [sym("=="), sym("op"), 3n]],
          [
            sym("let*"),
            [
              [sym("sb"), sym("i64"), sym("arg3")],
              [sym("base_fl"), sym("i64"), [sym("if"), [sym("=="), sym("op"), 2n], 526913n, 527425n]],
              [
                sym("oflags"),
                sym("i64"),
                [
                  sym("or"),
                  sym("base_fl"),
                  [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 3n], [sym("=="), sym("sb"), 2n]],
                    sym("nofollow"),
                    0n
                  ]
                ]
              ],
              [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100n, sym("arg0"), sym("oflags"), 420n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("fd"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), sym("fd"), -6n],
                    [sym("!="), sym("sb"), 2n],
                    [sym("=="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
                      [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]],
                      [
                        sym("mode"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("<"), sym("src"), 0n],
                          0n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym(">="), sym("src"), 0n], [sym("=="), [sym("and"), sym("mode"), 61440n], 4096n]],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, -1n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n, [sym("and"), sym("oflags"), -65n]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 7n],
                        [sym("ret")]
                      ]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("let*"),
                [
                  [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
                  [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                  [
                    sym("mode"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("<"), sym("src"), 0n],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("src"), 0n], [sym("!="), [sym("and"), sym("mode"), 61440n], 32768n]],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                    [sym("ret")]
                  ]
                ]
              ]
            ],
            [
              sym("let-mv"),
              [[sym("wst"), sym("i64")], [sym("woff"), sym("i64")]],
              [sym("call"), "rt_acr_dio_write_nonblock", sym("fd"), sym("arg1"), sym("arg2")],
              [
                sym("if"),
                [sym("=="), sym("wst"), 1n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("sb"), 2n],
                      [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                      [sym("ret")]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("woff")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n, [sym("and"), sym("oflags"), -65n]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 7n],
                  [sym("ret")]
                ]
              ],
              [sym("sys-void"), sym("close"), sym("fd")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("job")],
                88n,
                [sym("if"), [sym("<"), sym("wst"), 0n], 1n, 0n]
              ],
              [sym("ret")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 4n],
          [
            sym("let*"),
            [
              [sym("m"), sym("i64"), [sym("and"), sym("arg3"), 4095n]],
              [sym("sb"), sym("i64"), [sym("sar"), sym("arg3"), 16n]],
              [
                sym("oflags"),
                sym("i64"),
                [sym("or"), 526913n, [sym("if"), [sym("=="), sym("sb"), 2n], sym("nofollow"), 0n]]
              ],
              [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100n, sym("arg0"), sym("oflags"), sym("m")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("fd"), 0n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), sym("fd"), -6n],
                    [sym("!="), sym("sb"), 2n],
                    [sym("=="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n]
                  ],
                  [
                    sym("let*"),
                    [
                      [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
                      [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]],
                      [
                        sym("st_mode"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("<"), sym("src"), 0n],
                          0n,
                          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym(">="), sym("src"), 0n], [sym("=="), [sym("and"), sym("st_mode"), 61440n], 4096n]],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, -1n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n, [sym("and"), sym("oflags"), -65n]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 7n],
                        [sym("ret")]
                      ]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                [sym("ret")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("let*"),
                [
                  [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
                  [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                  [
                    sym("st_mode"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("<"), sym("src"), 0n],
                      0n,
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("src"), 0n], [sym("!="), [sym("and"), sym("st_mode"), 61440n], 32768n]],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                    [sym("ret")]
                  ]
                ]
              ]
            ],
            [
              sym("let-mv"),
              [[sym("wst"), sym("i64")], [sym("woff"), sym("i64")]],
              [sym("call"), "rt_acr_dio_write_nonblock", sym("fd"), sym("arg1"), sym("arg2")],
              [
                sym("if"),
                [sym("=="), sym("wst"), 1n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("=="), sym("sb"), 2n],
                      [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                      [sym("ret")]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("woff")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n, [sym("and"), sym("oflags"), -65n]],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 7n],
                  [sym("ret")]
                ]
              ],
              [
                sym("if"),
                [sym("<"), sym("wst"), 0n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("close"), sym("fd")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                  [sym("ret")]
                ]
              ],
              [sym("sys-void"), sym("fchmod"), sym("fd"), sym("m")],
              [sym("sys-void"), sym("close"), sym("fd")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
              [sym("ret")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 5n],
          [
            sym("let*"),
            [
              [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
              [sym("rc"), sym("i64"), [sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
            [
              sym("if"),
              [sym(">="), sym("rc"), 0n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  64n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  72n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 8n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  80n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 16n]
                ]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 6n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("mkdirat"), -100n, sym("arg0"), 493n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 7n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("renameat"), -100n, sym("arg0"), -100n, sym("arg1")]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 8n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("unlinkat"), -100n, sym("arg0"), 0n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 9n],
          [
            sym("impl"),
            [
              sym("apple"),
              [
                sym("let"),
                [[sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("pfd_i")],
                  0n,
                  [sym("trunc"), sym("i32"), sym("arg0")]
                ],
                [
                  sym("store"),
                  sym("i16"),
                  [sym("i64->ptr"), sym("pfd_i")],
                  4n,
                  [sym("trunc"), sym("i16"), sym("arg1")]
                ],
                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6n, [sym("trunc"), sym("i16"), 0n]],
                [
                  sym("let"),
                  [[sym("rc"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("=="), 1n, 1n],
                    [sym("set!"), sym("rc"), [sym("call"), "rt_pal_poll", sym("pfd_i"), 1n, sym("arg2")]],
                    [sym("if"), [sym("!="), sym("rc"), -4n], [sym("break")]]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("rc"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("job")],
                        56n,
                        [
                          sym("and"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6n]],
                          65535n
                        ]
                      ],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n]
                    ],
                    [
                      sym("progn"),
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("job")],
                        88n,
                        [sym("if"), [sym("<"), sym("rc"), 0n], sym("rc"), 0n]
                      ]
                    ]
                  ],
                  [sym("ret")]
                ]
              ]
            ],
            [
              sym("portable"),
              [
                sym("let"),
                [[sym("epfd"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288n]]],
                [
                  sym("if"),
                  [sym("<"), sym("epfd"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("epfd")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, sym("epfd")],
                    [sym("ret")]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [sym("evfd"), sym("i64"), [sym("call"), "rt_acr_sys_eventfd2", 0n, 526336n]],
                    [sym("ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                    [sym("out_ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
                  ],
                  [
                    sym("if"),
                    [sym(">="), sym("evfd"), 0n],
                    [
                      sym("progn"),
                      [sym("store"), sym("i32"), [sym("i64->ptr"), sym("ev_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_i")], 4n, sym("evfd")],
                      [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1n, sym("evfd"), sym("ev_i")]
                    ]
                  ],
                  [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("ev_i")],
                    0n,
                    [sym("trunc"), sym("i32"), sym("arg1")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_i")], 4n, sym("arg0")],
                  [
                    sym("let"),
                    [
                      [
                        sym("ctl_rc"),
                        sym("i64"),
                        [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1n, sym("arg0"), sym("ev_i")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("ctl_rc"), 0n],
                      [
                        sym("progn"),
                        [sym("if"), [sym(">="), sym("evfd"), 0n], [sym("sys-void"), sym("close"), sym("evfd")]],
                        [sym("sys-void"), sym("close"), sym("epfd")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("ctl_rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, sym("ctl_rc")],
                        [sym("ret")]
                      ]
                    ]
                  ],
                  [
                    sym("let"),
                    [[sym("rc"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), 1n, 1n],
                      [
                        sym("set!"),
                        sym("rc"),
                        [sym("call"), "rt_acr_sys_epoll_wait", sym("epfd"), sym("out_ev_i"), 1n, sym("arg2")]
                      ],
                      [sym("if"), [sym("!="), sym("rc"), -4n], [sym("break")]]
                    ],
                    [sym("if"), [sym(">="), sym("evfd"), 0n], [sym("sys-void"), sym("close"), sym("evfd")]],
                    [sym("sys-void"), sym("close"), sym("epfd")],
                    [
                      sym("if"),
                      [sym(">"), sym("rc"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("job")],
                          56n,
                          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("out_ev_i")], 0n]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n]
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
                        [
                          sym("store"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("job")],
                          88n,
                          [sym("if"), [sym("<"), sym("rc"), 0n], sym("rc"), 0n]
                        ]
                      ]
                    ],
                    [sym("ret")]
                  ]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 10n],
          [
            sym("let*"),
            [
              [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48n]]],
              [
                sym("rc"),
                sym("i64"),
                [sym("call"), "rt_acr_dio_stat_at", -100n, sym("arg0"), 2304n, 256n, sym("st_i")]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
            [
              sym("if"),
              [sym(">="), sym("rc"), 0n],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  64n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  72n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 8n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  80n,
                  [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 16n]
                ]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 11n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("readlinkat"), -100n, sym("arg0"), sym("arg1"), 4096n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 12n],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("sys"), sym("getcwd"), sym("arg0"), 4096n]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("rc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 13n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_dio_exec_readdir", sym("arg0"), sym("arg1"), sym("job")],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 14n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_dio_fd_read_line", 0n, 0n, sym("arg0"), sym("job")],
            [sym("ret")]
          ]
        ],
        [
          sym("impl"),
          [
            sym("android"),
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("op"), 15n], [sym("=="), sym("op"), 16n]],
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n], [sym("ret")]]
            ]
          ],
          [
            sym("portable"),
            [
              sym("if"),
              [sym("=="), sym("op"), 15n],
              [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_sys_exec", sym("job")], [sym("ret")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("op"), 16n],
              [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_spawn", sym("job")], [sym("ret")]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 17n],
          [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_write", sym("job")], [sym("ret")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 18n],
          [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_read_line", sym("job")], [sym("ret")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 19n],
          [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")], [sym("ret")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 20n],
          [
            sym("let"),
            [
              [sym("wst"), sym("i64"), 0n],
              [sym("spin"), sym("i64"), 4000n],
              [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_fast_slow"]],
              [sym("blocked"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let*"),
                [
                  [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
                  [
                    sym("slice_dl"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("or"), [sym("<"), sym("now"), 0n], [sym("<"), [sym("-"), sym("arg1"), sym("now")], 100000000n]],
                      sym("arg1"),
                      [sym("+"), sym("now"), 100000000n]
                    ]
                  ]
                ],
                [
                  sym("set!"),
                  sym("wst"),
                  [sym("call"), "rt_w1s_shm_call_wait", sym("arg0"), sym("spin"), sym("slice_dl")]
                ],
                [sym("set!"), sym("spin"), 0n],
                [sym("if"), [sym("!="), sym("wst"), 0n], [sym("break")]],
                [
                  sym("let"),
                  [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                  [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("now2"), 0n], [sym(">="), sym("now2"), sym("arg1")]],
                    [sym("break")]
                  ]
                ],
                [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n], [sym("break")]],
                [
                  sym("if"),
                  [sym("=="), sym("blocked"), 0n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("blocked"), 1n],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, 1n]
                  ]
                ],
                [sym("call-void"), "rt_acr_dio_fast_maybe_grow"]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("blocked"), 0n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0n, -1n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("wst")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 21n],
          [
            sym("let-mv"),
            [[sym("b"), sym("i64")], [sym("n"), sym("i64")], [sym("c"), sym("i64")], [sym("e"), sym("i64")]],
            [sym("call"), "rt_acr_dio_read_stream_slow", sym("arg0"), sym("arg1"), sym("job")],
            [sym("sys-void"), sym("close"), sym("arg0")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, sym("b")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, sym("n")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, sym("c")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, sym("e")],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 22n],
          [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_write_slow", sym("job")], [sym("ret")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_op_is_fast",
      [[sym("op"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("if"),
          [
            sym("or"),
            [sym("and"), [sym(">="), sym("op"), 1n], [sym("<="), sym("op"), 8n]],
            [
              sym("or"),
              [sym("and"), [sym(">="), sym("op"), 10n], [sym("<="), sym("op"), 13n]],
              [sym("=="), sym("op"), 20n]
            ]
          ],
          1n,
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_spawn_worker",
      [[sym("wid"), sym("i64")], [sym("lane"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
              [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [
                sym("entry"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("lane"), 0n],
                  [sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                  [sym("sym-addr"), "rt_acr_dio_worker_entry"]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("tc"), 0n], [sym("ret"), -1n]],
            [
              sym("if"),
              [
                sym("<"),
                [sym("call"), "rt_pal_thread_spawn_tc", sym("entry"), sym("wid"), sym("tc"), sym("tid_out")],
                0n
              ],
              [sym("progn"), [sym("sys-void"), sym("munmap"), sym("tc"), 131072n], [sym("ret"), -1n]]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [
              [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, 0n, 0n, 0n, 0n]],
              [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [
                sym("entry"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("lane"), 0n],
                  [sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                  [sym("sym-addr"), "rt_acr_dio_worker_entry"]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("tc"), 0n], [sym("ret"), -1n]],
            [
              sym("if"),
              [
                sym("<"),
                [sym("call"), "rt_pal_thread_spawn_tc", sym("entry"), sym("wid"), sym("tc"), sym("tid_out")],
                0n
              ],
              [sym("progn"), [sym("sys-void"), sym("munmap"), sym("tc"), 131072n], [sym("ret"), -1n]]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 524288n, 3n, 34n, -1n, 0n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
              [sym("ret"), -1n]
            ],
            [
              sym("if"),
              [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096n, 0n], 0n],
              [sym("progn"), [sym("sys-void"), sym("munmap"), sym("stk"), 524288n], [sym("ret"), -1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("tc"),
                  sym("i64"),
                  [sym("call"), "rt_w2p_alloc_thread_tc", 0n, 3n, 0n, [sym("+"), sym("stk"), 65536n], 0n, 0n, 0n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("tc"), 0n],
                [sym("progn"), [sym("sys-void"), sym("munmap"), sym("stk"), 524288n], [sym("ret"), -1n]]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("entry"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("!="), sym("lane"), 0n],
                      [sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                      [sym("sym-addr"), "rt_acr_dio_worker_entry"]
                    ]
                  ],
                  [
                    sym("tid"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_clone_thread",
                      sym("entry"),
                      sym("wid"),
                      [sym("+"), sym("stk"), 524272n],
                      sym("tc")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("tid"), 0n],
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072n],
                    [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                    [sym("ret"), -1n]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_maybe_grow",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("nw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]], 0n]
          ],
          [
            sym("q"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_queued"]], 0n]
          ],
          [
            sym("r"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_running"]], 0n]
          ],
          [
            sym("s"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_slow"]], 0n]
          ],
          [
            sym("b"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_readers"]], 0n]
          ],
          [
            sym("base"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_base"]], 0n]
          ],
          [
            sym("lim"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym(">="), sym("b"), 56n], [sym("<"), [sym("+"), sym("base"), sym("s")], 64n]],
              64n,
              [sym("+"), sym("base"), sym("s")]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<="), sym("q"), 0n],
            [sym("<="), [sym("+"), sym("q"), sym("r")], sym("nw")],
            [sym(">="), sym("nw"), sym("lim")],
            [sym(">="), sym("nw"), 64n]
          ],
          [sym("ret")]
        ],
        [
          sym("let"),
          [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_init_lock"]]],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("set!"),
            sym("nw"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]], 0n]
          ],
          [
            sym("set!"),
            sym("q"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_queued"]], 0n]
          ],
          [
            sym("set!"),
            sym("r"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_running"]], 0n]
          ],
          [
            sym("set!"),
            sym("s"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_slow"]], 0n]
          ],
          [
            sym("set!"),
            sym("b"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_readers"]], 0n]
          ],
          [
            sym("set!"),
            sym("lim"),
            [
              sym("if"),
              [sym("and"), [sym(">="), sym("b"), 56n], [sym("<"), [sym("+"), sym("base"), sym("s")], 64n]],
              64n,
              [sym("+"), sym("base"), sym("s")]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym(">"), sym("q"), 0n],
              [sym(">"), [sym("+"), sym("q"), sym("r")], sym("nw")],
              [sym("<"), sym("nw"), sym("lim")],
              [sym("<"), sym("nw"), 64n]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_acr_dio_spawn_worker", sym("nw"), 0n], 0n],
              [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]],
                0n,
                [sym("+"), sym("nw"), 1n]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_fast_maybe_grow",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("nw"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]], 0n]
          ],
          [
            sym("q"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_queued"]], 0n]
          ],
          [
            sym("r"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_running"]], 0n]
          ],
          [
            sym("s"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_slow"]], 0n]
          ],
          [
            sym("b"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_readers"]], 0n]
          ],
          [
            sym("base"),
            sym("i64"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_base"]], 0n]
          ],
          [
            sym("lim"),
            sym("i64"),
            [
              sym("if"),
              [sym("and"), [sym(">="), sym("b"), 24n], [sym("<"), [sym("+"), sym("base"), sym("s")], 25n]],
              25n,
              [sym("+"), sym("base"), sym("s")]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<="), sym("q"), 0n],
            [sym("<="), [sym("+"), sym("q"), sym("r")], sym("nw")],
            [sym(">="), sym("nw"), sym("lim")],
            [sym(">="), sym("nw"), 32n]
          ],
          [sym("ret")]
        ],
        [
          sym("let"),
          [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_fast_init_lock"]]],
          [sym("call-void"), "rt_spin_lock", sym("lk")],
          [
            sym("set!"),
            sym("nw"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]], 0n]
          ],
          [
            sym("set!"),
            sym("q"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_queued"]], 0n]
          ],
          [
            sym("set!"),
            sym("r"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_running"]], 0n]
          ],
          [
            sym("set!"),
            sym("s"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_slow"]], 0n]
          ],
          [
            sym("set!"),
            sym("b"),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_readers"]], 0n]
          ],
          [
            sym("set!"),
            sym("lim"),
            [
              sym("if"),
              [sym("and"), [sym(">="), sym("b"), 24n], [sym("<"), [sym("+"), sym("base"), sym("s")], 25n]],
              25n,
              [sym("+"), sym("base"), sym("s")]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym(">"), sym("q"), 0n],
              [sym(">"), [sym("+"), sym("q"), sym("r")], sym("nw")],
              [sym("<"), sym("nw"), sym("lim")],
              [sym("<"), sym("nw"), 32n]
            ],
            [
              sym("if"),
              [sym("=="), [sym("call"), "rt_acr_dio_spawn_worker", sym("nw"), 1n], 0n],
              [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]],
                0n,
                [sym("+"), sym("nw"), 1n]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("lk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_job_blocking",
      [[sym("job"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("op"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n]]],
        [
          sym("ret"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("op"), 14n],
              [
                sym("or"),
                [sym("=="), sym("op"), 18n],
                [
                  sym("or"),
                  [sym("=="), sym("op"), 19n],
                  [sym("or"), [sym("=="), sym("op"), 20n], [sym("=="), sym("op"), 21n]]
                ]
              ]
            ],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_cancel_job",
      [[sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("op"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n]],
          [sym("arg0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("op"), 21n], [sym("=="), sym("op"), 22n]],
          [
            sym("progn"),
            [sym("if"), [sym(">="), sym("arg0"), 0n], [sym("sys-void"), sym("close"), sym("arg0")]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 18n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, 0n],
            [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("arg0")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 6n],
            [sym("ret")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 19n],
          [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")], [sym("ret")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("op"), 20n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("ret")]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, 0n],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("job")],
          88n,
          [sym("if"), [sym("=="), sym("op"), 14n], 0n, 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_worker_loop",
      [[sym("lane"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("qlk"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("lane"), 0n],
              [sym("sym-addr"), "acr_dio_fast_q_lock"],
              [sym("sym-addr"), "acr_dio_q_lock"]
            ]
          ],
          [
            sym("qhd"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("lane"), 0n],
              [sym("sym-addr"), "acr_dio_fast_q_head"],
              [sym("sym-addr"), "acr_dio_q_head"]
            ]
          ],
          [
            sym("qtl"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("lane"), 0n],
              [sym("sym-addr"), "acr_dio_fast_q_tail"],
              [sym("sym-addr"), "acr_dio_q_tail"]
            ]
          ],
          [
            sym("qft"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("lane"), 0n],
              [sym("sym-addr"), "acr_dio_fast_q_futex"],
              [sym("sym-addr"), "acr_dio_q_futex"]
            ]
          ],
          [
            sym("qcnt"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("lane"), 0n],
              [sym("sym-addr"), "acr_dio_fast_queued"],
              [sym("sym-addr"), "acr_dio_queued"]
            ]
          ],
          [
            sym("rcnt"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("lane"), 0n],
              [sym("sym-addr"), "acr_dio_fast_running"],
              [sym("sym-addr"), "acr_dio_running"]
            ]
          ],
          [
            sym("bcnt"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("lane"), 0n],
              [sym("sym-addr"), "acr_dio_fast_readers"],
              [sym("sym-addr"), "acr_dio_readers"]
            ]
          ],
          [sym("bcap"), sym("i64"), [sym("if"), [sym("!="), sym("lane"), 0n], 24n, 56n]],
          [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [
              [sym("job"), sym("i64"), 0n],
              [sym("prev"), sym("i64"), 0n],
              [sym("blk"), sym("i64"), 0n],
              [sym("can_cancel"), sym("i64"), 0n],
              [sym("skipped"), sym("i64"), 0n],
              [sym("seq"), sym("i64"), 0n]
            ],
            [sym("call-void"), "rt_spin_lock", sym("qlk")],
            [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n]],
            [
              sym("while"),
              [sym("!="), sym("job"), 0n],
              [sym("set!"), sym("blk"), [sym("call"), "rt_acr_dio_job_blocking", sym("job")]],
              [
                sym("if"),
                [sym("!="), sym("blk"), 0n],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
                  [sym("progn"), [sym("set!"), sym("can_cancel"), 1n], [sym("break")]],
                  [
                    sym("if"),
                    [sym("<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("bcnt")], 0n], sym("bcap")],
                    [sym("break")],
                    [sym("set!"), sym("skipped"), 1n]
                  ]
                ],
                [sym("break")]
              ],
              [sym("set!"), sym("prev"), sym("job")],
              [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("job"), 0n],
              [
                sym("let"),
                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n, 0n],
                [
                  sym("if"),
                  [sym("=="), sym("prev"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n, sym("nxt")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0n, sym("nxt")]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("nxt"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n, sym("prev")]
                ],
                [
                  sym("store-rel"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("qcnt")],
                  0n,
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0n], 1n]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("rcnt")], 0n, 1n],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("blk"), 0n], [sym("=="), sym("can_cancel"), 0n]],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("bcnt")], 0n, 1n]
                ]
              ],
              [sym("set!"), sym("seq"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0n]]
            ],
            [sym("call-void"), "rt_spin_unlock", sym("qlk")],
            [
              sym("if"),
              [sym("=="), sym("job"), 0n],
              [
                sym("progn"),
                [
                  sym("impl"),
                  [
                    sym("acr-lib"),
                    [
                      sym("if"),
                      [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_lib_stopping"]], 0n],
                        0n
                      ],
                      [sym("break")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("skipped"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 20000000n],
                    [sym("sys-void"), sym("futex"), sym("qft"), 128n, sym("seq"), sym("ts"), 0n, 0n]
                  ],
                  [sym("sys-void"), sym("futex"), sym("qft"), 128n, sym("seq"), 0n, 0n, 0n]
                ],
                [sym("continue")]
              ]
            ],
            [
              sym("let"),
              [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n]]],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n, -1n],
              [
                sym("if"),
                [sym("!="), sym("can_cancel"), 0n],
                [sym("call-void"), "rt_acr_dio_cancel_job", sym("job")],
                [sym("call-void"), "rt_acr_dio_exec_job", sym("job")]
              ],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("rcnt")], 0n, -1n],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("blk"), 0n], [sym("=="), sym("can_cancel"), 0n]],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("bcnt")], 0n, -1n]
              ],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208n, 1n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n, 1n],
              [sym("call-void"), "rt_acr_wake_from_io", sym("act")],
              [sym("call-void"), "rt_acr_desc_release", sym("act")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_worker_entry",
      [[sym("wid"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_dio_worker_loop", 0n]
    ],
    [
      sym("routine"),
      "rt_acr_dio_fast_worker_entry",
      [[sym("wid"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_acr_dio_worker_loop", 1n]
    ],
    [
      sym("routine"),
      "rt_acr_dio_ensure",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [sym("call-void"), "rt_w2p_enter_multicore"],
      [
        sym("let"),
        [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_init_lock"]]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0n],
            0n
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
        ],
        [
          sym("let"),
          [
            [
              sym("nw"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_dirty_workers"]],
                24n,
                2n,
                1n,
                16n
              ]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_base"]], 0n, sym("nw")],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]],
            0n,
            sym("nw")
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nw")],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_acr_dio_spawn_worker", sym("i"), 0n], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                [sym("ret")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0n, 1n],
          [sym("call-void"), "rt_spin_unlock", sym("lk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_fast_ensure",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0n],
          0n
        ],
        [sym("ret")]
      ],
      [sym("call-void"), "rt_w2p_enter_multicore"],
      [
        sym("let"),
        [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_fast_init_lock"]]],
        [sym("call-void"), "rt_spin_lock", sym("lk")],
        [
          sym("if"),
          [
            sym("!="),
            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0n],
            0n
          ],
          [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
        ],
        [
          sym("let"),
          [
            [
              sym("nw"),
              sym("i64"),
              [
                sym("call"),
                "rt_acr_parse_env_u64",
                [sym("val->i64"), [sym("data"), "acr_d_env_dirty_workers"]],
                24n,
                2n,
                1n,
                16n
              ]
            ],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_base"]],
            0n,
            sym("nw")
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]],
            0n,
            sym("nw")
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("nw")],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_acr_dio_spawn_worker", sym("i"), 1n], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                [sym("ret")]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0n, 1n],
          [sym("call-void"), "rt_spin_unlock", sym("lk")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_submit_and_wait",
      [[sym("act"), sym("i64")], [sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("fast"),
            sym("i64"),
            [
              sym("call"),
              "rt_acr_dio_op_is_fast",
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("fast"), 0n],
          [sym("call-void"), "rt_acr_dio_fast_ensure"],
          [sym("call-void"), "rt_acr_dio_ensure"]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n, sym("act")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n, 0n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 0n],
        [
          sym("let"),
          [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]], [sym("tc"), sym("i64"), 0n]],
          [sym("call-void"), "rt_spin_lock", sym("mlk")],
          [sym("set!"), sym("tc"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]],
          [
            sym("if"),
            [sym("!="), sym("tc"), 0n],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984n]], 0n, sym("job")]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("mlk")]
        ],
        [
          sym("let"),
          [
            [
              sym("qlk"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("fast"), 0n],
                [sym("sym-addr"), "acr_dio_fast_q_lock"],
                [sym("sym-addr"), "acr_dio_q_lock"]
              ]
            ],
            [
              sym("qhd"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("fast"), 0n],
                [sym("sym-addr"), "acr_dio_fast_q_head"],
                [sym("sym-addr"), "acr_dio_q_head"]
              ]
            ],
            [
              sym("qtl"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("fast"), 0n],
                [sym("sym-addr"), "acr_dio_fast_q_tail"],
                [sym("sym-addr"), "acr_dio_q_tail"]
              ]
            ],
            [
              sym("qft"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("fast"), 0n],
                [sym("sym-addr"), "acr_dio_fast_q_futex"],
                [sym("sym-addr"), "acr_dio_q_futex"]
              ]
            ],
            [
              sym("qcnt"),
              sym("i64"),
              [
                sym("if"),
                [sym("!="), sym("fast"), 0n],
                [sym("sym-addr"), "acr_dio_fast_queued"],
                [sym("sym-addr"), "acr_dio_queued"]
              ]
            ]
          ],
          [sym("call-void"), "rt_spin_lock", sym("qlk")],
          [
            sym("let"),
            [[sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n]]],
            [
              sym("if"),
              [sym("=="), sym("tl"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n, sym("job")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n, sym("job")]
              ],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 0n, sym("job")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n, sym("job")]
              ]
            ]
          ],
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), sym("qcnt")],
            0n,
            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0n], 1n]
          ],
          [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0n, 1n],
          [sym("call-void"), "rt_spin_unlock", sym("qlk")],
          [sym("sys-void"), sym("futex"), sym("qft"), 129n, 1n, 0n, 0n, 0n]
        ],
        [
          sym("if"),
          [sym("!="), sym("fast"), 0n],
          [sym("call-void"), "rt_acr_dio_fast_maybe_grow"],
          [sym("call-void"), "rt_acr_dio_maybe_grow"]
        ],
        [
          sym("while"),
          [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("job")], 120n], 1n],
          [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
        ],
        [
          sym("let"),
          [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64n]], [sym("tc"), sym("i64"), 0n]],
          [sym("call-void"), "rt_spin_lock", sym("mlk")],
          [sym("set!"), sym("tc"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32n]],
          [
            sym("if"),
            [sym("!="), sym("tc"), 0n],
            [
              sym("if"),
              [
                sym("=="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984n]], 0n],
                sym("job")
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984n]], 0n, 0n]
            ]
          ],
          [sym("call-void"), "rt_spin_unlock", sym("mlk")]
        ]
      ]
    ]
  ];
}

/** Return Alien-S v2 routines for epoll_wait_fd and the 8 nonblocking dirty-pool FS builtins. */
// local
function xaAcrDioAbiRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_acr_epoll_wait_fd",
      [[sym("fd_i64"), sym("i64")], [sym("events_i64"), sym("i64")], [sym("timeout_ms_i64"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
          [
            sym("tmo"),
            sym("i64"),
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("timeout_ms_i64"), 0n], [sym(">"), sym("timeout_ms_i64"), 60000n]],
              60000n,
              sym("timeout_ms_i64")
            ]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 9n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("fd_i64")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("events_i64")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, sym("tmo")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_read_file",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("rstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [
            sym("if"),
            [sym("=="), sym("pbuf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 1n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("rstack")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, sym("sb")],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 7n],
            [
              sym("let"),
              [[sym("sfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]],
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("close"), sym("sfd")],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 21n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("sfd")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("rstack")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, sym("sb")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
              [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
              [sym("rlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
              [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("rlen"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                [sym("ret"), [sym("data"), "acr_d_dio_empty"]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("let*"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("rlen"), 24n], -8n]],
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
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                    [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                    [sym("ret"), [null]]
                  ]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("rlen"), 0n]],
                [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
              ],
              [sym("call-void"), "rt_acr_dio_memcpy", [sym("+"), sym("oo"), 16n], sym("rbuf"), sym("rlen")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8n, sym("rlen")],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                sym("rlen"),
                [sym("trunc"), sym("i8"), 0n]
              ],
              [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_finish_write_handoff",
      [
        [sym("act"), sym("i64")],
        [sym("job"), sym("i64")],
        [sym("pbuf"), sym("i64")],
        [sym("dbuf"), sym("i64")],
        [sym("dlen"), sym("i64")],
        [sym("mflags"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("sfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
          [sym("soff"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
          [sym("oflags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0n],
            [
              sym("progn"),
              [sym("if"), [sym(">="), sym("sfd"), 0n], [sym("sys-void"), sym("close"), sym("sfd")]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
              [sym("ret")]
            ]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 22n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("sfd")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, [sym("+"), sym("dbuf"), sym("soff")]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, [sym("-"), sym("dlen"), sym("soff")]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, sym("mflags")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, -1n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 96n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n, sym("oflags")],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [
            sym("let"),
            [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]]],
            [sym("if"), [sym("!="), sym("err"), 8n], [sym("ret")]],
            [sym("set!"), sym("sfd"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
            [
              sym("set!"),
              sym("soff"),
              [sym("+"), sym("soff"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_write_file",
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
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2n]],
          [sym("clen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8n]],
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [
            sym("if"),
            [sym("=="), sym("pbuf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let-mv"),
            [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
            [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("co"), 16n], sym("clen"), sym("dstack")],
            [
              sym("if"),
              [sym("=="), sym("dbuf"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 2n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("dbuf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, sym("clen")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, sym("sb")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 7n],
              [
                sym("call-void"),
                "rt_acr_dio_finish_write_handoff",
                sym("act"),
                sym("job"),
                sym("pbuf"),
                sym("dbuf"),
                sym("clen"),
                420n
              ]
            ],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("true")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_append_file",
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
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2n]],
          [sym("clen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8n]],
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [
            sym("if"),
            [sym("=="), sym("pbuf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let-mv"),
            [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
            [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("co"), 16n], sym("clen"), sym("dstack")],
            [
              sym("if"),
              [sym("=="), sym("dbuf"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 3n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("dbuf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, sym("clen")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, sym("sb")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 7n],
              [
                sym("call-void"),
                "rt_acr_dio_finish_write_handoff",
                sym("act"),
                sym("job"),
                sym("pbuf"),
                sym("dbuf"),
                sym("clen"),
                420n
              ]
            ],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("true")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_bytes_write_file",
      [[sym("data_v"), sym("val")], [sym("path"), sym("val")], [sym("mode"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_sb_chk_cap", 4n],
      [
        sym("let"),
        [
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("path")]],
          [sym("wd"), sym("i64"), [sym("val->i64"), sym("data_v")]],
          [sym("wm"), sym("i64"), [sym("val->i64"), sym("mode")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wd"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wm"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("po"), sym("i64"), [sym("-"), sym("wp"), 2n]],
            [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("plen")],
            [
              sym("if"),
              [
                sym("=="),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("po"), 16n]], sym("i")]
                ],
                0n
              ],
              [sym("progn"), [sym("call-void"), "rt_err_nul"], [sym("ret"), [null]]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("let*"),
            [
              [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
              [sym("do_"), sym("i64"), [sym("-"), sym("wd"), 2n]],
              [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("do_")], 8n]],
              [sym("m"), sym("i64"), [sym("and"), [sym("sar"), sym("wm"), 3n], 4095n]],
              [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
              [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
              [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
            ],
            [
              sym("let-mv"),
              [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
              [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
              [
                sym("if"),
                [sym("=="), sym("pbuf"), 0n],
                [sym("progn"), [sym("call-void"), "rt_err_io"], [sym("ret"), [null]]]
              ],
              [
                sym("let-mv"),
                [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
                [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("do_"), 16n], sym("dlen"), sym("dstack")],
                [
                  sym("if"),
                  [sym("=="), sym("dbuf"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [sym("call-void"), "rt_err_io"],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 4n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("dbuf")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, sym("dlen")],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("job")],
                  48n,
                  [sym("or"), sym("m"), [sym("shl"), sym("sb"), 16n]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                [
                  sym("if"),
                  [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 7n],
                  [
                    sym("call-void"),
                    "rt_acr_dio_finish_write_handoff",
                    sym("act"),
                    sym("job"),
                    sym("pbuf"),
                    sym("dbuf"),
                    sym("dlen"),
                    [sym("or"), sym("m"), 65536n]
                  ]
                ],
                [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                [
                  sym("if"),
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n], 0n],
                  [sym("progn"), [sym("call-void"), "rt_err_io"], [sym("ret"), [null]]]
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
      "rt_acr_io_sys_stat",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [
            sym("if"),
            [sym("=="), sym("pbuf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 5n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]],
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
                [sym("mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
                [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]],
                [sym("mtime"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n]],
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
                [sym("mt_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("mtime")]],
                [sym("l3"), sym("val"), [sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                [sym("sz_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("fsize")]]
              ],
              [sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_mkdir",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [sym("if"), [sym("=="), sym("pbuf"), 0n], [sym("ret"), [null]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 6n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]],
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_rename",
      [[sym("src"), sym("val")], [sym("dst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("src")],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("dst")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("src")], 2n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
          [sym("do_"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 2n]],
          [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("do_")], 8n]],
          [sym("sstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("sbuf"), sym("i64")], [sym("scap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("so"), 16n], sym("slen"), sym("sstack")],
          [sym("if"), [sym("=="), sym("sbuf"), 0n], [sym("ret"), [null]]],
          [
            sym("let-mv"),
            [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
            [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("do_"), 16n], sym("dlen"), sym("dstack")],
            [
              sym("if"),
              [sym("=="), sym("dbuf"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")],
                [sym("ret"), [null]]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 7n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("sbuf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("dbuf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")],
            [
              sym("ret"),
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n], 0n],
                [sym("true")],
                [null]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_unlink",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 4n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [sym("if"), [sym("=="), sym("pbuf"), 0n], [sym("ret"), [null]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 8n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("ret"),
            [
              sym("if"),
              [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n], 0n],
              [sym("true")],
              [null]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_lstat",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [
            sym("if"),
            [sym("=="), sym("pbuf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 10n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]],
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
                [sym("mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
                [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]],
                [sym("mtime"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n]],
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
                [sym("mt_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("mtime")]],
                [sym("l3"), sym("val"), [sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                [sym("sz_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("fsize")]]
              ],
              [sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_readlink",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("ostack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [sym("if"), [sym("=="), sym("pbuf"), 0n], [sym("ret"), [null]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 11n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("ostack")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("rc"), 0n], [sym(">="), sym("rc"), 4096n]],
              [sym("ret"), [null]]
            ],
            [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("ostack"), sym("rc")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_getcwd",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("ostack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 12n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("ostack")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
        [
          sym("let"),
          [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("rc"), 2n],
              [
                sym("!="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ostack")], 0n]],
                47n
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("ostack"), [sym("-"), sym("rc"), 1n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_readdir",
      [[sym("path"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2n]],
          [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]],
          [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("ostack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16n], sym("plen"), sym("pstack")],
          [sym("if"), [sym("=="), sym("pbuf"), 0n], [sym("ret"), [null]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 13n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("pbuf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("ostack")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("let"),
            [
              [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]],
              [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
              [sym("rused"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
              [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("err"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("acc"), sym("val"), [null]], [sym("off"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("off"), sym("rused")],
                [
                  sym("let"),
                  [[sym("nlen"), sym("i64"), 0n], [sym("np"), sym("i64"), [sym("+"), sym("rbuf"), sym("off")]]],
                  [
                    sym("while"),
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("np")], sym("nlen")]],
                      0n
                    ],
                    [sym("set!"), sym("nlen"), [sym("+"), sym("nlen"), 1n]]
                  ],
                  [
                    sym("let"),
                    [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("np"), sym("nlen")]]],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), [sym("+"), sym("off"), sym("nlen")], 1n]]
                ]
              ],
              [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
              [sym("ret"), sym("acc")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_dio_finish_read_line",
      [[sym("job"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]],
          [sym("buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]],
          [sym("got"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("err"), 5n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("err"), 3n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_rl_toolarge"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("err"), 2n],
          [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), sym("err"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("got"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym(">"), sym("n"), 0n], [sym("=="), [sym("tc-load"), sym("sandbox")], 2n]],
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
                [sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                [sym("call-void"), "rt_sandbox_mem_err"],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("s"),
              sym("val"),
              [
                sym("if"),
                [sym("=="), sym("n"), 0n],
                [sym("data"), "acr_d_dio_empty"],
                [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]
              ]
            ]
          ],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
          [sym("ret"), sym("s")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_read_line",
      null,
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 1n],
      [
        sym("if"),
        [
          sym("!="),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_rl_stdin_poison"]], 0n],
          0n
        ],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_rl_toolarge"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("sb_rem"), sym("i64"), [sym("call"), "rt_acr_dio_sb_rem"]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 14n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("sb_rem")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, 0n],
        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
        [sym("ret"), [sym("call"), "rt_acr_dio_finish_read_line", sym("job")]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_sys_exec",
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
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("stdin_str")], 2n]],
          [sym("sin_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
          [sym("sb_rem"), sym("i64"), [sym("call"), "rt_acr_dio_sb_rem"]],
          [sym("avstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("instack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("av_buf"), sym("i64")], [sym("av_cap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_argv", sym("argv"), sym("avstack")],
          [
            sym("if"),
            [sym("=="), sym("av_buf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let-mv"),
            [[sym("in_buf"), sym("i64")], [sym("in_cap"), sym("i64")]],
            [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("so"), 16n], sym("sin_len"), sym("instack")],
            [
              sym("if"),
              [sym("=="), sym("in_buf"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 15n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("av_buf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("in_buf")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, sym("sin_len")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, sym("sb_rem")],
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("in_buf"), sym("in_cap")],
            [sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
            [
              sym("let"),
              [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]]],
              [
                sym("if"),
                [sym("=="), sym("err"), 2n],
                [sym("progn"), [sym("call-void"), "rt_w1s_fatal_sb_mem"], [sym("ret"), [null]]]
              ],
              [
                sym("if"),
                [sym("!="), sym("err"), 0n],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [
                  [sym("code"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
                  [sym("out_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
                  [sym("out_used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]],
                  [sym("out_cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n]],
                  [sym("err_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 96n]],
                  [sym("err_used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 104n]],
                  [sym("err_cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 112n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("u>"), sym("out_used"), 536870880n], [sym("u>"), sym("err_used"), 536870880n]],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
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
                      [sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("out_used"), sym("err_used")], 256n]],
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
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
                        [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                        [sym("ret"), [null]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("out_s"),
                      sym("val"),
                      [
                        sym("if"),
                        [sym("=="), sym("out_used"), 0n],
                        [sym("data"), "acr_d_dio_empty"],
                        [sym("call"), "rt_w1s_str_from_buf", sym("out_buf"), sym("out_used")]
                      ]
                    ]
                  ],
                  [sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                  [
                    sym("let"),
                    [
                      [
                        sym("err_s"),
                        sym("val"),
                        [
                          sym("if"),
                          [sym("=="), sym("err_used"), 0n],
                          [sym("data"), "acr_d_dio_empty"],
                          [sym("call"), "rt_w1s_str_from_buf", sym("err_buf"), sym("err_used")]
                        ]
                      ]
                    ],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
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
    ],
    [
      sym("routine"),
      "rt_acr_io_proc_spawn",
      [[sym("argv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 16n],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
          [sym("avstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]],
          [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
        ],
        [
          sym("let-mv"),
          [[sym("av_buf"), sym("i64")], [sym("av_cap"), sym("i64")]],
          [sym("call"), "rt_acr_dio_detach_argv", sym("argv"), sym("avstack")],
          [
            sym("if"),
            [sym("=="), sym("av_buf"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 16n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("av_buf")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
          [
            sym("let"),
            [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]]],
            [
              sym("if"),
              [sym("=="), sym("err"), 4n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_full"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("err"), 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [
              sym("ret"),
              [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n], 3n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_proc_write",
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
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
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
              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
              [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
            ],
            [
              sym("if"),
              [sym("=="), sym("dw"), 7n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 17n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("hi")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, -1n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                [
                  sym("let"),
                  [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("err"), 5n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("err"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                  ],
                  [sym("ret"), [sym("true")]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("dw"), 7n], 2n],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ],
            [
              sym("let*"),
              [
                [sym("so"), sym("i64"), [sym("-"), sym("dw"), 2n]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8n]],
                [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096n]]]
              ],
              [
                sym("let-mv"),
                [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
                [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("so"), 16n], sym("slen"), sym("dstack")],
                [
                  sym("if"),
                  [sym("=="), sym("dbuf"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 17n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("hi")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("dbuf")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, sym("slen")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                [
                  sym("let"),
                  [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("err"), 5n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("err"), 0n],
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
      "rt_acr_io_proc_read_line",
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
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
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
              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
              [sym("sb_rem"), sym("i64"), [sym("call"), "rt_acr_dio_sb_rem"]],
              [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 18n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("hi")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("sb_rem")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80n, 0n],
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
            [sym("ret"), [sym("call"), "rt_acr_dio_finish_read_line", sym("job")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_proc_wait",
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
            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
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
              [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
              [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 19n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("hi")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
            [
              sym("let"),
              [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]]],
              [
                sym("if"),
                [sym("=="), sym("err"), 5n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("err"), 0n],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
              ],
              [
                sym("ret"),
                [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n], 3n]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_io_shm_ring_call",
      [[sym("h"), sym("val")], [sym("req"), sym("val")], [sym("timeout_ms"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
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
            [sym("wst"), sym("i64"), [sym("call"), "rt_w1s_shm_call_wait", sym("idx"), 256n, -1n]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("wst"), 0n], [sym(">="), sym("dl"), 0n]],
            [
              sym("let"),
              [[sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16n, 20n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24n, sym("idx")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, sym("dl")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 0n],
              [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
              [sym("set!"), sym("wst"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]]
            ]
          ],
          [
            sym("tailcall"),
            "rt_w1s_shm_call_finish",
            [sym("sar"), [sym("val->i64"), sym("h")], 3n],
            sym("idx"),
            sym("wst")
          ]
        ]
      ]
    ]
  ];
}

/** Return the complete list of trusted Alien-S v2 forms for the ACR dirty I/O module. */
export function xaAcrDioForms(): unknown {
  return xaAcrDioConcat([xaAcrDioDataForms(), xaAcrDioPoolRoutines(), xaAcrDioAbiRoutines()]);
}

/** Return the exact signature allowlist matching every (routine ...) in xa-acr-dio-forms. */
export function xaAcrDioExpectedSigs(): unknown {
  return [
    ["rt_acr_dio_memcpy", ["i64", "i64", "i64"], null],
    ["rt_acr_dio_detach_cstr", ["i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_dio_detach_bytes", ["i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_dio_free_buf", ["i64", "i64"], null],
    ["rt_acr_dio_read_stream", ["i64", "i64"], ["i64", "i64", "i64", "i64"]],
    ["rt_acr_dio_read_stream_slow", ["i64", "i64", "i64"], ["i64", "i64", "i64", "i64"]],
    ["rt_acr_dio_stat_at", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_dio_stat_fd", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_stat_path", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_sb_rem", null, ["i64"]],
    ["rt_acr_dio_detach_argv", ["val", "i64"], ["i64", "i64"]],
    ["rt_acr_dio_grow_buf", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_dio_wait_fd", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_dio_rl_lookahead", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_stdin_mode", null, ["i64"]],
    ["rt_acr_dio_stdin_read1", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_rl_poison", ["i64"], null],
    ["rt_acr_dio_fd_read_line", ["i64", "i64", "i64", "i64"], null],
    ["rt_acr_dio_exec_readdir", ["i64", "i64", "i64"], null],
    ["rt_acr_dio_exec_fail_job", ["i64", "i64", "i64", "i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_dio_exec_sys_exec", ["i64"], null],
    ["rt_acr_dio_publish_child", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_cancelled", ["i64"], ["i64"]],
    ["rt_acr_dio_unpublish_child", ["i64"], null],
    ["rt_acr_dio_reap_child", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_dio_write_nonblock", ["i64", "i64", "i64"], ["i64", "i64"]],
    ["rt_acr_dio_write_all", ["i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_dio_cancel_proc", ["i64", "i64"], null],
    ["rt_acr_dio_exec_proc_spawn", ["i64"], null],
    ["rt_acr_dio_exec_proc_write", ["i64"], null],
    ["rt_acr_dio_exec_proc_read_line", ["i64"], null],
    ["rt_acr_dio_exec_proc_wait", ["i64"], null],
    ["rt_acr_dio_exec_write_slow", ["i64"], null],
    ["rt_acr_dio_exec_job", ["i64"], null],
    ["rt_acr_dio_op_is_fast", ["i64"], ["i64"]],
    ["rt_acr_dio_spawn_worker", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_maybe_grow", null, null],
    ["rt_acr_dio_fast_maybe_grow", null, null],
    ["rt_acr_dio_job_blocking", ["i64"], ["i64"]],
    ["rt_acr_dio_cancel_job", ["i64"], null],
    ["rt_acr_dio_worker_loop", ["i64"], null],
    ["rt_acr_dio_worker_entry", ["i64"], null],
    ["rt_acr_dio_fast_worker_entry", ["i64"], null],
    ["rt_acr_dio_ensure", null, null],
    ["rt_acr_dio_fast_ensure", null, null],
    ["rt_acr_dio_submit_and_wait", ["i64", "i64"], null],
    ["rt_acr_epoll_wait_fd", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_io_read_file", ["val"], ["val"]],
    ["rt_acr_dio_finish_write_handoff", ["i64", "i64", "i64", "i64", "i64", "i64"], null],
    ["rt_acr_io_write_file", ["val", "val"], ["val"]],
    ["rt_acr_io_append_file", ["val", "val"], ["val"]],
    ["rt_acr_io_bytes_write_file", ["val", "val", "val"], ["val"]],
    ["rt_acr_io_sys_stat", ["val"], ["val"]],
    ["rt_acr_io_sys_mkdir", ["val"], ["val"]],
    ["rt_acr_io_sys_rename", ["val", "val"], ["val"]],
    ["rt_acr_io_sys_unlink", ["val"], ["val"]],
    ["rt_acr_io_sys_lstat", ["val"], ["val"]],
    ["rt_acr_io_sys_readlink", ["val"], ["val"]],
    ["rt_acr_io_sys_getcwd", null, ["val"]],
    ["rt_acr_io_sys_readdir", ["val"], ["val"]],
    ["rt_acr_dio_finish_read_line", ["i64"], ["val"]],
    ["rt_acr_io_read_line", null, ["val"]],
    ["rt_acr_io_sys_exec", ["val", "val"], ["val"]],
    ["rt_acr_io_proc_spawn", ["val"], ["val"]],
    ["rt_acr_io_proc_write", ["val", "val"], ["val"]],
    ["rt_acr_io_proc_read_line", ["val"], ["val"]],
    ["rt_acr_io_proc_wait", ["val"], ["val"]],
    ["rt_acr_io_shm_ring_call", ["val", "val", "val"], ["val"]]
  ];
}

/** Extend fn-lbl-map with first-class ACR dirty I/O builtin closure mappings. */
export function xaAcrDioBcloFnLbls(fnLblMap: unknown): unknown {
  const __th_1 = fnLblMap;
  const __th_2 = xaSbPut("__acr_b_read_file", ["rt_acr_io_read_file", "rt_acr_clo_io_read_file", 1n], __th_1);
  const __th_3 = xaSbPut("__acr_b_write_file", ["rt_acr_io_write_file", "rt_acr_clo_io_write_file", 2n], __th_2);
  const __th_4 = xaSbPut("__acr_b_append_file", ["rt_acr_io_append_file", "rt_acr_clo_io_append_file", 2n], __th_3);
  const __th_5 = xaSbPut(
    "__acr_b_bytes_write_file",
    ["rt_acr_io_bytes_write_file", "rt_acr_clo_io_bytes_write_file", 3n],
    __th_4
  );
  const __th_6 = xaSbPut("__acr_b_sys_stat", ["rt_acr_io_sys_stat", "rt_acr_clo_io_sys_stat", 1n], __th_5);
  const __th_7 = xaSbPut("__acr_b_sys_mkdir", ["rt_acr_io_sys_mkdir", "rt_acr_clo_io_sys_mkdir", 1n], __th_6);
  const __th_8 = xaSbPut("__acr_b_sys_rename", ["rt_acr_io_sys_rename", "rt_acr_clo_io_sys_rename", 2n], __th_7);
  const __th_9 = xaSbPut("__acr_b_sys_unlink", ["rt_acr_io_sys_unlink", "rt_acr_clo_io_sys_unlink", 1n], __th_8);
  const __th_10 = xaSbPut("__acr_b_read_line", ["rt_acr_io_read_line", "rt_acr_clo_io_read_line", 0n], __th_9);
  const __th_11 = xaSbPut("__acr_b_sys_exec", ["rt_acr_io_sys_exec", "rt_acr_clo_io_sys_exec", 2n], __th_10);
  const __th_12 = xaSbPut("__acr_b_proc_spawn", ["rt_acr_io_proc_spawn", "rt_acr_clo_io_proc_spawn", 1n], __th_11);
  const __th_13 = xaSbPut("__acr_b_proc_write", ["rt_acr_io_proc_write", "rt_acr_clo_io_proc_write", 2n], __th_12);
  const __th_14 = xaSbPut(
    "__acr_b_proc_read_line",
    ["rt_acr_io_proc_read_line", "rt_acr_clo_io_proc_read_line", 1n],
    __th_13
  );
  const __th_15 = xaSbPut("__acr_b_proc_wait", ["rt_acr_io_proc_wait", "rt_acr_clo_io_proc_wait", 1n], __th_14);
  const __th_16 = xaSbPut("__acr_b_sys_lstat", ["rt_acr_io_sys_lstat", "rt_acr_clo_io_sys_lstat", 1n], __th_15);
  const __th_17 = xaSbPut(
    "__acr_b_sys_readlink",
    ["rt_acr_io_sys_readlink", "rt_acr_clo_io_sys_readlink", 1n],
    __th_16
  );
  const __th_18 = xaSbPut("__acr_b_sys_getcwd", ["rt_acr_io_sys_getcwd", "rt_acr_clo_io_sys_getcwd", 0n], __th_17);
  const __th_19 = xaSbPut("__acr_b_sys_readdir", ["rt_acr_io_sys_readdir", "rt_acr_clo_io_sys_readdir", 1n], __th_18);
  return xaSbPut(
    "__acr_b_shm_ring_call",
    ["rt_acr_io_shm_ring_call", "rt_acr_clo_io_shm_ring_call", 3n],
    __th_19
  );
}

/** Construct the combined ACR runtime + dirty I/O manifest for compilation & verification. */
export function xaAcrDioCombinedManifest(): unknown {
  return xaAcrMkManifest(
    "xa_acr_runtime_dio",
    xaAppendFast(xaAcrRtForms(), xaAcrDioForms()),
    xaAppendFast(xaAcrRtExpectedSigs(), xaAcrDioExpectedSigs()),
    null,
    xaAppendFast(xaAcrRtAsmIr(), xaAcrDioAsmIr()),
    xaAppendFast(xaAcrRtAsmRoots(), xaAcrDioAsmRoots()),
    xaAppendFast(xaAcrRtDataIr(), xaAcrDioDataIr()),
    xaAppendFast(xaAcrRtDataLabels(), xaAcrDioDataLabels()),
    xaAppendFast(xaAcrRtRelocTargets(), xaAcrDioRelocTargets())
  );
}

/** Verify combined ACR runtime + dirty I/O manifest validation, ASM roots, and AIR verification. */
export function xaAcrSelftestDirtyIo(): unknown {
  const man = xaAcrDioCombinedManifest();
  const vr = xaAcrValidateManifest(man);
  if ((!al_truthy(xaAcrOkP(vr)))) {
    throw new Error(("acr-dio-selftest: manifest validation failed: " + tail(vr)));
  } else {
    const vv = tail(vr);
    const optData = nth(0n, vv);
    const optRforms = nth(1n, vv);
    const optSigs = nth(2n, vv);
    const stockRaw = xaAirRtFullRawAndLblMap();
    const mergedSigs = (() => {
      const __th_1 = xaAcrMergeMap(optSigs, nth(2n, stockRaw));
      const __th_2 = xaSbPut("rt_acr_reactor_ensure", null, __th_1);
      const __th_3 = xaSbPut("rt_acr_node_send_remote", ["val"], __th_2);
      const __th_4 = xaSbPut("rt_acr_node_send_mon_req", ["i64"], __th_3);
      const __th_5 = xaSbPut("rt_acr_node_send_down_async", null, __th_4);
      return xaSbPut("rt_acr_node_send_demon_async", null, __th_5);
    })();
    const optFns0 = xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs);
    const optFns = xaAirLFixEffectsOpts(optFns0, true);
    const _asmOk = xaAcrCheckAsmCalls(optFns, xaAcrManAsmRoots(man));
    const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
    const ver = xaAirVerifyModOpts(optLmod, true);
    if ((nth(0n, ver) === null)) {
      throw new Error(("acr-dio-selftest: AIR verify failed: " + xaBeX64JoinErrs(nth(1n, ver))));
    } else {
      return ("acr-dio-selftest ok (" + al_str(xaListLen(optFns)) + " routines, " + al_str(xaListLen(xaAcrManAsmRoots(man))) + " asm roots, " + al_str(xaListLen(xaAcrManDataLabels(man))) + " data labels, AIR verified)");
    }
  }
}

