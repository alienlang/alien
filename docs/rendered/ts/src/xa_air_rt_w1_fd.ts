// [Alien pure view (ts) | 15 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Returns static data forms for fd I/O error messages. */
export function xaAirRtW1fData(): unknown {
  return [[sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"]];
}

/**
 * Translate portable Alien open-flags bitmask to Linux kernel flags, always OR-ing O_CLOEXEC.
 * Portable: 0=RDONLY 1=WRONLY 2=RDWR 4=CREAT 8=EXCL 16=TRUNC 32=APPEND 64=NOFOLLOW.
 */
export function xaAirRtW1fOpenFlagsRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1f_flags",
    [[sym("af"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [[sym("mode"), sym("i64"), [sym("and"), sym("af"), 3n]], [sym("kf"), sym("i64"), sym("mode")]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("af"), 4n], 0n],
        [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 64n]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("af"), 8n], 0n],
        [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 128n]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("af"), 16n], 0n],
        [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 512n]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("af"), 32n], 0n],
        [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 1024n]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("af"), 64n], 0n],
        [
          sym("set!"),
          sym("kf"),
          [sym("or"), sym("kf"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 131072n, 32768n]]
        ]
      ],
      [
        sym("ret"),
        [sym("or"), sym("kf"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 524288n, 524288n]]
      ]
    ]
  ];
}

/** Returns the fd-open builtin routine: opens a file by path with portable flags, returns fd or -errno. */
export function xaAirRtW1fFdOpenRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_open",
    [[sym("path"), sym("val")], [sym("flags"), sym("val")], [sym("mode"), sym("val")]],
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
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("flags")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("mode")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
    [
      sym("let*"),
      [
        [sym("af"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("flags")], 3n]],
        [sym("am"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("mode")], 3n]],
        [sym("kf"), sym("i64"), [sym("call"), "rt_w1f_flags", sym("af")]],
        [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]],
        [sym("rc"), sym("i64"), -4n]
      ],
      [
        sym("while"),
        [sym("=="), sym("rc"), -4n],
        [sym("set!"), sym("rc"), [sym("sys"), sym("openat"), -100n, sym("cpath"), sym("kf"), sym("am")]]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
    ]
  ];
}

/** Returns fd-close routine: closes an open fd, returns 0 or -errno. */
export function xaAirRtW1fFdCloseRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_close",
    [[sym("fd_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let"),
      [[sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]]],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("let"),
        [[sym("rc"), sym("i64"), [sym("sys"), sym("close"), sym("fd")]]],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
      ]
    ]
  ];
}

/** Returns fd-size routine: fstat on open fd to get st_size, returns size or -errno. */
export function xaAirRtW1fFdSizeRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_size",
    [[sym("fd_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let"),
      [[sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]]],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("let*"),
        [
          [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
          [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]]
        ],
        [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]],
        [
          sym("let"),
          [[sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8n]]],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("fsize"), 3n]]]
        ]
      ]
    ]
  ];
}

/** Returns fd-pread routine: positional read of up to len bytes, returns string. */
export function xaAirRtW1fFdPreadRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_pread",
    [[sym("fd_v"), sym("val")], [sym("len_v"), sym("val")], [sym("off_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3n]],
        [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("off"), 0n], [sym("u>"), sym("fd"), 2147483647n]],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("<"), sym("rlen"), 0n],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [sym("if"), [sym("=="), sym("rlen"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("if"),
        [sym("u>"), sym("rlen"), 67108864n],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]],
          [sym("buf"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
          [sym("done"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("done"), sym("rlen")],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sys"),
                  sym("pread64"),
                  sym("fd"),
                  [sym("+"), sym("buf"), sym("done")],
                  [sym("-"), sym("rlen"), sym("done")],
                  [sym("+"), sym("off"), sym("done")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("<"), sym("rc"), 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
            [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
          ]
        ],
        [
          sym("let"),
          [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8n, sym("done")],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
            sym("done"),
            [sym("trunc"), sym("i8"), 0n]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ]
  ];
}

/** Returns fd-pwrite routine: positional write of string data, returns bytes written or -errno. */
export function xaAirRtW1fFdPwriteRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_pwrite",
    [[sym("fd_v"), sym("val")], [sym("data_v"), sym("val")], [sym("off_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("data_v")], 7n], 2n],
      [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
    ],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
        [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_v")], 2n]],
        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8n]],
        [sym("buf"), sym("i64"), [sym("+"), sym("co"), 16n]],
        [sym("done"), sym("i64"), 0n]
      ],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("while"),
        [sym("<"), sym("done"), sym("slen")],
        [
          sym("let"),
          [
            [
              sym("rc"),
              sym("i64"),
              [
                sym("sys"),
                sym("pwrite64"),
                sym("fd"),
                [sym("+"), sym("buf"), sym("done")],
                [sym("-"), sym("slen"), sym("done")],
                [sym("+"), sym("off"), sym("done")]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
          [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]],
          [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
          [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
        ]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3n]]]
    ]
  ];
}

/** Returns fd-write-append routine: appends data via write(2) on O_APPEND fd, returns bytes or -errno. */
export function xaAirRtW1fFdWriteAppendRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_write_append",
    [[sym("fd_v"), sym("val")], [sym("data_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("data_v")], 7n], 2n],
      [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
    ],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_v")], 2n]],
        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8n]],
        [sym("buf"), sym("i64"), [sym("+"), sym("co"), 16n]],
        [sym("done"), sym("i64"), 0n]
      ],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("while"),
        [sym("<"), sym("done"), sym("slen")],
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
                [sym("+"), sym("buf"), sym("done")],
                [sym("-"), sym("slen"), sym("done")]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
          [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]],
          [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
          [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
        ]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3n]]]
    ]
  ];
}

/** Returns fd-pread-u8 routine: positional read into a fresh u8-vec. */
export function xaAirRtW1fFdPreadU8Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_pread_u8",
    [[sym("fd_v"), sym("val")], [sym("len_v"), sym("val")], [sym("off_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3n]],
        [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<"), sym("off"), 0n],
          [sym("<"), sym("rlen"), 0n],
          [sym("u>"), sym("fd"), 2147483647n]
        ],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("=="), sym("rlen"), 0n],
        [sym("ret"), [sym("call"), "rt_b_u8_vec_make", [sym("fix-word"), 0n], [sym("fix-word"), 0n]]]
      ],
      [
        sym("if"),
        [sym("u>"), sym("rlen"), 67108864n],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [
            sym("u8v"),
            sym("val"),
            [
              sym("call"),
              "rt_b_u8_vec_make",
              [sym("fix-word"), [sym("shl"), sym("rlen"), 3n]],
              [sym("fix-word"), 0n]
            ]
          ],
          [sym("base"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5n], 16n]],
          [sym("done"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("done"), sym("rlen")],
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sys"),
                  sym("pread64"),
                  sym("fd"),
                  [sym("+"), sym("base"), sym("done")],
                  [sym("-"), sym("rlen"), sym("done")],
                  [sym("+"), sym("off"), sym("done")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
            [
              sym("if"),
              [sym("<"), sym("rc"), 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
            [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
          ]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("u8v")], 5n]],
          8n,
          sym("done")
        ],
        [sym("ret"), sym("u8v")]
      ]
    ]
  ];
}

/** Returns fd-pwrite-u8 routine: writes len bytes from u8-vec at buf-off to file at file-off. */
export function xaAirRtW1fFdPwriteU8Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_pwrite_u8",
    [
      [sym("fd_v"), sym("val")],
      [sym("buf_v"), sym("val")],
      [sym("boff_v"), sym("val")],
      [sym("blen_v"), sym("val")],
      [sym("foff_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("let"),
      [[sym("bw"), sym("i64"), [sym("val->i64"), sym("buf_v")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("bw"), 7n], 5n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("blen_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("foff_v")], 7n], 0n]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("bw"), 5n]]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0n], 248n], 248n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), sym("vp"), 8n]],
            [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
            [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3n]],
            [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("blen_v")], 3n]],
            [sym("foff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("foff_v")], 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("boff"), 0n],
              [sym("<"), sym("blen"), 0n],
              [sym("u>"), [sym("+"), sym("boff"), sym("blen")], sym("vlen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("if"),
            [sym("u>"), sym("fd"), 2147483647n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
          ],
          [
            sym("let*"),
            [
              [sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("bw"), 5n], 16n, sym("boff")]],
              [sym("done"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("done"), sym("blen")],
              [
                sym("let"),
                [
                  [
                    sym("rc"),
                    sym("i64"),
                    [
                      sym("sys"),
                      sym("pwrite64"),
                      sym("fd"),
                      [sym("+"), sym("base"), sym("done")],
                      [sym("-"), sym("blen"), sym("done")],
                      [sym("+"), sym("foff"), sym("done")]
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
                [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]],
                [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
                [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Returns fd-fdatasync routine: fdatasync syscall with EINTR retry, returns 0 or -errno. */
export function xaAirRtW1fFdFdatasyncRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_fdatasync",
    [[sym("fd_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("rc"), sym("i64"), -4n]
      ],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("while"),
        [sym("=="), sym("rc"), -4n],
        [sym("set!"), sym("rc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
    ]
  ];
}

/** Returns fd-ftruncate routine: ftruncate syscall, returns 0 or -errno. */
export function xaAirRtW1fFdFtruncateRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_ftruncate",
    [[sym("fd_v"), sym("val")], [sym("sz_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("sz_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("sz"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("sz_v")], 3n]],
        [sym("rc"), sym("i64"), -4n]
      ],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("while"),
        [sym("=="), sym("rc"), -4n],
        [sym("set!"), sym("rc"), [sym("sys"), sym("ftruncate"), sym("fd"), sym("sz")]]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
    ]
  ];
}

/** Returns fd-fsync-dir routine: opens dir O_RDONLY|O_DIRECTORY|O_CLOEXEC, fsync, close. */
export function xaAirRtW1fFdFsyncDirRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_fsync_dir",
    [[sym("path"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7n], 2n],
      [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
    ],
    [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
    [
      sym("let*"),
      [
        [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2n], 16n]],
        [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0n], 589824n, 540672n]],
        [sym("fd"), sym("i64"), -4n]
      ],
      [
        sym("while"),
        [sym("=="), sym("fd"), -4n],
        [sym("set!"), sym("fd"), [sym("sys"), sym("openat"), -100n, sym("cpath"), sym("oflags"), 0n]]
      ],
      [sym("if"), [sym("<"), sym("fd"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("fd"), 3n]]]],
      [
        sym("let"),
        [[sym("rc"), sym("i64"), -4n]],
        [
          sym("while"),
          [sym("=="), sym("rc"), -4n],
          [sym("set!"), sym("rc"), [sym("sys"), sym("fsync"), sym("fd")]]
        ],
        [sym("sys-void"), sym("close"), sym("fd")],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
      ]
    ]
  ];
}

/**
 * Returns fd-flock routine: flock syscall with portable op mapping, EINTR retry, returns 0 or -errno.
 * Portable ops: 1=LOCK_SH 2=LOCK_EX 4=LOCK_NB 8=LOCK_UN.
 */
export function xaAirRtW1fFdFlockRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_flock",
    [[sym("fd_v"), sym("val")], [sym("op_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("op_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("op"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("op_v")], 3n]]
      ],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("op"), 0n], [sym("!="), [sym("and"), sym("op"), -16n], 0n]],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
      ],
      [
        sym("let*"),
        [[sym("kop"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("op"), 1n], 0n],
          [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 1n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("op"), 2n], 0n],
          [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 2n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("op"), 4n], 0n],
          [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 4n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("op"), 8n], 0n],
          [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 8n]]
        ],
        [
          sym("let"),
          [[sym("rc"), sym("i64"), -4n]],
          [
            sym("while"),
            [sym("=="), sym("rc"), -4n],
            [sym("set!"), sym("rc"), [sym("sys"), sym("flock"), sym("fd"), sym("kop")]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
        ]
      ]
    ]
  ];
}

/** Assembles all fd I/O routines into one flat list for the runtime linker. */
export function xaAirRtW1fRoutines(): unknown {
  return [
    xaAirRtW1fOpenFlagsRoutine(),
    xaAirRtW1fFdOpenRoutine(),
    xaAirRtW1fFdCloseRoutine(),
    xaAirRtW1fFdSizeRoutine(),
    xaAirRtW1fFdPreadRoutine(),
    xaAirRtW1fFdPwriteRoutine(),
    xaAirRtW1fFdWriteAppendRoutine(),
    xaAirRtW1fFdPreadU8Routine(),
    xaAirRtW1fFdPwriteU8Routine(),
    xaAirRtW1fFdFdatasyncRoutine(),
    xaAirRtW1fFdFtruncateRoutine(),
    xaAirRtW1fFdFsyncDirRoutine(),
    xaAirRtW1fFdFlockRoutine()
  ];
}

