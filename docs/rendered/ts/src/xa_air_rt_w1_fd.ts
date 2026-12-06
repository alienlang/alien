// [Alien pure view (ts) | 27 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Returns static data forms: the fd I/O error message and the 4 KiB CRC32C slicing table. */
export function xaAirRtW1fData(): unknown {
  return [
    [sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
    [sym("data"), "rt_d_w1f_crc32c_tab", "raw", xaAirRtW1fCrcTableBytes()]
  ];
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

/**
 * Shared fd-fallocate body: Linux fallocate(fd, mode, off, len) with EINTR retry, returning 0 or -errno (-EBADF for
 * an fd outside 0..2^31-1, -EINVAL for off < 0 or len <= 0, -ENOSYS on the Apple/Windows PAL).
 */
export function xaAirRtW1fFallocateRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1f_fallocate",
    [
      [sym("fd_v"), sym("val")],
      [sym("off_v"), sym("val")],
      [sym("len_v"), sym("val")],
      [sym("mode"), sym("i64")]
    ],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
        [sym("n"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3n]],
        [sym("rc"), sym("i64"), -4n]
      ],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("off"), 0n], [sym("<="), sym("n"), 0n]],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
      ],
      [
        sym("while"),
        [sym("=="), sym("rc"), -4n],
        [
          sym("set!"),
          sym("rc"),
          [sym("sys"), sym("fallocate"), sym("fd"), sym("mode"), sym("off"), sym("n")]
        ]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
    ]
  ];
}

/** Returns fd-fallocate routine: mode 0 reserves the range and zero-extends the file size past it. */
export function xaAirRtW1fFdFallocateRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_fallocate",
    [[sym("fd_v"), sym("val")], [sym("off_v"), sym("val")], [sym("len_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("tailcall"), "rt_w1f_fallocate", sym("fd_v"), sym("off_v"), sym("len_v"), 0n]
  ];
}

/** Returns fd-fallocate-keep-size routine: FALLOC_FL_KEEP_SIZE (1) reserves blocks without moving EOF. */
export function xaAirRtW1fFdFallocateKeepRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_fallocate_keep_size",
    [[sym("fd_v"), sym("val")], [sym("off_v"), sym("val")], [sym("len_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("tailcall"), "rt_w1f_fallocate", sym("fd_v"), sym("off_v"), sym("len_v"), 1n]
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

/** Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table. */
export function xaAirRtW1fCrcSteps(c: unknown, k: unknown): unknown {
  if ((k >= 8n)) {
    return c;
  } else {
    return xaAirRtW1fCrcSteps((((c & 1n) === 1n) ? ((c >> 1n) ^ 2197175160n) : (c >> 1n)), al_wrap((k + 1n)));
  }
}

/** Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse. */
export function xaAirRtW1fCrcT0(i: unknown, acc: unknown): unknown {
  if ((i >= 256n)) {
    return reverse(acc);
  } else {
    return xaAirRtW1fCrcT0(al_wrap((i + 1n)), cons(xaAirRtW1fCrcSteps(i, 0n), acc));
  }
}

/** Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list. */
export function xaAirRtW1fCrcNext(prev: unknown, t0v: unknown, acc: unknown): unknown {
  if ((prev === null)) {
    return reverse(acc);
  } else {
    const x = head(prev);
    return xaAirRtW1fCrcNext(tail(prev), t0v, cons(((x >> 8n) ^ al_at(t0v, (x & 255n))), acc));
  }
}

/** Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data. */
export function xaAirRtW1fCrcLeBytes(ws: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    const w = head(ws);
    return xaAirRtW1fCrcLeBytes(tail(ws), cons(
      ((w >> 24n) & 255n),
      cons(((w >> 16n) & 255n), cons(((w >> 8n) & 255n), cons((w & 255n), acc)))
    ));
  }
}

/** Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop. */
export function xaAirRtW1fCrcTableBytes(): unknown {
  const t0 = xaAirRtW1fCrcT0(0n, null);
  const t0v = vec(...t0);
  const t1 = xaAirRtW1fCrcNext(t0, t0v, null);
  const t2 = xaAirRtW1fCrcNext(t1, t0v, null);
  const t3 = xaAirRtW1fCrcNext(t2, t0v, null);
  return reverse(xaAirRtW1fCrcLeBytes(t3, xaAirRtW1fCrcLeBytes(t2, xaAirRtW1fCrcLeBytes(t1, xaAirRtW1fCrcLeBytes(t0, null)))));
}

/**
 * Portable CRC32C over raw bytes, chaining a finished CRC like dbt/crc32c-update: slicing-by-4 over the
 * `rt_d_w1f_crc32c_tab` table, then a byte loop. The fallback on AArch64 and on x86-64 without SSE4.2.
 */
export function xaAirRtW1fCrc32cSwRoutine(): unknown {
  return [
    sym("routine"),
    "rt_crc32c_sw",
    [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295n], 4294967295n]],
        [sym("tab"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32c_tab"]]],
        [sym("pos"), sym("i64"), 0n]
      ],
      [
        sym("while"),
        [sym("<="), [sym("+"), sym("pos"), 4n], sym("len")],
        [
          sym("let"),
          [
            [
              sym("x"),
              sym("i64"),
              [
                sym("xor"),
                sym("crc"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("pos")]], 0n]
                ]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("crc"),
            [
              sym("xor"),
              [
                sym("xor"),
                [
                  sym("zext"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("tab"), 3072n]],
                    [sym("shl"), [sym("and"), sym("x"), 255n], 2n]
                  ]
                ],
                [
                  sym("zext"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("tab"), 2048n]],
                    [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 8n], 255n], 2n]
                  ]
                ]
              ],
              [
                sym("xor"),
                [
                  sym("zext"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("tab"), 1024n]],
                    [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 16n], 255n], 2n]
                  ]
                ],
                [
                  sym("zext"),
                  sym("i64"),
                  [
                    sym("load"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("tab")],
                    [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 24n], 255n], 2n]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4n]]
        ]
      ],
      [
        sym("while"),
        [sym("<"), sym("pos"), sym("len")],
        [
          sym("let"),
          [
            [
              sym("b"),
              sym("i64"),
              [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("pos")]], 0n]
              ]
            ]
          ],
          [
            sym("set!"),
            sym("crc"),
            [
              sym("xor"),
              [sym("shr"), sym("crc"), 8n],
              [
                sym("zext"),
                sym("i64"),
                [
                  sym("load"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("tab")],
                  [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255n], 2n]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
        ]
      ],
      [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295n], 4294967295n]]
    ]
  ];
}

/**
 * CRC32C dispatcher over raw bytes: the SSE4.2 `rt_crc32c_hw` leaf when `rt_has_sse42` is 1, else the portable
 * `rt_crc32c_sw` loop (bit-identical, neither allocates). A flag still 0 (no static-ELF startup probe) is settled
 * first by the leaf's probe mode; the AArch64 stub returns its first argument, 0, so it keeps the portable loop.
 */
export function xaAirRtW1fCrc32cRawRoutine(): unknown {
  return [
    sym("routine"),
    "rt_crc32c_raw",
    [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [
        [
          sym("f"),
          sym("i64"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]], 0n]
        ]
      ],
      [
        sym("if"),
        [sym("=="), sym("f"), 0n],
        [sym("set!"), sym("f"), [sym("call"), "rt_crc32c_hw", 0n, 0n, -1n]]
      ],
      [
        sym("if"),
        [sym("=="), sym("f"), 1n],
        [sym("tailcall"), "rt_crc32c_hw", [sym("and"), sym("seed"), 4294967295n], sym("base"), sym("len")]
      ],
      [sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
    ]
  ];
}

/** Pure CRC32C builtin for u8-vec: (crc32c-u8-vec seed buf off len) -> i64. */
export function xaAirRtW1fCrc32cU8VecRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_crc32c_u8_vec",
    [
      [sym("seed_v"), sym("val")],
      [sym("buf_v"), sym("val")],
      [sym("off_v"), sym("val")],
      [sym("len_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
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
          [sym("!="), [sym("and"), [sym("val->i64"), sym("seed_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7n], 0n]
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
            [sym("seed"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("seed_v")], 3n]],
            [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
            [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("off"), 0n],
              [sym("<"), sym("blen"), 0n],
              [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("vlen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("bw"), 5n], 16n, sym("off")]]],
            [
              sym("if"),
              [sym("=="), sym("blen"), 0n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295n], 3n]]]
            ],
            [
              sym("let"),
              [[sym("crc"), sym("i64"), [sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]]],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3n]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Pure CRC32C builtin for str: (crc32c-str seed s off len) -> i64. */
export function xaAirRtW1fCrc32cStrRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_crc32c_str",
    [
      [sym("seed_v"), sym("val")],
      [sym("s_v"), sym("val")],
      [sym("off_v"), sym("val")],
      [sym("len_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("let"),
      [[sym("sw"), sym("i64"), [sym("val->i64"), sym("s_v")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("sw"), 7n], 2n],
        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("seed_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7n], 0n]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2n]]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
          [sym("seed"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("seed_v")], 3n]],
          [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
          [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("off"), 0n],
            [sym("<"), sym("blen"), 0n],
            [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("slen")]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("sw"), 2n], 16n, sym("off")]]],
          [
            sym("if"),
            [sym("=="), sym("blen"), 0n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295n], 3n]]]
          ],
          [
            sym("let"),
            [[sym("crc"), sym("i64"), [sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]]],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Assembles all fd I/O and CRC32C routines into one flat list for the runtime linker. */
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
    xaAirRtW1fFdFlockRoutine(),
    xaAirRtW1fFallocateRoutine(),
    xaAirRtW1fFdFallocateRoutine(),
    xaAirRtW1fFdFallocateKeepRoutine(),
    xaAirRtW1fCrc32cSwRoutine(),
    xaAirRtW1fCrc32cRawRoutine(),
    xaAirRtW1fCrc32cU8VecRoutine(),
    xaAirRtW1fCrc32cStrRoutine()
  ];
}

