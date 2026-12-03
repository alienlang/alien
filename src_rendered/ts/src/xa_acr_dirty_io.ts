// [Alien pure view (ts) | 16 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
        quadData(0n)
      );
      const __th_2 = xaRtDataBclo("rt_acr_clo_io_read_file", "rt_acr_io_read_file", 1n, __th_1);
      const __th_3 = xaRtDataBclo("rt_acr_clo_io_write_file", "rt_acr_io_write_file", 2n, __th_2);
      const __th_4 = xaRtDataBclo("rt_acr_clo_io_append_file", "rt_acr_io_append_file", 2n, __th_3);
      const __th_5 = xaRtDataBclo("rt_acr_clo_io_bytes_write_file", "rt_acr_io_bytes_write_file", 3n, __th_4);
      const __th_6 = xaRtDataBclo("rt_acr_clo_io_sys_stat", "rt_acr_io_sys_stat", 1n, __th_5);
      const __th_7 = xaRtDataBclo("rt_acr_clo_io_sys_mkdir", "rt_acr_io_sys_mkdir", 1n, __th_6);
      const __th_8 = xaRtDataBclo("rt_acr_clo_io_sys_rename", "rt_acr_io_sys_rename", 2n, __th_7);
      return xaRtDataBclo("rt_acr_clo_io_sys_unlink", "rt_acr_io_sys_unlink", 1n, __th_8);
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
    "rt_acr_clo_io_read_file",
    "rt_acr_clo_io_write_file",
    "rt_acr_clo_io_append_file",
    "rt_acr_clo_io_bytes_write_file",
    "rt_acr_clo_io_sys_stat",
    "rt_acr_clo_io_sys_mkdir",
    "rt_acr_clo_io_sys_rename",
    "rt_acr_clo_io_sys_unlink"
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
    "rt_acr_io_sys_unlink"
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
    [sym("data"), "acr_d_msg_dio_init_err", "string", "ACR dirty I/O pool initialization error\n"]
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
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), sym("dst")],
            sym("i"),
            [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("i")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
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
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("cap"), sym("i64"), 4096n],
          [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("cap"), 3n, 34n, -1n, 0n]],
          [sym("off"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
          [sym("ret"), 0n, 0n, 0n, 1n]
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
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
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
                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                    [sym("ret"), 0n, 0n, 0n, 1n]
                  ]
                ],
                [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                [sym("set!"), sym("buf"), sym("nbuf")],
                [sym("set!"), sym("cap"), sym("ncap")]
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
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                [sym("ret"), 0n, 0n, 0n, 1n]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
          ]
        ],
        [sym("ret"), sym("buf"), sym("off"), sym("cap"), 0n]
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
                [sym("or"), 524288n, [sym("if"), [sym("=="), sym("sb"), 2n], sym("nofollow"), 0n]]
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
                    [sym("=="), sym("sb"), 2n],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                      [sym("ret")]
                    ]
                  ],
                  [
                    sym("let-mv"),
                    [[sym("b"), sym("i64")], [sym("n"), sym("i64")], [sym("c"), sym("i64")], [sym("e"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_read_stream", sym("fd")],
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
                    [sym("call"), "rt_acr_dio_read_stream", sym("fd")],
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
              [sym("base_fl"), sym("i64"), [sym("if"), [sym("=="), sym("op"), 2n], 524865n, 525377n]],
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
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n], [sym("ret")]]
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
              sym("let"),
              [[sym("wrc"), sym("i64"), [sym("call"), "rt_w1s_write_all_chk", sym("fd"), sym("arg1"), sym("arg2")]]],
              [sym("sys-void"), sym("close"), sym("fd")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("job")],
                88n,
                [sym("if"), [sym("<"), sym("wrc"), 0n], 1n, 0n]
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
                [sym("or"), 524865n, [sym("if"), [sym("=="), sym("sb"), 2n], sym("nofollow"), 0n]]
              ],
              [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100n, sym("arg0"), sym("oflags"), sym("m")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("fd"), 0n],
              [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n], [sym("ret")]]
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
              sym("let"),
              [[sym("off"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("off"), sym("arg2")],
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
                        [sym("+"), sym("arg1"), sym("off")],
                        [sym("-"), sym("arg2"), sym("off")]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                  [
                    sym("if"),
                    [sym("<="), sym("rc"), 0n],
                    [
                      sym("progn"),
                      [sym("sys-void"), sym("close"), sym("fd")],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n, 1n],
                      [sym("ret")]
                    ]
                  ],
                  [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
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
      sym("routine"),
      "rt_acr_dio_worker_entry",
      [[sym("wid"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("qlk"), sym("i64"), [sym("sym-addr"), "acr_dio_q_lock"]],
          [sym("qhd"), sym("i64"), [sym("sym-addr"), "acr_dio_q_head"]],
          [sym("qtl"), sym("i64"), [sym("sym-addr"), "acr_dio_q_tail"]],
          [sym("qft"), sym("i64"), [sym("sym-addr"), "acr_dio_q_futex"]]
        ],
        [
          sym("while"),
          [sym("=="), 1n, 1n],
          [
            sym("let"),
            [[sym("job"), sym("i64"), 0n], [sym("seq"), sym("i64"), 0n]],
            [sym("call-void"), "rt_spin_lock", sym("qlk")],
            [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n]],
            [
              sym("if"),
              [sym("!="), sym("job"), 0n],
              [
                sym("let"),
                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0n, sym("nxt")],
                [
                  sym("if"),
                  [sym("=="), sym("nxt"), 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0n, 0n]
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
                [sym("sys-void"), sym("futex"), sym("qft"), 128n, sym("seq"), 0n, 0n, 0n],
                [sym("continue")]
              ]
            ],
            [
              sym("let"),
              [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n]]],
              [sym("call-void"), "rt_acr_dio_exec_job", sym("job")],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("act")],
                200n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]
              ],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("act")],
                208n,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]
              ],
              [sym("call-void"), "rt_acr_wake_from_io", sym("act")]
            ]
          ]
        ]
      ]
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
              sym("let"),
              [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 524288n, 3n, 34n, -1n, 0n]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("stk"), 0n], [sym("u>"), sym("stk"), -4096n]],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                  [sym("ret")]
                ]
              ],
              [
                sym("if"),
                [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096n, 0n], 0n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                  [sym("call-void"), "rt_spin_unlock", sym("lk")],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                  [sym("ret")]
                ]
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
                  [
                    sym("progn"),
                    [sym("sys-void"), sym("munmap"), sym("stk"), 524288n],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                    [sym("ret")]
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
                        "rt_clone_thread",
                        [sym("sym-addr"), "rt_acr_dio_worker_entry"],
                        sym("i"),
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
                      [sym("call-void"), "rt_spin_unlock", sym("lk")],
                      [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                      [sym("ret")]
                    ]
                  ]
                ]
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
      "rt_acr_dio_submit_and_wait",
      [[sym("act"), sym("i64")], [sym("job"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_acr_dio_ensure"],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0n, 0n],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 8n, sym("act")],
      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216n, 0n],
      [
        sym("let"),
        [
          [sym("qlk"), sym("i64"), [sym("sym-addr"), "acr_dio_q_lock"]],
          [sym("qhd"), sym("i64"), [sym("sym-addr"), "acr_dio_q_head"]],
          [sym("qtl"), sym("i64"), [sym("sym-addr"), "acr_dio_q_tail"]],
          [sym("qft"), sym("i64"), [sym("sym-addr"), "acr_dio_q_futex"]]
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
        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0n, 1n],
        [sym("call-void"), "rt_spin_unlock", sym("qlk")],
        [sym("sys-void"), sym("futex"), sym("qft"), 129n, 1n, 0n, 0n, 0n]
      ],
      [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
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
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40n, 0n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48n, sym("sb")],
          [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
          [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
          [
            sym("let"),
            [
              [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88n]],
              [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56n]],
              [sym("rlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64n]],
              [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("err"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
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
                [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("rlen")]],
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
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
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
            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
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
                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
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
    ["rt_acr_dio_read_stream", ["i64"], ["i64", "i64", "i64", "i64"]],
    ["rt_acr_dio_stat_at", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
    ["rt_acr_dio_stat_fd", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_stat_path", ["i64", "i64"], ["i64"]],
    ["rt_acr_dio_exec_job", ["i64"], null],
    ["rt_acr_dio_worker_entry", ["i64"], null],
    ["rt_acr_dio_ensure", null, null],
    ["rt_acr_dio_submit_and_wait", ["i64", "i64"], null],
    ["rt_acr_epoll_wait_fd", ["i64", "i64", "i64"], ["i64"]],
    ["rt_acr_io_read_file", ["val"], ["val"]],
    ["rt_acr_io_write_file", ["val", "val"], ["val"]],
    ["rt_acr_io_append_file", ["val", "val"], ["val"]],
    ["rt_acr_io_bytes_write_file", ["val", "val", "val"], ["val"]],
    ["rt_acr_io_sys_stat", ["val"], ["val"]],
    ["rt_acr_io_sys_mkdir", ["val"], ["val"]],
    ["rt_acr_io_sys_rename", ["val", "val"], ["val"]],
    ["rt_acr_io_sys_unlink", ["val"], ["val"]]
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
  return xaSbPut("__acr_b_sys_unlink", ["rt_acr_io_sys_unlink", "rt_acr_clo_io_sys_unlink", 1n], __th_8);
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
    const mergedSigs = xaAcrMergeMap(optSigs, nth(2n, stockRaw));
    const optFns0 = xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs);
    const optFns = xaAirLFixEffectsOpts(optFns0, true);
    const _asmOk = xaAcrCheckAsmCalls(optFns, xaAcrManAsmRoots(man));
    const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
    const ver = xaAirVerifyModOpts(optLmod, true);
    if ((nth(0n, ver) === null)) {
      throw new Error(("acr-dio-selftest: AIR verify failed: " + xaBeX64JoinErrs(nth(1n, ver))));
    } else {
      return ("acr-dio-selftest ok (" + String(xaListLen(optFns)) + " routines, " + String(xaListLen(xaAcrManAsmRoots(man))) + " asm roots, " + String(xaListLen(xaAcrManDataLabels(man))) + " data labels, AIR verified)");
    }
  }
}

