// [Alien pure view (ts) | 61 fns, 0 structs | 0 effectful]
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

/**
 * Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
 * 8 KiB native slicing-by-8 IEEE CRC-32 table, and the lazy media HW capability flag word.
 */
export function xaAirRtW1fData(): unknown {
  return [
    [sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
    [
      sym("data"),
      "rt_d_w1f_bad_adler_state",
      "string",
      "adler32-*: non-canonical state (expected a, b in 0..65520)"
    ],
    [sym("data"), "rt_d_w1f_bad_adler_len", "string", "adler32-combine: len2 must be non-negative"],
    [sym("data"), "rt_d_w1f_media_hw_flags", "raw", [0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]],
    [sym("data"), "rt_d_w1f_crc32c_tab", "raw", xaAirRtW1fCrcTableBytes()],
    [sym("data"), "rt_d_w1f_crc32_ieee_t0", "raw", xaAirRtW1fCrcIeeeT0Bytes()],
    [sym("data"), "rt_d_w1f_crc32_ieee_s8", "raw", xaAirRtW1fCrcIeeeS8Bytes()]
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

/** Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables. */
export function xaAirRtW1fCrcIeeeSteps(c: unknown, k: unknown): unknown {
  if ((k >= 8n)) {
    return c;
  } else {
    return xaAirRtW1fCrcIeeeSteps((((c & 1n) === 1n) ? ((c >> 1n) ^ 3988292384n) : (c >> 1n)), al_wrap((k + 1n)));
  }
}

/** Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse. */
export function xaAirRtW1fCrcIeeeT0(i: unknown, acc: unknown): unknown {
  if ((i >= 256n)) {
    return reverse(acc);
  } else {
    return xaAirRtW1fCrcIeeeT0(al_wrap((i + 1n)), cons(xaAirRtW1fCrcIeeeSteps(i, 0n), acc));
  }
}

/** Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean. */
export function xaAirRtW1fCrcIeeeT0Bytes(): unknown {
  return reverse(xaAirRtW1fCrcLeBytes(xaAirRtW1fCrcIeeeT0(0n, null), null));
}

/** Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback. */
export function xaAirRtW1fCrcIeeeS8Bytes(): unknown {
  const t0 = xaAirRtW1fCrcIeeeT0(0n, null);
  const t0v = vec(...t0);
  const t1 = xaAirRtW1fCrcNext(t0, t0v, null);
  const t2 = xaAirRtW1fCrcNext(t1, t0v, null);
  const t3 = xaAirRtW1fCrcNext(t2, t0v, null);
  const t4 = xaAirRtW1fCrcNext(t3, t0v, null);
  const t5 = xaAirRtW1fCrcNext(t4, t0v, null);
  const t6 = xaAirRtW1fCrcNext(t5, t0v, null);
  const t7 = xaAirRtW1fCrcNext(t6, t0v, null);
  const __th_1 = null;
  const __th_2 = xaAirRtW1fCrcLeBytes(t0, __th_1);
  const __th_3 = xaAirRtW1fCrcLeBytes(t1, __th_2);
  const __th_4 = xaAirRtW1fCrcLeBytes(t2, __th_3);
  const __th_5 = xaAirRtW1fCrcLeBytes(t3, __th_4);
  const __th_6 = xaAirRtW1fCrcLeBytes(t4, __th_5);
  const __th_7 = xaAirRtW1fCrcLeBytes(t5, __th_6);
  const __th_8 = xaAirRtW1fCrcLeBytes(t6, __th_7);
  const __th_9 = xaAirRtW1fCrcLeBytes(t7, __th_8);
  return reverse(__th_9);
}

/**
 * Hardware leaf stubs for IEEE CRC-32 and Adler-32: replaced by hand-assembled PCLMULQDQ / AVX2 / SSSE3 leaves on
 * x86-64 SysV (`x64-hw-leaf`) and PMULL / NEON leaves on AArch64 (`a64-media-hw`); portable stubs elsewhere.
 */
export function xaAirRtW1fMediaHwProbeRoutine(): unknown {
  return [
    sym("routine"),
    "rt_media_hw_probe",
    [[sym("envp"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
    [sym("ret"), 1n]
  ];
}

/** Hardware IEEE CRC-32 leaf stub (len >= 64, len % 16 == 0): PCLMULQDQ on x86-64 SysV, PMULL on AArch64. */
export function xaAirRtW1fCrc32IeeeHwRoutine(): unknown {
  return [
    sym("routine"),
    "rt_crc32_ieee_hw",
    [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
    [sym("ret"), 0n]
  ];
}

/** Hardware Adler-32 leaf stub (len % 32 == 0 for AVX2 mode 2; len % 16 == 0 for SSSE3/NEON mode 1). */
export function xaAirRtW1fAdler32HwRoutine(): unknown {
  return [
    sym("routine"),
    "rt_adler32_hw",
    [
      [sym("state"), sym("i64")],
      [sym("base"), sym("i64")],
      [sym("len"), sym("i64")],
      [sym("mode"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
    [sym("ret"), 0n]
  ];
}

/**
 * Lazy cached media checksum hardware feature flags: bit 0 = probed, bit 1 = PCLMULQDQ/PMULL IEEE CRC-32,
 * bit 2 = AVX2/NEON Adler-32, bit 3 = SSSE3 Adler-32. Honors ALIEN_NO_HW_MEDIA=1.
 */
export function xaAirRtW1fMediaHwFlagsRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1f_media_hw_flags",
    null,
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [sym("wasm32"), [sym("ret"), 1n]],
      [sym("windows"), [sym("ret"), 1n]],
      [sym("apple"), [sym("ret"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 7n, 1n]]],
      [
        sym("portable"),
        [
          sym("let*"),
          [
            [
              sym("p"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w1f_media_hw_flags"]]]
            ],
            [sym("f"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0n]]
          ],
          [sym("if"), [sym("!="), sym("f"), 0n], [sym("ret"), sym("f")]],
          [
            sym("let"),
            [
              [
                sym("v"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_media_hw_probe",
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0n]
                ]
              ]
            ],
            [sym("store"), sym("i64"), sym("p"), 0n, sym("v")],
            [sym("ret"), sym("v")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Portable IEEE 802.3 CRC-32 over raw bytes: compact 1 KiB T0 table on wasm32 (4-byte unrolled Sarwate loop),
 * 8 KiB slicing-by-8 table on native targets, followed by a byte tail loop.
 */
export function xaAirRtW1fCrc32IeeeSwRoutine(): unknown {
  return [
    sym("routine"),
    "rt_crc32_ieee_sw",
    [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("wasm32"),
        [
          sym("let*"),
          [
            [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295n], 4294967295n]],
            [sym("tab"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32_ieee_t0"]]],
            [sym("p"), sym("i64"), sym("base")],
            [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("len")]],
            [sym("lim4"), sym("i64"), [sym("-"), sym("end"), 3n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("p"), sym("lim4")],
            [
              sym("set!"),
              sym("crc"),
              [
                sym("xor"),
                sym("crc"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]]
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
                    [sym("shl"), [sym("and"), sym("crc"), 255n], 2n]
                  ]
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
                    [sym("shl"), [sym("and"), sym("crc"), 255n], 2n]
                  ]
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
                    [sym("shl"), [sym("and"), sym("crc"), 255n], 2n]
                  ]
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
                    [sym("shl"), [sym("and"), sym("crc"), 255n], 2n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 4n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("p"), sym("end")],
            [
              sym("let"),
              [
                [
                  sym("b"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]]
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
              [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
            ]
          ],
          [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295n], 4294967295n]]
        ]
      ],
      [
        sym("portable"),
        [
          sym("let*"),
          [
            [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295n], 4294967295n]],
            [sym("tbase"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32_ieee_s8"]]],
            [sym("p"), sym("i64"), sym("base")],
            [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("len")]],
            [sym("lim8"), sym("i64"), [sym("-"), sym("end"), 7n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("p"), sym("lim8")],
            [
              sym("let*"),
              [
                [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
                [sym("lo"), sym("i64"), [sym("xor"), sym("crc"), [sym("and"), sym("w"), 4294967295n]]],
                [sym("hi"), sym("i64"), [sym("shr"), sym("w"), 32n]],
                [
                  sym("c7"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), sym("lo"), 255n], 2n]]],
                      7168n
                    ]
                  ]
                ],
                [
                  sym("c6"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("lo"), 8n], 255n], 2n]]
                      ],
                      6144n
                    ]
                  ]
                ],
                [
                  sym("c5"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("lo"), 16n], 255n], 2n]]
                      ],
                      5120n
                    ]
                  ]
                ],
                [
                  sym("c4"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("lo"), 24n], 255n], 2n]]
                      ],
                      4096n
                    ]
                  ]
                ],
                [
                  sym("c3"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), sym("hi"), 255n], 2n]]],
                      3072n
                    ]
                  ]
                ],
                [
                  sym("c2"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("hi"), 8n], 255n], 2n]]
                      ],
                      2048n
                    ]
                  ]
                ],
                [
                  sym("c1"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("hi"), 16n], 255n], 2n]]
                      ],
                      1024n
                    ]
                  ]
                ],
                [
                  sym("c0"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("hi"), 24n], 255n], 2n]]
                      ],
                      0n
                    ]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("crc"),
                [
                  sym("xor"),
                  [sym("xor"), [sym("xor"), sym("c7"), sym("c6")], [sym("xor"), sym("c5"), sym("c4")]],
                  [sym("xor"), [sym("xor"), sym("c3"), sym("c2")], [sym("xor"), sym("c1"), sym("c0")]]
                ]
              ],
              [sym("set!"), sym("p"), [sym("+"), sym("p"), 8n]]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("p"), sym("end")],
            [
              sym("let"),
              [
                [
                  sym("b"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]]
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
                      [
                        sym("i64->ptr"),
                        [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255n], 2n]]
                      ],
                      0n
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
            ]
          ],
          [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295n], 4294967295n]]
        ]
      ]
    ]
  ];
}

/**
 * IEEE CRC-32 dispatcher over raw bytes: hardware PCLMULQDQ / PMULL leaf for >= 64 B spans (processing a
 * multiple of 16 bytes) plus portable tail, or portable slicing-by-8 / wasm32 table directly.
 */
export function xaAirRtW1fCrc32IeeeRawRoutine(): unknown {
  return [
    sym("routine"),
    "rt_crc32_ieee_raw",
    [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [sym("wasm32"), [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]],
      [sym("windows"), [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]],
      [
        sym("portable"),
        [
          sym("if"),
          [sym("<"), sym("len"), 64n],
          [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
        ],
        [
          sym("let"),
          [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("f"), 2n], 0n],
            [
              sym("let*"),
              [
                [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16n]],
                [
                  sym("crc"),
                  sym("i64"),
                  [sym("call"), "rt_crc32_ieee_hw", [sym("and"), sym("seed"), 4294967295n], sym("base"), sym("n16")]
                ],
                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
              ],
              [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("crc")]],
              [sym("tailcall"), "rt_crc32_ieee_sw", sym("crc"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
            ]
          ],
          [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
        ]
      ]
    ]
  ];
}

/** Pure IEEE 802.3 CRC-32 builtin for u8-vec: (crc32-ieee-u8-vec seed buf off len) -> i64. */
export function xaAirRtW1fCrc32IeeeU8VecRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_crc32_ieee_u8_vec",
    [
      [sym("seed_v"), sym("val")],
      [sym("buf_v"), sym("val")],
      [sym("off_v"), sym("val")],
      [sym("len_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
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
            sym("if"),
            [sym("=="), sym("blen"), 0n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295n], 3n]]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("blen"), 6n]]]
          ],
          [
            sym("let*"),
            [
              [
                sym("base"),
                sym("i64"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("buf_v")], 5n], 16n, sym("off")]
              ],
              [sym("crc"), sym("i64"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Pure IEEE 802.3 CRC-32 builtin for str: (crc32-ieee-str seed s off len) -> i64. */
export function xaAirRtW1fCrc32IeeeStrRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_crc32_ieee_str",
    [
      [sym("seed_v"), sym("val")],
      [sym("s_v"), sym("val")],
      [sym("off_v"), sym("val")],
      [sym("len_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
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
          sym("if"),
          [sym("=="), sym("blen"), 0n],
          [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295n], 3n]]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("blen"), 6n]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("base"),
              sym("i64"),
              [sym("+"), [sym("-"), [sym("val->i64"), sym("s_v")], 2n], 16n, sym("off")]
            ],
            [sym("crc"), sym("i64"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3n]]]
        ]
      ]
    ]
  ];
}

/** Portable RFC 1950 Adler-32 over raw bytes with NMAX=5552 deferred modulo and 16-byte unrolled inner loop. */
export function xaAirRtW1fAdler32SwRoutine(): unknown {
  return [
    sym("routine"),
    "rt_adler32_sw",
    [[sym("state"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [
        [sym("a"), sym("i64"), [sym("and"), sym("state"), 65535n]],
        [sym("b"), sym("i64"), [sym("shr"), sym("state"), 16n]],
        [sym("p"), sym("i64"), sym("base")],
        [sym("rem"), sym("i64"), sym("len")]
      ],
      [
        sym("while"),
        [sym(">"), sym("rem"), 0n],
        [
          sym("let"),
          [[sym("k"), sym("i64"), [sym("if"), [sym("<"), sym("rem"), 5552n], sym("rem"), 5552n]]],
          [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("k")]],
          [
            sym("while"),
            [sym(">="), sym("k"), 16n],
            [
              sym("let"),
              [[sym("q"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 0n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 1n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 2n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 3n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 4n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 5n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 6n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 7n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 8n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 9n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 10n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 11n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 12n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 13n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 14n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
              [
                sym("set!"),
                sym("a"),
                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 15n]]]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]]
            ],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 16n]],
            [sym("set!"), sym("k"), [sym("-"), sym("k"), 16n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("set!"),
              sym("a"),
              [
                sym("+"),
                sym("a"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0n]]
              ]
            ],
            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
            [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
          ],
          [sym("set!"), sym("a"), [sym("urem"), sym("a"), 65521n]],
          [sym("set!"), sym("b"), [sym("urem"), sym("b"), 65521n]]
        ]
      ],
      [sym("ret"), [sym("or"), [sym("shl"), sym("b"), 16n], sym("a")]]
    ]
  ];
}

/**
 * Adler-32 dispatcher over raw bytes: AVX2 32B/iter or SSSE3 16B/iter on x86-64 SysV, NEON 16B/iter on AArch64,
 * and portable 16-unrolled NMAX=5552 loop for tails and other targets.
 */
export function xaAirRtW1fAdler32RawRoutine(): unknown {
  return [
    sym("routine"),
    "rt_adler32_raw",
    [[sym("state"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [sym("wasm32"), [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
      [sym("windows"), [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
      [
        sym("aarch64"),
        [
          sym("if"),
          [sym("<"), sym("len"), 16n],
          [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
        ],
        [
          sym("let"),
          [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("f"), 4n], 0n],
            [
              sym("let*"),
              [
                [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16n]],
                [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1n]],
                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
              ],
              [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("st")]],
              [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
            ]
          ],
          [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
        ]
      ],
      [
        sym("portable"),
        [
          sym("if"),
          [sym("<"), sym("len"), 16n],
          [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
        ],
        [
          sym("let"),
          [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
          [
            sym("if"),
            [sym("and"), [sym("!="), [sym("and"), sym("f"), 4n], 0n], [sym(">="), sym("len"), 32n]],
            [
              sym("let*"),
              [
                [sym("n32"), sym("i64"), [sym("and"), sym("len"), -32n]],
                [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n32"), 2n]],
                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n32")]]
              ],
              [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("st")]],
              [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n32")], sym("rem")]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("f"), 8n], 0n],
            [
              sym("let*"),
              [
                [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16n]],
                [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1n]],
                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
              ],
              [sym("if"), [sym("=="), sym("rem"), 0n], [sym("ret"), sym("st")]],
              [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
            ]
          ],
          [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
        ]
      ]
    ]
  ];
}

/**
 * Pure RFC 1950 Adler-32 update builtin for str and u8-vec slices: (adler32-update adler s off len) -> i64.
 * Validates canonical state (a, b in 0..65520, no stray high bits) and bounds even when len == 0.
 */
export function xaAirRtW1fAdler32UpdateRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_adler32_update",
    [
      [sym("adler_v"), sym("val")],
      [sym("s_v"), sym("val")],
      [sym("off_v"), sym("val")],
      [sym("len_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("sw"), sym("i64"), [sym("val->i64"), sym("s_v")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("sw"), 7n]],
        [sym("slen"), sym("i64"), 0n],
        [sym("poff"), sym("i64"), 14n]
      ],
      [
        sym("if"),
        [sym("=="), sym("tg"), 2n],
        [
          sym("set!"),
          sym("slen"),
          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2n]], 8n]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("=="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 5n]], 0n], 248n],
              248n
            ]
          ],
          [
            sym("progn"),
            [
              sym("set!"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 5n]], 8n]
            ],
            [sym("set!"), sym("poff"), 11n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [null]]]
        ]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("adler_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n],
          [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7n], 0n]
        ],
        [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
      ],
      [
        sym("let*"),
        [
          [sym("state"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("adler_v")], 3n]],
          [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
          [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("state"), 4294967295n],
            [sym(">="), [sym("and"), sym("state"), 65535n], 65521n],
            [sym(">="), [sym("shr"), sym("state"), 16n], 65521n]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_state"]],
            [sym("ret"), [null]]
          ]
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
        [sym("if"), [sym("=="), sym("blen"), 0n], [sym("ret"), sym("adler_v")]],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("blen"), 6n]]]
        ],
        [
          sym("let*"),
          [
            [
              sym("base"),
              sym("i64"),
              [sym("+"), [sym("+"), [sym("val->i64"), sym("s_v")], sym("poff")], sym("off")]
            ],
            [sym("res"), sym("i64"), [sym("call"), "rt_adler32_raw", sym("state"), sym("base"), sym("blen")]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("res"), 3n]]]
        ]
      ]
    ]
  ];
}

/**
 * Pure RFC 1950 Adler-32 combine builtin: (adler32-combine adler1 adler2 len2) -> i64.
 * Requires canonical adler1/adler2 (a, b in 0..65520) and non-negative fixnum len2 (no 0xffffffff sentinel).
 */
export function xaAirRtW1fAdler32CombineRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_adler32_combine",
    [[sym("a1_v"), sym("val")], [sym("a2_v"), sym("val")], [sym("len2_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("a1_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("a2_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("len2_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("s1"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("a1_v")], 3n]],
        [sym("s2"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("a2_v")], 3n]],
        [sym("len2"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len2_v")], 3n]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("u>"), sym("s1"), 4294967295n],
          [sym(">="), [sym("and"), sym("s1"), 65535n], 65521n],
          [sym(">="), [sym("shr"), sym("s1"), 16n], 65521n],
          [sym("u>"), sym("s2"), 4294967295n],
          [sym(">="), [sym("and"), sym("s2"), 65535n], 65521n],
          [sym(">="), [sym("shr"), sym("s2"), 16n], 65521n]
        ],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_state"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("if"),
        [sym("<"), sym("len2"), 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_len"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("rem"), sym("i64"), [sym("urem"), sym("len2"), 65521n]],
          [sym("a1"), sym("i64"), [sym("and"), sym("s1"), 65535n]],
          [sym("sum2"), sym("i64"), [sym("urem"), [sym("*"), sym("rem"), sym("a1")], 65521n]],
          [
            sym("sum1"),
            sym("i64"),
            [sym("+"), [sym("+"), sym("a1"), [sym("and"), sym("s2"), 65535n]], 65520n]
          ]
        ],
        [
          sym("set!"),
          sym("sum2"),
          [
            sym("-"),
            [
              sym("+"),
              [sym("+"), [sym("+"), sym("sum2"), [sym("shr"), sym("s1"), 16n]], [sym("shr"), sym("s2"), 16n]],
              65521n
            ],
            sym("rem")
          ]
        ],
        [
          sym("if"),
          [sym(">="), sym("sum1"), 131042n],
          [sym("set!"), sym("sum1"), [sym("-"), sym("sum1"), 131042n]]
        ],
        [
          sym("if"),
          [sym(">="), sym("sum1"), 65521n],
          [sym("set!"), sym("sum1"), [sym("-"), sym("sum1"), 65521n]]
        ],
        [
          sym("if"),
          [sym(">="), sym("sum2"), 131042n],
          [sym("set!"), sym("sum2"), [sym("-"), sym("sum2"), 131042n]]
        ],
        [
          sym("if"),
          [sym(">="), sym("sum2"), 65521n],
          [sym("set!"), sym("sum2"), [sym("-"), sym("sum2"), 65521n]]
        ],
        [
          sym("ret"),
          [sym("fix-word"), [sym("shl"), [sym("or"), [sym("shl"), sym("sum2"), 16n], sym("sum1")], 3n]]
        ]
      ]
    ]
  ];
}

/** Pure little-endian unsigned 16-bit load from a u8-vec: (u8-vec-u16-at v off) -> i64. */
export function xaAirRtW1fU8VecU16AtRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_u16_at",
    [[sym("v"), sym("val")], [sym("off"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("w"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("let"),
        [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u>"), sym("o"), sym("n")], [sym("u>"), 2n, [sym("-"), sym("n"), sym("o")]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [
                sym("shl"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]], 11n]
                ],
                3n
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Pure little-endian unsigned 32-bit load from a u8-vec: (u8-vec-u32-at v off) -> i64. */
export function xaAirRtW1fU8VecU32AtRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_u32_at",
    [[sym("v"), sym("val")], [sym("off"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("w"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("let"),
        [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u>"), sym("o"), sym("n")], [sym("u>"), 4n, [sym("-"), sym("n"), sym("o")]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [
                sym("shl"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]], 11n]
                ],
                3n
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Pure little-endian unsigned 56-bit load from a u8-vec: exact 4+2+1 composition so byte off+7 is never read. */
export function xaAirRtW1fU8VecU56AtRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_u56_at",
    [[sym("v"), sym("val")], [sym("off"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("w"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("let"),
        [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u>"), sym("o"), sym("n")], [sym("u>"), 7n, [sym("-"), sym("n"), sym("o")]]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("let*"),
            [
              [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]]],
              [sym("lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 11n]]],
              [sym("mid"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("p"), 15n]]],
              [sym("hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 17n]]]
            ],
            [
              sym("ret"),
              [
                sym("fix-word"),
                [
                  sym("shl"),
                  [sym("or"), [sym("or"), sym("lo"), [sym("shl"), sym("mid"), 32n]], [sym("shl"), sym("hi"), 48n]],
                  3n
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
 * Checked little-endian word store (width 2, 4, or 7) into a u8-vec; validates receiver, bounds, and fixnum val
 * before any copy or write. Width 7 uses exact 4+2+1 stores so byte off+7 is never touched.
 */
export function xaAirRtW1fU8SetWordRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1f_u8_set_word",
    [
      [sym("v"), sym("val")],
      [sym("off"), sym("val")],
      [sym("val_v"), sym("val")],
      [sym("width"), sym("i64")],
      [sym("affine"), sym("i64")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("let"),
      [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("w"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
      ],
      [
        sym("let"),
        [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
        [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), sym("o"), sym("n")],
              [sym("u>"), sym("width"), [sym("-"), sym("n"), sym("o")]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("let"),
            [[sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("wv"), 7n], 0n],
              [sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            [
              sym("let"),
              [
                [sym("raw"), sym("i64"), [sym("sar"), sym("wv"), 3n]],
                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                [sym("obj"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("affine"), 0n],
                  [sym("!="), sym("sb"), 2n],
                  [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("v")], 5n]], 1n]
                ],
                [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
                [
                  sym("let"),
                  [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 23n], -8n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("sb"), 2n],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("total"), 6n]]]
                  ],
                  [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                  [
                    sym("let"),
                    [[sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), [sym("+"), sym("obj"), 8n]],
                      [sym("i64->ptr"), [sym("+"), sym("src"), 8n]],
                      [sym("-"), sym("total"), 8n]
                    ],
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("obj")],
                      0n,
                      [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src")], 0n], -5n]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16n], sym("o")]]]],
                [
                  sym("if"),
                  [sym("=="), sym("width"), 2n],
                  [sym("store"), sym("i16"), sym("dp"), 0n, [sym("trunc"), sym("i16"), sym("raw")]],
                  [
                    sym("if"),
                    [sym("=="), sym("width"), 4n],
                    [sym("store"), sym("i32"), sym("dp"), 0n, [sym("trunc"), sym("i32"), sym("raw")]],
                    [
                      sym("progn"),
                      [sym("store"), sym("i32"), sym("dp"), 0n, [sym("trunc"), sym("i32"), sym("raw")]],
                      [sym("store"), sym("i16"), sym("dp"), 4n, [sym("trunc"), sym("i16"), [sym("shr"), sym("raw"), 32n]]],
                      [sym("store"), sym("i8"), sym("dp"), 6n, [sym("trunc"), sym("i8"), [sym("shr"), sym("raw"), 48n]]]
                    ]
                  ]
                ]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5n]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Shared copy-first entry for (u8-vec-set-u16 v off val). */
export function xaAirRtW1fU8VecSetU16Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_set_u16",
    [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 2n, 0n]
  ];
}

/** Affine in-place FBIP entry for (u8-vec-set-u16 v off val). */
export function xaAirRtW1fFbipU8VecSetU16Routine(): unknown {
  return [
    sym("routine"),
    "rt_fbip_u8_vec_set_u16",
    [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 2n, 1n]
  ];
}

/** Shared copy-first entry for (u8-vec-set-u32 v off val). */
export function xaAirRtW1fU8VecSetU32Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_set_u32",
    [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 4n, 0n]
  ];
}

/** Affine in-place FBIP entry for (u8-vec-set-u32 v off val). */
export function xaAirRtW1fFbipU8VecSetU32Routine(): unknown {
  return [
    sym("routine"),
    "rt_fbip_u8_vec_set_u32",
    [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 4n, 1n]
  ];
}

/** Shared copy-first entry for (u8-vec-set-u56 v off val). */
export function xaAirRtW1fU8VecSetU56Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_set_u56",
    [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 7n, 0n]
  ];
}

/** Affine in-place FBIP entry for (u8-vec-set-u56 v off val). */
export function xaAirRtW1fFbipU8VecSetU56Routine(): unknown {
  return [
    sym("routine"),
    "rt_fbip_u8_vec_set_u56",
    [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 7n, 1n]
  ];
}

/** Fast 128-byte-unrolled AVX2 non-overlapping byte copy for `u8-vec-copy` when `cnt >= 128` on AVX2 x86-64 hosts. */
export function xaAirRtW1fU8CopyAvxRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1f_u8_copy_avx",
    [[sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard"), sym("noinline")],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let"),
          [
            [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]],
            [sym("rem"), sym("i64"), sym("n")]
          ],
          [
            sym("while"),
            [sym("u>="), sym("rem"), 128n],
            [
              sym("let"),
              [
                [
                  sym("v0"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("sp"), 0n]
                ],
                [
                  sym("v1"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("sp"), 32n]
                ],
                [
                  sym("v2"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("sp"), 64n]
                ],
                [
                  sym("v3"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("sp"), 96n]
                ]
              ],
              [sym("vstore"), [sym("vec"), sym("i32"), 8n], sym("dp"), 0n, sym("v0")],
              [sym("vstore"), [sym("vec"), sym("i32"), 8n], sym("dp"), 32n, sym("v1")],
              [sym("vstore"), [sym("vec"), sym("i32"), 8n], sym("dp"), 64n, sym("v2")],
              [sym("vstore"), [sym("vec"), sym("i32"), 8n], sym("dp"), 96n, sym("v3")]
            ],
            [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 128n]],
            [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 128n]],
            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 128n]]
          ],
          [sym("vzeroupper")],
          [sym("if"), [sym(">"), sym("rem"), 0n], [sym("memcpy"), sym("dp"), sym("sp"), sym("rem")]]
        ]
      ],
      [
        sym("portable"),
        [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")]
      ]
    ]
  ];
}

/**
 * Checked overlap-safe memmove copy between u8-vecs: (u8-vec-copy dst dst-off src src-off count) -> u8-vec.
 * Empty span or self-identity offset returns dst; affine writable dst updates in place via rt_w1d_u8_move/memcpy.
 */
export function xaAirRtW1fU8CopyRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1f_u8_copy",
    [
      [sym("dst"), sym("val")],
      [sym("doff_v"), sym("val")],
      [sym("src"), sym("val")],
      [sym("soff_v"), sym("val")],
      [sym("cnt_v"), sym("val")],
      [sym("affine"), sym("i64")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("let"),
      [
        [sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]],
        [sym("sw"), sym("i64"), [sym("val->i64"), sym("src")]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("dw"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("sw"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [
            sym("and"),
            [
              sym("or"),
              [sym("val->i64"), sym("doff_v")],
              [sym("or"), [sym("val->i64"), sym("soff_v")], [sym("val->i64"), sym("cnt_v")]]
            ],
            7n
          ],
          0n
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
      ],
      [
        sym("let"),
        [
          [sym("doff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("doff_v")], 3n]],
          [sym("soff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("soff_v")], 3n]],
          [sym("cnt"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n]],
          [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3n]],
          [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3n]],
          [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("doff"), sym("dlen")],
            [sym("u>"), sym("soff"), sym("slen")],
            [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("doff")]],
            [sym("u>"), sym("cnt"), [sym("-"), sym("slen"), sym("soff")]]
          ],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [sym("if"), [sym("=="), sym("cnt"), 0n], [sym("ret"), sym("dst")]],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("dw"), sym("sw")], [sym("=="), sym("doff"), sym("soff")]],
          [sym("ret"), sym("dst")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("affine"), 0n],
            [sym("!="), sym("sb"), 2n],
            [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst")], 5n]], 1n]
          ],
          [
            sym("let"),
            [
              [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("dst")], 11n], sym("doff")]],
              [sym("sp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11n], sym("soff")]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("val->i64"), sym("dst")], [sym("val->i64"), sym("src")]],
              [sym("call-void"), "rt_w1d_u8_move", sym("dp"), sym("sp"), sym("cnt")],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("u>="), sym("cnt"), 128n],
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                    0n
                  ]
                ],
                [sym("call-void"), "rt_w1f_u8_copy_avx", sym("dp"), sym("sp"), sym("cnt")],
                [sym("memcpy"), [sym("i64->ptr"), sym("dp")], [sym("i64->ptr"), sym("sp")], sym("cnt")]
              ]
            ],
            [sym("ret"), sym("dst")]
          ]
        ],
        [
          sym("let"),
          [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n]]],
          [
            sym("if"),
            [sym("=="), sym("sb"), 2n],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 1n, [sym("+"), [sym("shr"), sym("total"), 6n], [sym("shr"), sym("cnt"), 6n]]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("obj"), sym("i64"), [sym("call"), "rt_alloc", sym("total")]],
              [sym("dsrc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("obj"), 8n]],
              [sym("i64->ptr"), [sym("+"), sym("dsrc"), 8n]],
              [sym("-"), sym("total"), 8n]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("obj")],
              0n,
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dsrc")], 0n], -5n]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16n], sym("doff")]],
              [sym("i64->ptr"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11n], sym("soff")]],
              sym("cnt")
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Shared copy-first entry for (u8-vec-copy dst dst-off src src-off count). */
export function xaAirRtW1fU8VecCopyRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_copy",
    [
      [sym("dst"), sym("val")],
      [sym("doff"), sym("val")],
      [sym("src"), sym("val")],
      [sym("soff"), sym("val")],
      [sym("cnt"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("tailcall"),
      "rt_w1f_u8_copy",
      sym("dst"),
      sym("doff"),
      sym("src"),
      sym("soff"),
      sym("cnt"),
      0n
    ]
  ];
}

/** Affine in-place FBIP entry for (u8-vec-copy dst dst-off src src-off count). */
export function xaAirRtW1fFbipU8VecCopyRoutine(): unknown {
  return [
    sym("routine"),
    "rt_fbip_u8_vec_copy",
    [
      [sym("dst"), sym("val")],
      [sym("doff"), sym("val")],
      [sym("src"), sym("val")],
      [sym("soff"), sym("val")],
      [sym("cnt"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("tailcall"),
      "rt_w1f_u8_copy",
      sym("dst"),
      sym("doff"),
      sym("src"),
      sym("soff"),
      sym("cnt"),
      1n
    ]
  ];
}

/**
 * Checked byte-span fill on a u8-vec: (u8-vec-fill dst off count byte) -> u8-vec.
 * Validates receiver, bounds, and fixnum byte before empty-span return, copy, or memset.
 */
export function xaAirRtW1fU8FillRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1f_u8_fill",
    [
      [sym("dst"), sym("val")],
      [sym("off_v"), sym("val")],
      [sym("cnt_v"), sym("val")],
      [sym("byte_v"), sym("val")],
      [sym("affine"), sym("i64")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("let"),
      [[sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("dw"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [sym("and"), [sym("or"), [sym("val->i64"), sym("off_v")], [sym("val->i64"), sym("cnt_v")]], 7n],
          0n
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
      ],
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
          [sym("cnt"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n]],
          [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("off"), sym("dlen")],
            [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("off")]]
          ],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("byte_v")], 7n], 0n],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [sym("if"), [sym("=="), sym("cnt"), 0n], [sym("ret"), sym("dst")]],
        [
          sym("let"),
          [
            [
              sym("bv"),
              sym("i8"),
              [sym("trunc"), sym("i8"), [sym("sar"), [sym("val->i64"), sym("byte_v")], 3n]]
            ],
            [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
            [sym("obj"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("affine"), 0n],
              [sym("!="), sym("sb"), 2n],
              [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst")], 5n]], 1n]
            ],
            [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
            [
              sym("let"),
              [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n]]],
              [
                sym("if"),
                [sym("=="), sym("sb"), 2n],
                [
                  sym("call-void"),
                  "rt_w1d_sb_charge",
                  [sym("+"), 1n, [sym("+"), [sym("shr"), sym("total"), 6n], [sym("shr"), sym("cnt"), 6n]]]
                ]
              ],
              [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
              [
                sym("let"),
                [[sym("dsrc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]]],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("obj"), 8n]],
                  [sym("i64->ptr"), [sym("+"), sym("dsrc"), 8n]],
                  [sym("-"), sym("total"), 8n]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("obj")],
                  0n,
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dsrc")], 0n], -5n]
                ]
              ]
            ]
          ],
          [
            sym("memset"),
            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16n], sym("off")]],
            sym("bv"),
            sym("cnt")
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5n]]]
        ]
      ]
    ]
  ];
}

/** Shared copy-first entry for (u8-vec-fill dst off count byte). */
export function xaAirRtW1fU8VecFillRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_fill",
    [
      [sym("dst"), sym("val")],
      [sym("off"), sym("val")],
      [sym("cnt"), sym("val")],
      [sym("b"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off"), sym("cnt"), sym("b"), 0n]
  ];
}

/** Affine in-place FBIP entry for (u8-vec-fill dst off count byte). */
export function xaAirRtW1fFbipU8VecFillRoutine(): unknown {
  return [
    sym("routine"),
    "rt_fbip_u8_vec_fill",
    [
      [sym("dst"), sym("val")],
      [sym("off"), sym("val")],
      [sym("cnt"), sym("val")],
      [sym("b"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off"), sym("cnt"), sym("b"), 1n]
  ];
}

/**
 * Checked byte-range equality between two u8-vecs: (u8-vec-eq-range a a-off b b-off count) -> bool.
 * Validates both u8-vec receivers and unsigned bounds, charges Tier-1 sandbox fuel, and tailcalls the SIMD comparator.
 */
export function xaAirRtW1fU8VecEqRangeRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_u8_vec_eq_range",
    [
      [sym("a"), sym("val")],
      [sym("aoff_v"), sym("val")],
      [sym("b"), sym("val")],
      [sym("boff_v"), sym("val")],
      [sym("cnt_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("let"),
      [
        [sym("aw"), sym("i64"), [sym("val->i64"), sym("a")]],
        [sym("bw"), sym("i64"), [sym("val->i64"), sym("b")]]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("aw"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("aw")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("aw")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("bw"), 7n], 5n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("bw")]
      ],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], -5n], 248n], 248n],
        [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("bw")]
      ],
      [
        sym("if"),
        [
          sym("!="),
          [
            sym("and"),
            [
              sym("or"),
              [sym("val->i64"), sym("aoff_v")],
              [sym("or"), [sym("val->i64"), sym("boff_v")], [sym("val->i64"), sym("cnt_v")]]
            ],
            7n
          ],
          0n
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
      ],
      [
        sym("let"),
        [
          [sym("aoff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("aoff_v")], 3n]],
          [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3n]],
          [sym("cnt"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n]],
          [sym("alen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], 3n]],
          [sym("blen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], 3n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("aoff"), sym("alen")],
            [sym("u>"), sym("boff"), sym("blen")],
            [sym("u>"), sym("cnt"), [sym("-"), sym("alen"), sym("aoff")]],
            [sym("u>"), sym("cnt"), [sym("-"), sym("blen"), sym("boff")]]
          ],
          [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("cnt"), 6n]]]
        ],
        [sym("if"), [sym("=="), sym("cnt"), 0n], [sym("ret"), [sym("true")]]],
        [
          sym("if"),
          [sym("and"), [sym("=="), sym("aw"), sym("bw")], [sym("=="), sym("aoff"), sym("boff")]],
          [sym("ret"), [sym("true")]]
        ],
        [
          sym("tailcall"),
          "rt_w1d_eq_bytes_val",
          [sym("+"), [sym("+"), sym("aw"), 11n], sym("aoff")],
          sym("cnt"),
          [sym("+"), [sym("+"), sym("bw"), 11n], sym("boff")],
          sym("cnt")
        ]
      ]
    ]
  ];
}

/** Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, and u8-vec word/copy/fill routines into one flat list. */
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
    xaAirRtW1fCrc32cStrRoutine(),
    xaAirRtW1fMediaHwProbeRoutine(),
    xaAirRtW1fCrc32IeeeHwRoutine(),
    xaAirRtW1fAdler32HwRoutine(),
    xaAirRtW1fMediaHwFlagsRoutine(),
    xaAirRtW1fCrc32IeeeSwRoutine(),
    xaAirRtW1fCrc32IeeeRawRoutine(),
    xaAirRtW1fCrc32IeeeU8VecRoutine(),
    xaAirRtW1fCrc32IeeeStrRoutine(),
    xaAirRtW1fAdler32SwRoutine(),
    xaAirRtW1fAdler32RawRoutine(),
    xaAirRtW1fAdler32UpdateRoutine(),
    xaAirRtW1fAdler32CombineRoutine(),
    xaAirRtW1fU8VecU16AtRoutine(),
    xaAirRtW1fU8VecU32AtRoutine(),
    xaAirRtW1fU8VecU56AtRoutine(),
    xaAirRtW1fU8SetWordRoutine(),
    xaAirRtW1fU8VecSetU16Routine(),
    xaAirRtW1fFbipU8VecSetU16Routine(),
    xaAirRtW1fU8VecSetU32Routine(),
    xaAirRtW1fFbipU8VecSetU32Routine(),
    xaAirRtW1fU8VecSetU56Routine(),
    xaAirRtW1fFbipU8VecSetU56Routine(),
    xaAirRtW1fU8CopyAvxRoutine(),
    xaAirRtW1fU8CopyRoutine(),
    xaAirRtW1fU8VecCopyRoutine(),
    xaAirRtW1fFbipU8VecCopyRoutine(),
    xaAirRtW1fU8FillRoutine(),
    xaAirRtW1fU8VecFillRoutine(),
    xaAirRtW1fFbipU8VecFillRoutine(),
    xaAirRtW1fU8VecEqRangeRoutine()
  ];
}

