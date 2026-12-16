// [Alien pure view (ts) | 58 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

/** Enforce the foreign-memory capability gate and marshal scalar values. */
// local
function xaAirRtPalFfiScalars(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_sb_cap_val",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_sb_cap_err"],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_ffi_sb_cap_i64",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_sb_cap_err"],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_ffi_trap_msg",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_fatal_str", sym("msg")]
    ],
    [
      sym("routine"),
      "rt_ffi_i64_to_val",
      [[sym("x"), sym("i64")]],
      sym("val"),
      [sym("tailcall"), "rt_i64_to_val", sym("x")]
    ],
    [
      sym("routine"),
      "rt_ffi_u64_to_val",
      [[sym("x"), sym("i64")]],
      sym("val"),
      [sym("tailcall"), "rt_u64_to_val", sym("x")]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_i64",
      [[sym("v"), sym("val")]],
      sym("i64"),
      [sym("tailcall"), "rt_val_to_raw_i64", sym("v")]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_u64",
      [[sym("v"), sym("val")]],
      sym("i64"),
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("v")], sym("tg"), [sym("and"), sym("w"), 7n]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 0n],
          [
            sym("let"),
            [[sym("n"), sym("i64"), [sym("sar"), sym("w"), 3n]]],
            [
              sym("if"),
              [sym("<"), sym("n"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
                [sym("ret"), 0n]
              ]
            ],
            [sym("ret"), sym("n")]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("tg"), 6n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("$x8"),
          [
            sym("obj"),
            [sym("-"), sym("w"), 6n],
            sym("sign"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n],
            sym("nl"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("sign"), 0n], [sym("u>"), sym("nl"), 2n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let"),
            [[sym("u"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym(">"), sym("nl"), 0n],
              [
                sym("let"),
                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24n]]]],
                [sym("set!"), sym("u"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0n]]],
                [
                  sym("if"),
                  [sym("=="), sym("nl"), 2n],
                  [
                    sym("set!"),
                    sym("u"),
                    [
                      sym("or"),
                      sym("u"),
                      [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 4n]], 32n]
                    ]
                  ]
                ]
              ]
            ],
            [sym("ret"), sym("u")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_i32",
      [[sym("v"), sym("val")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("x"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("x"), -2147483648n], [sym(">"), sym("x"), 2147483647n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("ret"), sym("x")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_u32",
      [[sym("v"), sym("val")]],
      sym("i64"),
      [
        sym("$x9"),
        [sym("x"), [sym("call"), "rt_ffi_val_to_u64", sym("v")]],
        [
          sym("if"),
          [sym("u>"), sym("x"), 4294967295n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("ret"), sym("x")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_f64",
      [[sym("v"), sym("val")]],
      sym("f64"),
      [sym("tailcall"), "rt_f64_unbox", sym("v")]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_f32",
      [[sym("v"), sym("val")]],
      sym("f32"),
      [
        sym("let"),
        [[sym("d"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]],
        [sym("ret"), [sym("f64->f32"), sym("d")]]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_bool",
      [[sym("v"), sym("val")]],
      sym("i64"),
      [sym("if"), [sym("=="), [sym("val->i64"), sym("v")], 7n], [sym("ret"), 0n], [sym("ret"), 1n]]
    ],
    [sym("routine"), "rt_ffi_box_f64", [[sym("x"), sym("f64")]], sym("val"), [sym("$x27"), sym("x")]],
    [
      sym("routine"),
      "rt_ffi_bool_to_val",
      [[sym("b"), sym("i64")]],
      sym("val"),
      [
        sym("if"),
        [sym("=="), sym("b"), 0n],
        [sym("ret"), [null]],
        [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n]]
      ]
    ]
  ];
}

/** Marshal C strings and unwind temporary allocations. */
// local
function xaAirRtPalFfiStringsAndCleanup(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_cstr_to_val",
      [[sym("p"), sym("i64")]],
      sym("val"),
      sym("__sb__"),
      [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
      [
        sym("$x9"),
        [sym("n"), 0n, sym("found"), 0n],
        [
          sym("impl"),
          [
            sym("wasm32"),
            [
              sym("let"),
              [[sym("top"), sym("i64"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16n]]],
              [sym("if"), [sym("u>="), sym("p"), sym("top")], sym("__oob__")],
              [
                sym("while"),
                [sym("<"), sym("n"), 16777216n],
                [sym("if"), [sym("u>="), sym("n"), [sym("-"), sym("top"), sym("p")]], sym("__oob__")],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("n")]], 0n]
                    ],
                    0n
                  ],
                  [sym("progn"), [sym("set!"), sym("found"), 1n], [sym("break")]]
                ],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("while"),
              [sym("<"), sym("n"), 16777216n],
              [
                sym("$x11"),
                [sym("u<"), [sym("+"), sym("p"), sym("n")], sym("p")],
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
                [sym("ret"), [null]]
              ],
              [
                sym("if"),
                [
                  sym("=="),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("n")]], 0n]
                  ],
                  0n
                ],
                [sym("progn"), [sym("set!"), sym("found"), 1n], [sym("break")]]
              ],
              [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym("=="), sym("found"), 0n],
          [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_term"]],
          [sym("ret"), [null]]
        ],
        [
          sym("let*"),
          [
            [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]],
            [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")]
          ],
          [sym("ret"), sym("s")]
        ]
      ]
    ]
  ];
}

/** Marshal C byte slices `(ptr, len)` into immutable Alien `str` values with a frameless fast path. */
// local
function xaAirRtPalFfiCbytes(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_cbytes_to_val",
      [[sym("$x7"), sym("p"), sym("n")]],
      sym("val"),
      sym("__sb__"),
      [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("impl"),
        [sym("wasm32"), [sym("tailcall"), "rt_ffi_cbytes_to_val_slow", sym("p"), sym("n")]],
        [
          sym("portable"),
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), sym("p"), 0n],
              [sym("u<="), [sym("-"), sym("n"), 1n], 67108863n],
              [sym("u>="), [sym("+"), sym("p"), sym("n")], sym("p")]
            ],
            [
              sym("$x8"),
              [
                sym("totb"),
                [sym("and"), [sym("+"), sym("n"), 24n], -8n],
                sym("cur"),
                [sym("hp-get")],
                sym("nxt"),
                [sym("+"), sym("cur"), sym("totb")]
              ],
              [
                sym("$x11"),
                [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                [sym("hp-set"), sym("nxt")],
                [
                  sym("let"),
                  [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                  [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n], 8n, sym("n")],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
                  [
                    sym("impl"),
                    [
                      sym("x86-64"),
                      [
                        sym("if"),
                        [sym("u<="), sym("n"), 64n],
                        [
                          sym("tailcall"),
                          "rt_w1f_u8_copy_short",
                          [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                          [sym("+"), sym("cur"), 16n],
                          sym("p"),
                          sym("n")
                        ],
                        [
                          sym("if"),
                          [sym("u<="), sym("n"), 2048n],
                          [
                            sym("tailcall"),
                            "rt_w1f_u8_copy_avx_ret",
                            [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                            [sym("+"), sym("cur"), 16n],
                            sym("p"),
                            sym("n")
                          ],
                          [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                            [sym("i64->ptr"), sym("p")],
                            sym("n")
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("aarch64"),
                      [
                        sym("if"),
                        [sym("u<="), sym("n"), 64n],
                        [
                          sym("tailcall"),
                          "rt_w1f_u8_copy_short",
                          [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                          [sym("+"), sym("cur"), 16n],
                          sym("p"),
                          sym("n")
                        ],
                        [
                          sym("tailcall"),
                          "rt_w1f_u8_copy_avx_ret",
                          [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                          [sym("+"), sym("cur"), 16n],
                          sym("p"),
                          sym("n")
                        ]
                      ]
                    ],
                    [
                      sym("portable"),
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                        [sym("i64->ptr"), sym("p")],
                        sym("n")
                      ]
                    ]
                  ],
                  [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_ffi_cbytes_to_val_slow", sym("p"), sym("n")]
    ],
    [
      sym("routine"),
      "rt_ffi_cbytes_to_val_slow",
      [[sym("$x7"), sym("p"), sym("n")]],
      sym("val"),
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("n"), 0n], [sym(">"), sym("n"), 1073741824n]],
        sym("__oob__")
      ],
      [sym("$x16"), [sym("=="), sym("n"), 0n], "rt_str_alloc", 0n],
      [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
      [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
      [
        sym("let*"),
        [
          [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]],
          [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
        ],
        [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")],
        [sym("ret"), sym("s")]
      ]
    ]
  ];
}

/** Marshal Alien strings into NUL-terminated foreign buffers and unwind LIFO FFI cleanup nodes. */
// local
function xaAirRtPalFfiCstrCleanup(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_val_to_cstr_buf",
      [[sym("v"), sym("val")]],
      sym("i64"),
      [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2n], "rt_ffi_sb_cap_i64"],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), 0n]]
        ],
        [
          sym("$x8"),
          [
            sym("obj"),
            [sym("-"), sym("w"), 2n],
            sym("slen"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n],
            sym("src"),
            [sym("+"), sym("obj"), 16n],
            sym("i"),
            0n
          ],
          [
            sym("$x11"),
            [sym("u>"), sym("slen"), 268435456n],
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), 0n]
          ],
          [
            sym("while"),
            [sym("u<="), [sym("+"), sym("i"), 8n], sym("slen")],
            [
              sym("$x9"),
              [sym("x"), [sym("$x6"), [sym("+"), sym("src"), sym("i")], 0n]],
              [
                sym("$x12"),
                [
                  sym("and"),
                  [sym("and"), [sym("-"), sym("x"), 72340172838076673n], [sym("xor"), sym("x"), -1n]],
                  -9187201950435737472n
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_nul"]],
                  [sym("ret"), 0n]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("slen")],
            [
              sym("$x13"),
              [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("src"), sym("i")]], 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_nul"]],
                [sym("ret"), 0n]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
          [
            sym("if"),
            [sym("u<"), sym("slen"), 1024n],
            [
              sym("$x8"),
              [
                sym("tc"),
                [sym("tc-load"), sym("base")],
                sym("top"),
                [sym("$x6"), [sym("+"), sym("tc"), 70080n], 0n],
                sym("need"),
                [sym("and"), [sym("+"), sym("slen"), 32n], -16n]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("top"), 0n], [sym("u<="), [sym("+"), sym("top"), sym("need")], 2048n]],
                [
                  sym("$x9"),
                  [sym("node"), [sym("$x40"), sym("tc"), 70144n, sym("top")]],
                  [sym("$x3"), [sym("i64->ptr"), sym("node")], 0n, [sym("tc-load"), sym("ffi-cleanup-top")], 8n, 0n],
                  [sym("tc-store"), sym("ffi-cleanup-top"), sym("node")],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 70080n]],
                    0n,
                    [sym("+"), sym("top"), sym("need")]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("slen"), 0n],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), [sym("+"), sym("node"), 16n]],
                      [sym("i64->ptr"), sym("src")],
                      sym("slen")
                    ]
                  ],
                  [sym("$x4"), [sym("i64->ptr"), [sym("$x40"), sym("node"), 16n, sym("slen")]], 0n, 0n],
                  [sym("ret"), [sym("+"), sym("node"), 16n]]
                ]
              ]
            ]
          ],
          [
            sym("$x8"),
            [
              sym("tot"),
              [sym("and"), [sym("$x40"), sym("slen"), 17n, 4095n], -4096n],
              sym("m"),
              [sym("call"), "rt_pal_mmap_anon", sym("tot")]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
            ],
            [
              sym("$x9"),
              [sym("prev"), [sym("tc-load"), sym("ffi-cleanup-top")]],
              [sym("$x3"), [sym("i64->ptr"), sym("m")], 0n, sym("prev"), 8n, sym("tot")],
              [sym("tc-store"), sym("ffi-cleanup-top"), sym("m")]
            ],
            [
              sym("if"),
              [sym(">"), sym("slen"), 0n],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("m"), 16n]],
                [sym("i64->ptr"), sym("src")],
                sym("slen")
              ]
            ],
            [sym("$x4"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 16n], sym("slen")]], 0n, 0n],
            [sym("ret"), [sym("+"), sym("m"), 16n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_cleanup_free_node",
      [[sym("$x7"), sym("node"), sym("sz")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("sz"), 0n],
        [
          sym("let"),
          [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 70080n]],
            0n,
            [sym("-"), sym("node"), [sym("+"), sym("tc"), 70144n]]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("if"),
        [sym("=="), sym("sz"), 1n],
        [
          sym("let"),
          [
            [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
          ],
          [sym("$x3"), sym("np"), 16n, 0n, 24n, 0n, 32n, 0n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 74224n]],
            0n,
            [sym("load"), sym("i64"), sym("np"), 40n]
          ],
          [sym("ret")]
        ]
      ],
      [sym("call-void"), "rt_pal_munmap_raw", sym("node"), sym("sz")]
    ],
    [
      sym("routine"),
      "rt_ffi_cleanup_pop_one",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("cur"), [sym("tc-load"), sym("ffi-cleanup-top")]],
        [
          sym("$x12"),
          sym("cur"),
          [
            sym("$x9"),
            [
              sym("prev"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("sz"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]
            ],
            [sym("tc-store"), sym("ffi-cleanup-top"), sym("prev")],
            [sym("call-void"), "rt_ffi_cleanup_free_node", sym("cur"), sym("sz")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_cleanup_unwind",
      [[sym("target_top"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x9"),
        [sym("cur"), [sym("tc-load"), sym("ffi-cleanup-top")]],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("cur"), 0n], [sym("!="), sym("cur"), sym("target_top")]],
          [
            sym("$x9"),
            [
              sym("prev"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n],
              sym("sz"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]
            ],
            [sym("tc-store"), sym("ffi-cleanup-top"), sym("prev")],
            [sym("call-void"), "rt_ffi_cleanup_free_node", sym("cur"), sym("sz")],
            [sym("set!"), sym("cur"), sym("prev")]
          ]
        ],
        [sym("tc-store"), sym("ffi-cleanup-top"), sym("target_top")]
      ]
    ]
  ];
}

/** Track FFI errors and implement checked pointer arithmetic. */
// local
function xaAirRtPalFfiErrorsAndPointers(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_err_active_add",
      [[sym("delta"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("xadd"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_err_active"]],
            0n,
            sym("delta")
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_set_last_err",
      [[sym("$x7"), sym("msg_ptr"), sym("msg_len")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [
          sym("tc"),
          [sym("tc-load"), sym("base")],
          sym("dst"),
          [sym("+"), sym("tc"), 65536n],
          sym("n"),
          [
            sym("if"),
            [sym("<"), sym("msg_len"), 0n],
            0n,
            [sym("if"), [sym(">"), sym("msg_len"), 1023n], 1023n, sym("msg_len")]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("msg_ptr"), 0n], [sym(">"), sym("n"), 0n]],
          [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("msg_ptr")], sym("n")]
        ],
        [sym("$x4"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("n")]], 0n, 0n],
        [
          sym("$x13"),
          [sym("tc-load"), sym("ffi-last-err")],
          [
            sym("progn"),
            [sym("tc-store"), sym("ffi-last-err"), 1n],
            [sym("call-void"), "rt_lib_err_active_add", 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_clear_last_err",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x12"),
        [sym("tc-load"), sym("ffi-last-err")],
        [
          sym("progn"),
          [sym("tc-store"), sym("ffi-last-err"), 0n],
          [sym("call-void"), "rt_lib_err_active_add", -1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_set_last_err_val",
      [[sym("v"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("v")], sym("tg"), [sym("and"), sym("w"), 7n]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [
            sym("$x8"),
            [
              sym("obj"),
              [sym("-"), sym("w"), 2n],
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
            ],
            [sym("call-void"), "rt_ffi_set_last_err", [sym("+"), sym("obj"), 16n], sym("slen")],
            [sym("ret")]
          ]
        ],
        [
          sym("$x8"),
          [
            sym("fb"),
            [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_ffi_generic_err"]], 2n],
            sym("fblen"),
            [sym("$x6"), sym("fb"), 8n]
          ],
          [sym("call-void"), "rt_ffi_set_last_err", [sym("+"), sym("fb"), 16n], sym("fblen")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_set_last_err_val_h",
      [[sym("v"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_ffi_handle_poison_busy"],
      [sym("call-void"), "rt_ffi_set_last_err_val", sym("v")]
    ],
    [
      sym("routine"),
      "rt_ffi_ptr_add_raw",
      [[sym("$x7"), sym("p"), sym("off")]],
      sym("i64"),
      [
        sym("$x11"),
        [sym("=="), sym("p"), 0n],
        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
        [sym("ret"), 0n]
      ],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [
            sym("let"),
            [[sym("top"), sym("i64"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16n]]],
            [
              sym("$x11"),
              [
                sym("or"),
                [sym("u>"), sym("p"), sym("top")],
                [sym("and"), [sym(">="), sym("off"), 0n], [sym("u>"), sym("off"), [sym("-"), sym("top"), sym("p")]]],
                [sym("and"), [sym("<"), sym("off"), 0n], [sym("u>"), [sym("-"), 0n, sym("off")], sym("p")]]
              ],
              [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [
        sym("$x9"),
        [sym("res"), [sym("+"), sym("p"), sym("off")]],
        [
          sym("$x11"),
          [sym("and"), [sym(">="), sym("off"), 0n], [sym("u<"), sym("res"), sym("p")]],
          [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
          [sym("ret"), 0n]
        ],
        [
          sym("$x11"),
          [sym("and"), [sym("<"), sym("off"), 0n], [sym("u>"), sym("res"), sym("p")]],
          [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
          [sym("ret"), 0n]
        ],
        [sym("ret"), sym("res")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_null_ptr",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("i64->val"), 0n]]
    ],
    [
      sym("routine"),
      "rt_ffi_ptr_null_p",
      [[sym("pv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("$x8"),
        [sym("w"), [sym("val->i64"), sym("pv")], sym("tg"), [sym("and"), sym("w"), 7n]],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("tg"), 0n], [sym("!="), sym("tg"), 6n]],
          [sym("tailcall"), "rt_err_not_num_val"]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("w"), 0n], [sym("true")], [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_ptr_add",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("val"),
      [
        sym("impl"),
        [sym("wasm32"), [sym("progn")]],
        [
          sym("portable"),
          [
            sym("$x9"),
            [sym("wp"), [sym("val->i64"), sym("pv")], sym("wo"), [sym("val->i64"), sym("offv")]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
                [sym(">"), sym("wp"), 0n]
              ],
              [
                sym("$x9"),
                [sym("sum"), [sym("+"), sym("wp"), sym("wo")]],
                [
                  sym("$x14"),
                  [
                    sym("and"),
                    [sym(">="), sym("sum"), 0n],
                    [
                      sym("if"),
                      [sym(">="), sym("wo"), 0n],
                      [sym(">="), sym("sum"), sym("wp")],
                      [sym("<="), sym("sum"), sym("wp")]
                    ]
                  ],
                  [sym("i64->val"), sym("sum")]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("off"),
          [sym("call"), "rt_ffi_val_to_i64", sym("offv")],
          sym("res"),
          [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]
        ],
        [sym("tailcall"), "rt_ffi_u64_to_val", sym("res")]
      ]
    ]
  ];
}

/** Read and write foreign byte buffers and decode foreign strings. */
// local
function xaAirRtPalFfiBytesAndStrings(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_read_bytes",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("impl"),
        [sym("wasm32"), [sym("tailcall"), "rt_ffi_read_bytes_slow", sym("pv"), sym("nv")]],
        [
          sym("portable"),
          [
            sym("$x9"),
            [sym("wp"), [sym("val->i64"), sym("pv")], sym("wn"), [sym("val->i64"), sym("nv")]],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wn")], 7n], 0n],
                [sym(">"), sym("wp"), 0n],
                [sym("u<="), sym("wn"), 2147483648n]
              ],
              [
                sym("$x8"),
                [
                  sym("p"),
                  [sym("shr"), sym("wp"), 3n],
                  sym("n"),
                  [sym("shr"), sym("wn"), 3n],
                  sym("totb"),
                  [sym("and"), [sym("+"), sym("n"), 23n], -8n],
                  sym("cur"),
                  [sym("hp-get")],
                  sym("nxt"),
                  [sym("+"), sym("cur"), sym("totb")]
                ],
                [
                  sym("$x11"),
                  [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                  [sym("hp-set"), sym("nxt")],
                  [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n], 8n, sym("n")],
                    [
                      sym("$x11"),
                      [sym(">"), sym("n"), 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
                      [
                        sym("impl"),
                        [
                          sym("x86-64"),
                          [
                            sym("if"),
                            [sym("u<="), sym("n"), 64n],
                            [
                              sym("tailcall"),
                              "rt_w1f_u8_copy_short",
                              [sym("i64->val"), [sym("or"), sym("cur"), 5n]],
                              [sym("+"), sym("cur"), 16n],
                              sym("p"),
                              sym("n")
                            ],
                            [
                              sym("if"),
                              [sym("u<="), sym("n"), 2048n],
                              [
                                sym("tailcall"),
                                "rt_w1f_u8_copy_avx_ret",
                                [sym("i64->val"), [sym("or"), sym("cur"), 5n]],
                                [sym("+"), sym("cur"), 16n],
                                sym("p"),
                                sym("n")
                              ],
                              [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                                [sym("i64->ptr"), sym("p")],
                                sym("n")
                              ]
                            ]
                          ]
                        ],
                        [
                          sym("aarch64"),
                          [
                            sym("if"),
                            [sym("u<="), sym("n"), 64n],
                            [
                              sym("tailcall"),
                              "rt_w1f_u8_copy_short",
                              [sym("i64->val"), [sym("or"), sym("cur"), 5n]],
                              [sym("+"), sym("cur"), 16n],
                              sym("p"),
                              sym("n")
                            ],
                            [
                              sym("tailcall"),
                              "rt_w1f_u8_copy_avx_ret",
                              [sym("i64->val"), [sym("or"), sym("cur"), 5n]],
                              [sym("+"), sym("cur"), 16n],
                              sym("p"),
                              sym("n")
                            ]
                          ]
                        ],
                        [
                          sym("portable"),
                          [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                            [sym("i64->ptr"), sym("p")],
                            sym("n")
                          ]
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5n]]]
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_ffi_read_bytes_slow", sym("pv"), sym("nv")]
    ],
    [
      sym("routine"),
      "rt_ffi_write_bytes",
      [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("b"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("impl"),
        [sym("wasm32"), [sym("tailcall"), "rt_ffi_write_bytes_slow", sym("pv"), sym("capv"), sym("b")]],
        [
          sym("portable"),
          [
            sym("$x9"),
            [
              sym("wp"),
              [sym("val->i64"), sym("pv")],
              sym("wc"),
              [sym("val->i64"), sym("capv")],
              sym("wb"),
              [sym("val->i64"), sym("b")]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wc")], 7n], 0n],
                [sym(">"), sym("wp"), 0n],
                [sym("u<="), sym("wc"), 2147483648n]
              ],
              [
                sym("$x9"),
                [sym("tg"), [sym("and"), sym("wb"), 7n]],
                [
                  sym("if"),
                  [sym("=="), sym("tg"), 2n],
                  [
                    sym("$x8"),
                    [
                      sym("obj"),
                      [sym("-"), sym("wb"), 2n],
                      sym("n"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
                    ],
                    [
                      sym("$x16"),
                      [sym("u<="), sym("n"), [sym("shr"), sym("wc"), 3n]],
                      "rt_ffi_memcpy_raw",
                      [sym("shr"), sym("wp"), 3n],
                      [sym("+"), sym("obj"), 16n],
                      sym("n")
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tg"), 5n],
                    [
                      sym("$x8"),
                      [
                        sym("obj"),
                        [sym("-"), sym("wb"), 5n],
                        sym("hdr"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("hdr"), 248n], 248n],
                        [
                          sym("let"),
                          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]],
                          [
                            sym("$x16"),
                            [sym("u<="), sym("n"), [sym("shr"), sym("wc"), 3n]],
                            "rt_ffi_memcpy_raw",
                            [sym("shr"), sym("wp"), 3n],
                            [sym("+"), sym("obj"), 16n],
                            sym("n")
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
      [sym("tailcall"), "rt_ffi_write_bytes_slow", sym("pv"), sym("capv"), sym("b")]
    ],
    [
      sym("routine"),
      "rt_ffi_read_str",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("impl"),
        [sym("wasm32"), [sym("tailcall"), "rt_ffi_read_str_slow", sym("pv"), sym("nv")]],
        [
          sym("portable"),
          [
            sym("$x9"),
            [sym("wp"), [sym("val->i64"), sym("pv")], sym("wn"), [sym("val->i64"), sym("nv")]],
            [
              sym("$x11"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wn")], 7n], 0n],
                [sym(">"), sym("wp"), 0n],
                [sym("u<="), sym("wn"), 536870912n]
              ],
              [sym("$x13"), sym("wn"), [sym("ret"), [sym("data"), "rt_d_empty"]]],
              [
                sym("$x8"),
                [
                  sym("p"),
                  [sym("shr"), sym("wp"), 3n],
                  sym("n"),
                  [sym("shr"), sym("wn"), 3n],
                  sym("totb"),
                  [sym("and"), [sym("+"), sym("n"), 24n], -8n],
                  sym("cur"),
                  [sym("hp-get")],
                  sym("nxt"),
                  [sym("+"), sym("cur"), sym("totb")]
                ],
                [
                  sym("$x11"),
                  [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                  [sym("hp-set"), sym("nxt")],
                  [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n], 8n, sym("n")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
                    [
                      sym("impl"),
                      [
                        sym("x86-64"),
                        [
                          sym("if"),
                          [sym("u<="), sym("n"), 64n],
                          [
                            sym("tailcall"),
                            "rt_w1f_u8_copy_short",
                            [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                            [sym("+"), sym("cur"), 16n],
                            sym("p"),
                            sym("n")
                          ],
                          [
                            sym("if"),
                            [sym("u<="), sym("n"), 2048n],
                            [
                              sym("tailcall"),
                              "rt_w1f_u8_copy_avx_ret",
                              [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                              [sym("+"), sym("cur"), 16n],
                              sym("p"),
                              sym("n")
                            ],
                            [
                              sym("memcpy"),
                              [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                              [sym("i64->ptr"), sym("p")],
                              sym("n")
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("aarch64"),
                        [
                          sym("if"),
                          [sym("u<="), sym("n"), 64n],
                          [
                            sym("tailcall"),
                            "rt_w1f_u8_copy_short",
                            [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                            [sym("+"), sym("cur"), 16n],
                            sym("p"),
                            sym("n")
                          ],
                          [
                            sym("tailcall"),
                            "rt_w1f_u8_copy_avx_ret",
                            [sym("i64->val"), [sym("or"), sym("cur"), 2n]],
                            [sym("+"), sym("cur"), 16n],
                            sym("p"),
                            sym("n")
                          ]
                        ]
                      ],
                      [
                        sym("portable"),
                        [
                          sym("memcpy"),
                          [sym("i64->ptr"), [sym("+"), sym("cur"), 16n]],
                          [sym("i64->ptr"), sym("p")],
                          sym("n")
                        ]
                      ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2n]]]
                  ]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_ffi_read_str_slow", sym("pv"), sym("nv")]
    ],
    [
      sym("routine"),
      "rt_ffi_read_cstr",
      [[sym("pv"), sym("val")], [sym("maxv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("max_n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("maxv")]
        ],
        [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret"), [null]]],
        [sym("if"), [sym("<"), sym("max_n"), 0n], sym("__oob__")],
        [
          sym("$x9"),
          [
            sym("lim"),
            [sym("if"), [sym(">"), sym("max_n"), 16777216n], 16777216n, sym("max_n")],
            sym("top"),
            0n,
            sym("n"),
            0n,
            sym("found"),
            0n
          ],
          [
            sym("impl"),
            [
              sym("wasm32"),
              [sym("set!"), sym("top"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16n]],
              [sym("if"), [sym("u>"), sym("p"), sym("top")], sym("__oob__")]
            ],
            [sym("portable"), [sym("progn")]]
          ],
          [
            sym("while"),
            [sym("<"), sym("n"), sym("lim")],
            [
              sym("$x9"),
              [sym("addr"), [sym("+"), sym("p"), sym("n")]],
              [
                sym("$x11"),
                [sym("and"), [sym(">"), sym("n"), 0n], [sym("u<"), sym("addr"), sym("p")]],
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
                [sym("ret"), [null]]
              ],
              [
                sym("impl"),
                [sym("wasm32"), [sym("if"), [sym("u>="), sym("addr"), sym("top")], sym("__oob__")]],
                [sym("portable"), [sym("progn")]]
              ],
              [
                sym("$x13"),
                [sym("$x5"), [sym("i64->ptr"), sym("addr")], 0n],
                [sym("progn"), [sym("set!"), sym("found"), 1n], [sym("break")]]
              ]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
          ],
          [
            sym("$x11"),
            [sym("=="), sym("found"), 0n],
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_term"]],
            [sym("ret"), [null]]
          ],
          [
            sym("let*"),
            [
              [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]],
              [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
            ],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")]
            ],
            [sym("ret"), sym("s")]
          ]
        ]
      ]
    ]
  ];
}

/** Cold slow paths for rt_ffi_read_bytes, rt_ffi_write_bytes, and rt_ffi_read_str. */
// local
function xaAirRtPalFfiBytesSlow(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_read_bytes_slow",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
        ],
        [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [sym("if"), [sym(">"), sym("n"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]],
        [
          sym("let*"),
          [
            [
              sym("$x2"),
              sym("totb"),
              [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 7n], -8n],
              sym("raw"),
              [sym("call"), "rt_alloc", sym("totb")]
            ],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
          ],
          [sym("$x3"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n], 8n, sym("n")],
          [
            sym("$x11"),
            [sym(">"), sym("n"), 0n],
            [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
            [
              sym("impl"),
              [
                sym("aarch64"),
                [sym("call"), "rt_ffi_memcpy_raw", [sym("+"), sym("raw"), 16n], sym("p"), sym("n")]
              ],
              [
                sym("portable"),
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("raw"), 16n]],
                  [sym("i64->ptr"), sym("p")],
                  sym("n")
                ]
              ]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_bytes_slow",
      [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("b"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("cap"),
          [sym("call"), "rt_ffi_val_to_i64", sym("capv")]
        ],
        [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
        [
          sym("$x8"),
          [sym("w"), [sym("val->i64"), sym("b")], sym("tg"), [sym("and"), sym("w"), 7n]],
          [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("$x8"),
              [
                sym("obj"),
                [sym("-"), sym("w"), 5n],
                sym("hdr"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]
              ],
              [
                sym("$x11"),
                [sym("!="), [sym("and"), sym("hdr"), 248n], 248n],
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_not_u8v_or_str"]],
                [sym("ret"), [null]]
              ],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("cap"), 0n], [sym("u>"), sym("n"), sym("cap")]],
                  sym("__oob__")
                ],
                [
                  sym("$x11"),
                  [sym(">"), sym("n"), 0n],
                  [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), sym("p")],
                    [sym("i64->ptr"), [sym("+"), sym("obj"), 16n]],
                    sym("n")
                  ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
              ]
            ]
          ],
          [
            sym("$x11"),
            [sym("!="), sym("tg"), 2n],
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_not_u8v_or_str"]],
            [sym("ret"), [null]]
          ],
          [
            sym("$x8"),
            [
              sym("obj"),
              [sym("-"), sym("w"), 2n],
              sym("n"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("cap"), 0n], [sym("u>"), sym("n"), sym("cap")]],
              sym("__oob__")
            ],
            [
              sym("$x11"),
              [sym(">"), sym("n"), 0n],
              [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
              [
                sym("memcpy"),
                [sym("i64->ptr"), sym("p")],
                [sym("i64->ptr"), [sym("+"), sym("obj"), 16n]],
                sym("n")
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_str_slow",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
        ],
        [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [sym("if"), [sym(">"), sym("n"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]],
        [
          sym("let*"),
          [
            [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]],
            [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("impl"),
              [sym("aarch64"), [sym("call"), "rt_ffi_memcpy_raw", sym("dst"), sym("p"), sym("n")]],
              [
                sym("portable"),
                [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")]
              ]
            ]
          ],
          [sym("ret"), sym("s")]
        ]
      ]
    ]
  ];
}

/** Look up interned symbol `el` in a small `(sym . val)` alist via pointer `eq`, returning `el` unchanged on miss. */
// local
function xaAirRtAlistVal(el: unknown, ps: unknown): unknown {
  if ((ps === null)) {
    return el;
  } else if (al_eq(el, head(head(ps)))) {
    return tail(head(ps));
  } else {
    return xaAirRtAlistVal(el, tail(ps));
  }
}

/** Reverse proper list `xs` onto improper or proper tail `tail` in one tail-recursive pass. */
// local
function xaAirRtRevTail(xs: unknown, tail_2: unknown): unknown {
  if ((xs === null)) {
    return tail_2;
  } else {
    return xaAirRtRevTail(tail(xs), cons(head(xs), tail_2));
  }
}

/**
 * Single-pass explicit-stack substitution for a single `(k . v)` pair with `pending` and `done` kept in registers
 * (1 cons + 1 pointer `eq` per atom; zero stack-frame re-boxing, zero map allocation).
 */
// local
function xaAirRtSub1Walk(pending: unknown, done: unknown, stk: unknown, k: unknown, v: unknown): unknown {
  if ((!pairp(pending))) {
    const built = xaAirRtRevTail(done, (al_eq(pending, k) ? v : pending));
    if ((stk === null)) {
      return built;
    } else {
      const up = head(stk);
      return xaAirRtSub1Walk(head(up), cons(built, tail(up)), tail(stk), k, v);
    }
  } else if (pairp(head(pending))) {
    return xaAirRtSub1Walk(head(pending), null, cons(cons(tail(pending), done), stk), k, v);
  } else {
    const el = head(pending);
    return xaAirRtSub1Walk(tail(pending), cons((al_eq(el, k) ? v : el), done), stk, k, v);
  }
}

/** Single-pass explicit-stack substitution for 2 `(k . v)` pairs kept in registers (zero alist/symbolp/map overhead). */
// local
function xaAirRtSub2Walk(pending: unknown, done: unknown, stk: unknown, k1: unknown, v1: unknown, k2: unknown, v2: unknown): unknown {
  if ((!pairp(pending))) {
    const tail_2 = (al_eq(pending, k1) ? v1 : (al_eq(pending, k2) ? v2 : pending));
    const built = xaAirRtRevTail(done, tail_2);
    if ((stk === null)) {
      return built;
    } else {
      const up = head(stk);
      return xaAirRtSub2Walk(head(up), cons(built, tail(up)), tail(stk), k1, v1, k2, v2);
    }
  } else if (pairp(head(pending))) {
    return xaAirRtSub2Walk(head(pending), null, cons(cons(tail(pending), done), stk), k1, v1, k2, v2);
  } else {
    const el = head(pending);
    const nel = (al_eq(el, k1) ? v1 : (al_eq(el, k2) ? v2 : el));
    return xaAirRtSub2Walk(tail(pending), cons(nel, done), stk, k1, v1, k2, v2);
  }
}

/** Single-pass explicit-stack substitution for 3 `(k . v)` pairs kept in registers (zero alist/symbolp/map overhead). */
// local
function xaAirRtSub3Walk(pending: unknown, done: unknown, stk: unknown, k1: unknown, v1: unknown, k2: unknown, v2: unknown, k3: unknown, v3: unknown): unknown {
  if ((!pairp(pending))) {
    const tail_2 = (al_eq(pending, k1) ? v1 : (al_eq(pending, k2) ? v2 : (al_eq(pending, k3) ? v3 : pending)));
    const built = xaAirRtRevTail(done, tail_2);
    if ((stk === null)) {
      return built;
    } else {
      const up = head(stk);
      return xaAirRtSub3Walk(head(up), cons(built, tail(up)), tail(stk), k1, v1, k2, v2, k3, v3);
    }
  } else if (pairp(head(pending))) {
    return xaAirRtSub3Walk(head(pending), null, cons(cons(tail(pending), done), stk), k1, v1, k2, v2, k3, v3);
  } else {
    const el = head(pending);
    const nel = (al_eq(el, k1) ? v1 : (al_eq(el, k2) ? v2 : (al_eq(el, k3) ? v3 : el)));
    return xaAirRtSub3Walk(tail(pending), cons(nel, done), stk, k1, v1, k2, v2, k3, v3);
  }
}

/**
 * Single-pass explicit-stack tree substitution over `(sym . val)` alist `ps` via pointer `eq` with `pending`/`done`
 * in registers. Handles both proper lists and improper (dotted) pairs without recursing into substituted values.
 */
// local
function xaAirRtSubWalk(pending: unknown, done: unknown, stk: unknown, ps: unknown): unknown {
  if ((!pairp(pending))) {
    const tail_2 = (((!(pending === null)) && symbolp(pending)) ? xaAirRtAlistVal(pending, ps) : pending);
    const built = xaAirRtRevTail(done, tail_2);
    if ((stk === null)) {
      return built;
    } else {
      const up = head(stk);
      return xaAirRtSubWalk(head(up), cons(built, tail(up)), tail(stk), ps);
    }
  } else if (pairp(head(pending))) {
    return xaAirRtSubWalk(head(pending), null, cons(cons(tail(pending), done), stk), ps);
  } else {
    const el = head(pending);
    const nel = (((!(el === null)) && symbolp(el)) ? xaAirRtAlistVal(el, ps) : el);
    return xaAirRtSubWalk(tail(pending), cons(nel, done), stk, ps);
  }
}

/**
 * Substitute every `(sym . val)` pair in `pairs` throughout `form` in a single pass (last-wins on duplicate keys).
 * Non-symbol or `nil` keys are ignored across all arities so proper list terminators and integer literals stay intact.
 */
export function xaAirRtPalFfiSub(form: unknown, pairs: unknown): unknown {
  if ((pairs === null)) {
    return form;
  } else if ((!pairp(form))) {
    if (((!(form === null)) && symbolp(form))) {
      return xaAirRtAlistVal(form, reverse(pairs));
    } else {
      return form;
    }
  } else if ((tail(pairs) === null)) {
    const p1 = head(pairs);
    const k1 = head(p1);
    if (((!(k1 === null)) && symbolp(k1))) {
      return xaAirRtSub1Walk(form, null, null, k1, tail(p1));
    } else {
      return form;
    }
  } else if ((tail(tail(pairs)) === null)) {
    const p1 = head(pairs);
    const p2 = head(tail(pairs));
    const k1 = head(p1);
    const k2 = head(p2);
    if (((!(k1 === null)) && symbolp(k1) && (!(k2 === null)) && symbolp(k2))) {
      return xaAirRtSub2Walk(form, null, null, k2, tail(p2), k1, tail(p1));
    } else {
      return xaAirRtSubWalk(form, null, null, reverse(pairs));
    }
  } else if ((tail(tail(tail(pairs))) === null)) {
    const p1 = head(pairs);
    const p2 = head(tail(pairs));
    const p3 = head(tail(tail(pairs)));
    const k1 = head(p1);
    const k2 = head(p2);
    const k3 = head(p3);
    if (((!(k1 === null)) &&
      symbolp(k1) &&
      (!(k2 === null)) &&
      symbolp(k2) &&
      (!(k3 === null)) &&
      symbolp(k3))) {
      return xaAirRtSub3Walk(form, null, null, k3, tail(p3), k2, tail(p2), k1, tail(p1));
    } else {
      return xaAirRtSubWalk(form, null, null, reverse(pairs));
    }
  } else {
    return xaAirRtSubWalk(form, null, null, reverse(pairs));
  }
}

/** Pair parallel lists `keys` and `vals` into a `(sym . val)` alist in last-wins order for `xa-air-rt-sub-walk`. */
// local
function xaAirRtZipAlist(keys: unknown, vals: unknown, acc: unknown): unknown {
  if (((keys === null) || (vals === null))) {
    return acc;
  } else {
    return xaAirRtZipAlist(tail(keys), tail(vals), cons(cons(head(keys), head(vals)), acc));
  }
}

/**
 * Instantiate `tmpl` once per value row in `rows` by substituting `keys` -> row values in a single pass (last-wins).
 * A row with one extra leading `routine` tag before a string routine name drops that tag so `sync-doc-links`
 * indexes `(routine "<name>"` without colliding with a legitimate `routine` value; mismatched arity fails closed.
 */
export function xaAirRtSubRows(tmpl: unknown, keys: unknown, rows: unknown, acc: unknown): unknown {
  if ((rows === null)) {
    return reverse(acc);
  } else {
    const r0 = head(rows);
    const klen = al_len(keys);
    const vals = (
      (pairp(r0) &&
        al_eq(head(r0), sym("routine")) &&
        pairp(tail(r0)) &&
        stringp(head(tail(r0))) &&
        (al_len(tail(r0)) === klen))
        ? tail(r0)
        : r0
    );
    if ((!(al_len(vals) === klen))) {
      throw new Error("xa-air-rt-sub-rows: row arity mismatch");
    } else {
      const built = ((klen === 0n) ? tmpl : ((!pairp(tmpl)) ? (
        ((!(tmpl === null)) && symbolp(tmpl))
          ? xaAirRtAlistVal(tmpl, xaAirRtZipAlist(keys, vals, null))
          : tmpl
      ) : ((klen === 1n) ? (() => {
        const k1 = head(keys);
        if (((!(k1 === null)) && symbolp(k1))) {
          return xaAirRtSub1Walk(tmpl, null, null, k1, head(vals));
        } else {
          return tmpl;
        }
      })() : ((klen === 2n) ? (() => {
        const k1 = head(keys);
        const k2 = nth(1n, keys);
        if (((!(k1 === null)) && symbolp(k1) && (!(k2 === null)) && symbolp(k2))) {
          return xaAirRtSub2Walk(tmpl, null, null, k2, nth(1n, vals), k1, head(vals));
        } else {
          return xaAirRtSubWalk(tmpl, null, null, xaAirRtZipAlist(keys, vals, null));
        }
      })() : ((klen === 3n) ? (() => {
        const k1 = head(keys);
        const k2 = nth(1n, keys);
        const k3 = nth(2n, keys);
        if (((!(k1 === null)) &&
          symbolp(k1) &&
          (!(k2 === null)) &&
          symbolp(k2) &&
          (!(k3 === null)) &&
          symbolp(k3))) {
          return xaAirRtSub3Walk(tmpl, null, null, k3, nth(2n, vals), k2, nth(1n, vals), k1, head(vals));
        } else {
          return xaAirRtSubWalk(tmpl, null, null, xaAirRtZipAlist(keys, vals, null));
        }
      })() : xaAirRtSubWalk(tmpl, null, null, xaAirRtZipAlist(keys, vals, null)))))));
      return xaAirRtSubRows(tmpl, keys, tail(rows), cons(built, acc));
    }
  }
}

/** Specialized 4-key register-passed walker for `xa-air-rt-pal-ffi-expand` (`__SB__`, `__NUL__`, `__OOB__`, `__OVF__`). */
// local
function xaAirRtFfiExpWalk(pending: unknown, done: unknown, stk: unknown, sb: unknown, nul: unknown, oob: unknown, ovf: unknown): unknown {
  if ((!pairp(pending))) {
    const tail_2 = (al_eq(pending, sym("__sb__")) ? sb : (al_eq(pending, sym("__nul__")) ? nul : (al_eq(pending, sym("__oob__")) ? oob : (al_eq(pending, sym("__ovf__")) ? ovf : pending))));
    const built = xaAirRtRevTail(done, tail_2);
    if ((stk === null)) {
      return built;
    } else {
      const up = head(stk);
      return xaAirRtFfiExpWalk(head(up), cons(built, tail(up)), tail(stk), sb, nul, oob, ovf);
    }
  } else if (pairp(head(pending))) {
    return xaAirRtFfiExpWalk(head(pending), null, cons(cons(tail(pending), done), stk), sb, nul, oob, ovf);
  } else {
    const el = head(pending);
    const nel = (al_eq(el, sym("__sb__")) ? sb : (al_eq(el, sym("__nul__")) ? nul : (al_eq(el, sym("__oob__")) ? oob : (al_eq(el, sym("__ovf__")) ? ovf : el))));
    return xaAirRtFfiExpWalk(tail(pending), cons(nel, done), stk, sb, nul, oob, ovf);
  }
}

/** Expand repeated sandbox-gate and FFI trap shorthands across a routine bundle. */
export function xaAirRtPalFfiExpand(forms: unknown): unknown {
  const sb = [
    sym("if"),
    [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
    [sym("tailcall"), "rt_ffi_sb_cap_val"]
  ];
  const nul = [
    sym("progn"),
    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
    [sym("ret"), [null]]
  ];
  const oob = [
    sym("progn"),
    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
    [sym("ret"), [null]]
  ];
  const ovf = [
    sym("progn"),
    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
    [sym("ret"), [null]]
  ];
  if (pairp(forms)) {
    return xaAirRtFfiExpWalk(forms, null, null, sb, nul, oob, ovf);
  } else if (al_eq(forms, sym("__sb__"))) {
    return sb;
  } else if (al_eq(forms, sym("__nul__"))) {
    return nul;
  } else if (al_eq(forms, sym("__oob__"))) {
    return oob;
  } else if (al_eq(forms, sym("__ovf__"))) {
    return ovf;
  } else {
    return forms;
  }
}

/** Build scalar FFI read/write routines from a quoted spec table `((r|w|ru|wu name sz fast slow) ...)`. */
// local
function xaAirRtPalFfiScalarList(specs: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    const sp = head(specs);
    const kd = head(sp);
    const tmpl = (al_eq(kd, sym("r")) ? [
      sym("routine"),
      sym("__nm__"),
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      sym("__sb__"),
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              sym("__fast__")
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), sym("__sz__")],
        sym("__slow__")
      ]
    ] : (al_eq(kd, sym("ru")) ? [
      sym("routine"),
      sym("__nm__"),
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("progn"), [sym("call-void"), "rt_ffi_sb_cap_val"], [sym("ret"), [sym("f"), 0.0]]]
      ],
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              sym("__fast__")
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("addr"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [sym("f"), 0.0]]
          ]
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), sym("__sz__")],
        sym("__slow__")
      ]
    ] : (al_eq(kd, sym("wu")) ? [
      sym("routine"),
      sym("__nm__"),
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("x"), sym("f64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      sym("__sb__"),
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              sym("__fast__")
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), sym("__sz__")],
        sym("__slow__")
      ]
    ] : [
      sym("routine"),
      sym("__nm__"),
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      sym("__sb__"),
      sym("__fast__"),
      sym("__slow__")
    ])));
    const r = xaAirRtPalFfiSub(tmpl, [
      cons(sym("__nm__"), nth(1n, sp)),
      cons(sym("__sz__"), nth(2n, sp)),
      cons(sym("__fast__"), nth(3n, sp)),
      cons(sym("__slow__"), nth(4n, sp))
    ]);
    return xaAirRtPalFfiScalarList(tail(specs), cons(r, acc));
  }
}

/** Build a bulk foreign-to/from-typed-vector routine for 8-byte element subtag (`err-fn` nil => read, non-nil => write). */
// local
function xaAirRtPalFfiVecRw(name: unknown, sub: unknown, errFn: unknown): unknown {
  return xaAirRtPalFfiSub((
    (errFn === null)
      ? [
        sym("routine"),
        sym("__nm__"),
        [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        sym("__sb__"),
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
            [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
          ],
          [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
          [sym("if"), [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 33554432n]], sym("__oob__")],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3n]]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("n"), 3n]]],
              [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("pp"),
              0n,
              [sym("or"), [sym("shl"), sym("totb"), 8n], sym("__sub__")]
            ],
            [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [
                sym("impl"),
                [
                  sym("aarch64"),
                  [
                    sym("call"),
                    "rt_ffi_memcpy_raw",
                    [sym("+"), sym("raw"), 16n],
                    sym("p"),
                    [sym("shl"), sym("n"), 3n]
                  ]
                ],
                [
                  sym("portable"),
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), sym("raw"), 16n]],
                    [sym("i64->ptr"), sym("p")],
                    [sym("shl"), sym("n"), 3n]
                  ]
                ]
              ]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
          ]
        ]
      ]
      : [
        sym("routine"),
        sym("__nm__"),
        [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        sym("__sb__"),
        [
          sym("let*"),
          [
            [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
            [sym("cap"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
          ],
          [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("w"), 7n], 5n],
              [sym("tailcall"), sym("__err__"), sym("w")]
            ],
            [
              sym("let*"),
              [
                [sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]],
                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("hdr"), 248n], sym("__sub__")],
                [sym("tailcall"), sym("__err__"), sym("w")]
              ],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("cap"), 0n], [sym("u>"), sym("n"), sym("cap")]],
                  sym("__oob__")
                ],
                [
                  sym("if"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("progn"),
                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3n]],
                    [
                      sym("impl"),
                      [
                        sym("aarch64"),
                        [sym("call"), "rt_ffi_memcpy_raw", sym("p"), [sym("+"), sym("ov"), 16n], [sym("shl"), sym("n"), 3n]]
                      ],
                      [
                        sym("portable"),
                        [
                          sym("memcpy"),
                          [sym("i64->ptr"), sym("p")],
                          [sym("i64->ptr"), [sym("+"), sym("ov"), 16n]],
                          [sym("shl"), sym("n"), 3n]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
              ]
            ]
          ]
        ]
      ]
  ), [cons(sym("__nm__"), name), cons(sym("__sub__"), sub), cons(sym("__err__"), errFn)]);
}

/** Fixed-width scalar FFI reads/writes (i64, f64, i64-fx, i32, u32). */
// local
function xaAirRtPalFfiWideScalars(): unknown {
  return xaAirRtPalFfiScalarList([
    [
      sym("r"),
      "rt_ffi_read_i64",
      8n,
      [
        sym("let*"),
        [
          [
            sym("x"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]
          ],
          [sym("s"), sym("i64"), [sym("shl"), sym("x"), 3n]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("sar"), sym("s"), 3n], sym("x")],
          [sym("ret"), [sym("i64->val"), sym("s")]]
        ],
        [sym("tailcall"), "rt_i64_to_val", sym("x")]
      ],
      [
        sym("let"),
        [[sym("x"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n]]],
        [sym("tailcall"), "rt_ffi_i64_to_val", sym("x")]
      ]
    ],
    [
      sym("w"),
      "rt_ffi_write_i64",
      8n,
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wv")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]],
                  0n,
                  [sym("sar"), sym("wv"), 3n]
                ],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), 8n],
        [
          sym("let"),
          [[sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n, sym("x")],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("ru"),
      "rt_ffi_read_f64_u",
      8n,
      [sym("ret"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]],
      [sym("ret"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0n]]
    ],
    [
      sym("wu"),
      "rt_ffi_write_f64_u",
      8n,
      [
        sym("progn"),
        [sym("store"), sym("f64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n, sym("x")],
        [sym("ret"), [null]]
      ],
      [
        sym("progn"),
        [sym("store"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0n, sym("x")],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("w"),
      "rt_ffi_write_f64",
      8n,
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              [
                sym("let"),
                [[sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]],
                [sym("store"), sym("f64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n, sym("x")],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), 8n],
        [
          sym("let"),
          [[sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]],
          [sym("store"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0n, sym("x")],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("r"),
      "rt_ffi_read_i64_fx",
      8n,
      [
        sym("let*"),
        [
          [
            sym("x"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]
          ],
          [sym("s"), sym("i64"), [sym("shl"), sym("x"), 3n]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("sar"), sym("s"), 3n], sym("x")],
          [sym("ret"), [sym("i64->val"), sym("s")]]
        ],
        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
        [sym("ret"), [null]]
      ],
      [
        sym("let*"),
        [
          [sym("x"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n]],
          [sym("s"), sym("i64"), [sym("shl"), sym("x"), 3n]]
        ],
        [sym("if"), [sym("!="), [sym("sar"), sym("s"), 3n], sym("x")], sym("__ovf__")],
        [sym("ret"), [sym("i64->val"), sym("s")]]
      ]
    ],
    [
      sym("r"),
      "rt_ffi_read_u16",
      2n,
      [
        sym("let"),
        [
          [
            sym("w"),
            sym("i16"),
            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("w")], 3n]]]
      ],
      [
        sym("let"),
        [[sym("w"), sym("i16"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("addr")], 0n]]],
        [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("w")], 3n]]]
      ]
    ],
    [
      sym("w"),
      "rt_ffi_write_u16",
      2n,
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wv")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [
              [sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]],
              [sym("iv"), sym("i64"), [sym("sar"), sym("wv"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ],
                [sym("u<="), sym("iv"), 65535n]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i16"),
                  [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]],
                  0n,
                  [sym("trunc"), sym("i16"), sym("iv")]
                ],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
          [sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), 2n],
        [sym("if"), [sym("or"), [sym("<"), sym("x"), 0n], [sym(">"), sym("x"), 65535n]], sym("__ovf__")],
        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("addr")], 0n, [sym("trunc"), sym("i16"), sym("x")]],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("r"),
      "rt_ffi_read_u64",
      8n,
      [
        sym("let"),
        [
          [
            sym("x"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("u<"), sym("x"), 1152921504606846976n],
          [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3n]]]
        ],
        [sym("tailcall"), "rt_u64_to_val", sym("x")]
      ],
      [
        sym("tailcall"),
        "rt_ffi_u64_to_val",
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n]
      ]
    ],
    [
      sym("r"),
      "rt_ffi_read_i32",
      4n,
      [
        sym("let"),
        [
          [
            sym("w"),
            sym("i32"),
            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("sext"), sym("i64"), sym("w")], 3n]]]
      ],
      [
        sym("let"),
        [[sym("w"), sym("i32"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0n]]],
        [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("sext"), sym("i64"), sym("w")], 3n]]]
      ]
    ],
    [
      sym("r"),
      "rt_ffi_read_u32",
      4n,
      [
        sym("let"),
        [
          [
            sym("w"),
            sym("i32"),
            [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("w")], 3n]]]
      ],
      [
        sym("let"),
        [[sym("w"), sym("i32"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0n]]],
        [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("w")], 3n]]]
      ]
    ],
    [
      sym("w"),
      "rt_ffi_write_i32",
      4n,
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wv")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [
              [sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]],
              [sym("iv"), sym("i64"), [sym("sar"), sym("wv"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ],
                [sym("u<="), [sym("+"), sym("iv"), 2147483648n], 6442450943n]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]],
                  0n,
                  [sym("trunc"), sym("i32"), sym("iv")]
                ],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
          [sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), 4n],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("x"), -2147483648n], [sym(">"), sym("x"), 4294967295n]],
          sym("__ovf__")
        ],
        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0n, [sym("trunc"), sym("i32"), sym("x")]],
        [sym("ret"), [null]]
      ]
    ]
  ], [
    [
      sym("routine"),
      "rt_ffi_read_f64",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_f64_box", [sym("call"), "rt_ffi_read_f64_u", sym("pv"), sym("offv")]]
    ],
    [
      sym("routine"),
      "rt_ffi_err_int_ovf",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
      [sym("ret"), [null]]
    ]
  ]);
}

/**
 * Secret key storage outside the moving GC heap: a page-aligned anonymous mapping excluded from core dumps and
 * dropped from fork children, plus a wipe that the optimizer can never merge, sink or delete.
 */
// local
function xaAirRtPalFfiSecretMemory(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_secret_alloc",
      [[sym("nv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [sym("n"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")], sym("lk"), 0n],
        [
          sym("$x11"),
          [sym("<"), sym("n"), 0n],
          [sym("$x10"), sym("n"), [sym("-"), 0n, sym("n")], sym("lk"), 1n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [
          sym("$x8"),
          [
            sym("sz"),
            [sym("and"), [sym("+"), sym("n"), 4095n], -4096n],
            sym("m"),
            [sym("call"), "rt_pal_mmap_anon", sym("sz")]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
          ],
          [sym("call"), "rt_pal_madvise", sym("m"), sym("sz"), 16n],
          [sym("call"), "rt_pal_madvise", sym("m"), sym("sz"), 18n],
          [
            sym("$x12"),
            sym("lk"),
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), sym("m")],
              0n,
              [sym("call"), "rt_pal_mlock", sym("m"), sym("sz")]
            ]
          ],
          [sym("tailcall"), "rt_ffi_u64_to_val", sym("m")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_zeroize",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x8"),
        [
          sym("d"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
        ],
        [sym("if"), [sym("=="), sym("d"), 0n], sym("__nul__")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [
          sym("$x11"),
          [sym(">"), sym("n"), 0n],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [
                sym("and"),
                [sym("<"), sym("i"), sym("n")],
                [sym("!="), [sym("and"), [sym("+"), sym("d"), sym("i")], 7n], 0n]
              ],
              [
                sym("store-rel"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("d"), sym("i")]],
                0n,
                [sym("trunc"), sym("i8"), 0n]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("i"), 8n], sym("n")],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("d"), sym("i")]], 0n, 0n],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("store-rel"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("d"), sym("i")]],
                0n,
                [sym("trunc"), sym("i8"), 0n]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("fence")]
        ],
        [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
      ]
    ]
  ];
}

/** Read and write foreign u8 values and provide byte copy and fill. */
// local
function xaAirRtPalFfiByteMemory(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_read_u8",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [sym("wp"), [sym("val->i64"), sym("pv")], sym("wo"), [sym("val->i64"), sym("offv")]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("$x9"),
            [sym("sum"), [sym("+"), sym("wp"), sym("wo")]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              [
                sym("let"),
                [[sym("b"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]]],
                [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3n]]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("off"),
          [sym("call"), "rt_ffi_val_to_i64", sym("offv")],
          sym("addr"),
          [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [
          sym("let"),
          [[sym("b"), sym("i8"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr")], 0n]]],
          [sym("ret"), [sym("i64->val"), [sym("shl"), [sym("zext"), sym("i64"), sym("b")], 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_u8",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("bv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("wo"),
          [sym("val->i64"), sym("offv")],
          sym("wb"),
          [sym("val->i64"), sym("bv")]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wb")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("$x9"),
            [sym("sum"), [sym("+"), sym("wp"), sym("wo")], sym("bi"), [sym("sar"), sym("wb"), 3n]],
            [
              sym("$x11"),
              [
                sym("and"),
                [
                  sym("and"),
                  [sym(">"), sym("sum"), 0n],
                  [
                    sym("if"),
                    [sym(">="), sym("wo"), 0n],
                    [sym(">="), sym("sum"), sym("wp")],
                    [sym("<="), sym("sum"), sym("wp")]
                  ]
                ],
                [sym("and"), [sym(">="), sym("bi"), 0n], [sym("<="), sym("bi"), 255n]]
              ],
              [sym("$x4"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n, sym("bi")],
              [sym("ret"), [null]]
            ]
          ]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("off"),
          [sym("call"), "rt_ffi_val_to_i64", sym("offv")],
          sym("addr"),
          [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")],
          sym("bi"),
          [sym("call"), "rt_ffi_val_to_i64", sym("bv")]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("if"), [sym("or"), [sym("<"), sym("bi"), 0n], [sym(">"), sym("bi"), 255n]], sym("__ovf__")],
        [sym("$x4"), [sym("i64->ptr"), sym("addr")], 0n, sym("bi")],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_memcpy",
      [[sym("dstv"), sym("val")], [sym("srcv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("wd"),
          [sym("val->i64"), sym("dstv")],
          sym("ws"),
          [sym("val->i64"), sym("srcv")],
          sym("wn"),
          [sym("val->i64"), sym("nv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), [sym("or"), [sym("or"), sym("wd"), sym("ws")], sym("wn")], 7n], 0n],
            [sym("<="), sym("wd"), 0n],
            [sym("<="), sym("ws"), 0n],
            [sym("u>"), sym("wn"), 2147483648n]
          ],
          "rt_ffi_memcpy_slow",
          sym("dstv"),
          sym("srcv"),
          sym("nv")
        ],
        [
          sym("tailcall"),
          "rt_ffi_memcpy_raw",
          [sym("shr"), sym("wd"), 3n],
          [sym("shr"), sym("ws"), 3n],
          [sym("shr"), sym("wn"), 3n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_memset",
      [[sym("dstv"), sym("val")], [sym("bv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("impl"),
        [sym("wasm32"), [sym("tailcall"), "rt_ffi_memset_slow", sym("dstv"), sym("bv"), sym("nv")]],
        [
          sym("portable"),
          [
            sym("$x9"),
            [
              sym("wd"),
              [sym("val->i64"), sym("dstv")],
              sym("wb"),
              [sym("val->i64"), sym("bv")],
              sym("wn"),
              [sym("val->i64"), sym("nv")]
            ],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("!="), [sym("and"), [sym("or"), [sym("or"), sym("wd"), sym("wb")], sym("wn")], 7n], 0n],
                [sym("<="), sym("wd"), 0n],
                [sym("u>"), sym("wb"), 2040n],
                [sym("u>"), sym("wn"), 2147483648n]
              ],
              "rt_ffi_memset_slow",
              sym("dstv"),
              sym("bv"),
              sym("nv")
            ],
            [sym("$x13"), sym("wn"), [sym("ret"), sym("nv")]],
            [
              sym("$x9"),
              [
                sym("d"),
                [sym("shr"), sym("wd"), 3n],
                sym("b"),
                [sym("shr"), sym("wb"), 3n],
                sym("n"),
                [sym("shr"), sym("wn"), 3n]
              ],
              [
                sym("if"),
                [sym("u<="), sym("n"), 128n],
                [sym("tailcall"), "rt_w1f_u8_fill_short", sym("nv"), sym("d"), sym("b"), sym("n")],
                [sym("tailcall"), "rt_w1f_u8_fill_avx_ret", sym("nv"), sym("d"), sym("b"), sym("n")]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_memset_slow",
      [[sym("dstv"), sym("val")], [sym("bv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("d"),
          [sym("call"), "rt_ffi_val_to_u64", sym("dstv")],
          sym("bi"),
          [sym("call"), "rt_ffi_val_to_i64", sym("bv")],
          sym("n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
        ],
        [sym("if"), [sym("=="), sym("d"), 0n], sym("__nul__")],
        [sym("if"), [sym("or"), [sym("<"), sym("bi"), 0n], [sym(">"), sym("bi"), 255n]], sym("__ovf__")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [
          sym("$x11"),
          [sym(">"), sym("n"), 0n],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
          [
            sym("if"),
            [sym("u>"), sym("n"), 128n],
            [sym("call-void"), "rt_w1f_u8_fill_avx", sym("d"), sym("bi"), sym("n")],
            [sym("memset"), [sym("i64->ptr"), sym("d")], [sym("trunc"), sym("i8"), sym("bi")], sym("n")]
          ]
        ],
        [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
      ]
    ]
  ];
}

/** Copy foreign f64 and i64 arrays to and from runtime vectors. */
// local
function xaAirRtPalFfiF64Vectors(): unknown {
  return cons(
    xaAirRtPalFfiVecRw("rt_ffi_read_f64_vec", 56n, null),
    append(
      [
        [
          sym("routine"),
          "rt_ffi_read_f64_vec_into",
          [[sym("dstv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          sym("__sb__"),
          [
            sym("let"),
            [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dstv")]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("wd"), 7n], 5n],
              [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
            ],
            [
              sym("let*"),
              [
                [sym("ov"), sym("i64"), [sym("-"), sym("wd"), 5n]],
                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("hdr"), 248n], 56n],
                [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
              ],
              [
                sym("let*"),
                [
                  [sym("nchk"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                  [sym("dlen0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("nchk"), 0n], [sym("!="), sym("nchk"), sym("dlen0")]],
                  sym("__oob__")
                ]
              ],
              [sym("tailcall"), "rt_ffi_read_f64_vec", sym("pv"), sym("nv")]
            ]
          ]
        ],
        [
          sym("routine"),
          "rt_fbip_ffi_read_f64_vec_into",
          [[sym("dstv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          sym("__sb__"),
          [
            sym("let"),
            [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dstv")]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("wd"), 7n], 5n],
              [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
            ],
            [
              sym("let*"),
              [
                [sym("ov"), sym("i64"), [sym("-"), sym("wd"), 5n]],
                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("hdr"), 248n], 56n],
                [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wd")]
              ],
              [
                sym("let*"),
                [
                  [sym("nchk"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                  [
                    sym("dlen0"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 5n]], 8n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("nchk"), 0n], [sym("!="), sym("nchk"), sym("dlen0")]],
                  sym("__oob__")
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                  [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
                  [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                  [sym("lo"), sym("i64"), [sym("select"), [sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("or"), [sym("u<"), sym("ov"), sym("lo")], [sym("u>="), sym("ov"), sym("ne")]],
                    [
                      sym("or"),
                      [sym("!="), sym("ab"), 0n],
                      [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                      [
                        sym("and"),
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 0n],
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 3n]
                      ],
                      [sym("u<"), sym("ov"), [sym("tc-load"), sym("old-start")]],
                      [sym("u>="), sym("ov"), [sym("tc-load"), sym("old-bump")]]
                    ]
                  ],
                  [sym("tailcall"), "rt_ffi_read_f64_vec", sym("pv"), sym("nv")]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                  [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
                  [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]
                ],
                [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("n"), 0n], [sym("!="), sym("n"), sym("dlen")]],
                  sym("__oob__")
                ],
                [
                  sym("if"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("progn"),
                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3n]],
                    [
                      sym("impl"),
                      [
                        sym("aarch64"),
                        [sym("call"), "rt_ffi_memcpy_raw", [sym("+"), sym("ov"), 16n], sym("p"), [sym("shl"), sym("n"), 3n]]
                      ],
                      [
                        sym("portable"),
                        [
                          sym("memcpy"),
                          [sym("i64->ptr"), [sym("+"), sym("ov"), 16n]],
                          [sym("i64->ptr"), sym("p")],
                          [sym("shl"), sym("n"), 3n]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("ret"), sym("dstv")]
              ]
            ]
          ]
        ]
      ],
      [
        xaAirRtPalFfiVecRw("rt_ffi_write_f64_vec", 56n, "rt_w1d_err_not_f64v_val"),
        xaAirRtPalFfiVecRw("rt_ffi_read_i64_vec", 136n, null),
        xaAirRtPalFfiVecRw("rt_ffi_write_i64_vec", 136n, "rt_w1d_err_not_i64v_val")
      ]
    )
  );
}

/** Shared NEON (AArch64) and scalar fallback tails for rt_pal_f64_dot_{avx,sse}. */
// local
function xaAirRtPalFfiDotTail(): unknown {
  return [
    [
      sym("__a64__"),
      sym("aarch64"),
      [
        sym("let"),
        [
          [sym("a0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("b0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("a1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("b1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("a2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("b2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("a3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("b3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("ca"), sym("ptr"), sym("pa")],
          [sym("cb"), sym("ptr"), sym("pb")],
          [sym("k"), sym("i64"), 0n],
          [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
          [sym("res"), sym("f64"), [sym("f"), 0.0]]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("lim16")],
          [
            sym("set!"),
            sym("a0"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n],
              sym("a0")
            ]
          ],
          [
            sym("set!"),
            sym("b0"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n],
              sym("b0")
            ]
          ],
          [
            sym("set!"),
            sym("a1"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 32n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 32n],
              sym("a1")
            ]
          ],
          [
            sym("set!"),
            sym("b1"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 48n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 48n],
              sym("b1")
            ]
          ],
          [
            sym("set!"),
            sym("a2"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 64n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 64n],
              sym("a2")
            ]
          ],
          [
            sym("set!"),
            sym("b2"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 80n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 80n],
              sym("b2")
            ]
          ],
          [
            sym("set!"),
            sym("a3"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 96n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 96n],
              sym("a3")
            ]
          ],
          [
            sym("set!"),
            sym("b3"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 112n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 112n],
              sym("b3")
            ]
          ],
          [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128n]],
          [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
        ],
        [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a1")]],
        [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b1")]],
        [sym("set!"), sym("a2"), [sym("vadd"), sym("a2"), sym("a3")]],
        [sym("set!"), sym("b2"), [sym("vadd"), sym("b2"), sym("b3")]],
        [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a2")]],
        [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b2")]],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
          [
            sym("set!"),
            sym("a0"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n],
              sym("a0")
            ]
          ],
          [
            sym("set!"),
            sym("b0"),
            [
              sym("vfma"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n],
              sym("b0")
            ]
          ],
          [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
          [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
        ],
        [
          sym("let"),
          [[sym("x"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("a0"), sym("b0")]]],
          [
            sym("if"),
            [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("x"),
                [
                  sym("vadd"),
                  sym("x"),
                  [
                    sym("vmul"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                  ]
                ]
              ],
              [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
              [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
            ]
          ],
          [
            sym("set!"),
            sym("res"),
            [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0n], [sym("vget"), sym("f64"), sym("x"), 1n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("k"), sym("m")],
            [
              sym("set!"),
              sym("res"),
              [
                sym("fadd"),
                sym("res"),
                [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
              ]
            ]
          ]
        ],
        [sym("ret"), sym("res")]
      ]
    ],
    [
      sym("__port__"),
      sym("portable"),
      [
        sym("let"),
        [
          [sym("ca"), sym("ptr"), sym("pa")],
          [sym("cb"), sym("ptr"), sym("pb")],
          [sym("k"), sym("i64"), 0n],
          [sym("res"), sym("f64"), [sym("f"), 0.0]]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("m")],
          [
            sym("set!"),
            sym("res"),
            [
              sym("fadd"),
              sym("res"),
              [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
            ]
          ],
          [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 8n]],
          [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 8n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ],
        [sym("ret"), sym("res")]
      ]
    ]
  ];
}

/** Supply the AVX2 and NEON variants of the foreign f64 dot kernel. */
// local
function xaAirRtPalFfiDotAvx(): unknown {
  return xaAirRtPalFfiSub([[
    sym("routine"),
    "rt_pal_f64_dot_avx",
    [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
    sym("->"),
    [sym("f64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let"),
          [
            [sym("y0"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("y1"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("y2"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("y3"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("ca"), sym("ptr"), sym("pa")],
            [sym("cb"), sym("ptr"), sym("pb")],
            [sym("k"), sym("i64"), 0n],
            [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
            [sym("lim32"), sym("i64"), [sym("and"), sym("m"), -32n]],
            [sym("res"), sym("f64"), [sym("f"), 0.0]]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("lim32")],
            [
              sym("set!"),
              sym("y0"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n],
                sym("y0")
              ]
            ],
            [
              sym("set!"),
              sym("y1"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 32n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 32n],
                sym("y1")
              ]
            ],
            [
              sym("set!"),
              sym("y2"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 64n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 64n],
                sym("y2")
              ]
            ],
            [
              sym("set!"),
              sym("y3"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 96n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 96n],
                sym("y3")
              ]
            ],
            [
              sym("set!"),
              sym("y0"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 128n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 128n],
                sym("y0")
              ]
            ],
            [
              sym("set!"),
              sym("y1"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 160n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 160n],
                sym("y1")
              ]
            ],
            [
              sym("set!"),
              sym("y2"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 192n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 192n],
                sym("y2")
              ]
            ],
            [
              sym("set!"),
              sym("y3"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 224n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 224n],
                sym("y3")
              ]
            ],
            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 256n]],
            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 256n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 32n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("k"), sym("lim16")],
            [
              sym("progn"),
              [
                sym("set!"),
                sym("y0"),
                [
                  sym("vfma"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n],
                  sym("y0")
                ]
              ],
              [
                sym("set!"),
                sym("y1"),
                [
                  sym("vfma"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 32n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 32n],
                  sym("y1")
                ]
              ],
              [
                sym("set!"),
                sym("y2"),
                [
                  sym("vfma"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 64n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 64n],
                  sym("y2")
                ]
              ],
              [
                sym("set!"),
                sym("y3"),
                [
                  sym("vfma"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 96n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 96n],
                  sym("y3")
                ]
              ],
              [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128n]],
              [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128n]],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
            ]
          ],
          [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y1")]],
          [sym("set!"), sym("y2"), [sym("vadd"), sym("y2"), sym("y3")]],
          [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y2")]],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
            [
              sym("set!"),
              sym("y0"),
              [
                sym("vfma"),
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n],
                [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n],
                sym("y0")
              ]
            ],
            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
          ],
          [
            sym("let*"),
            [
              [
                sym("hi"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("y0"), 1n]
              ],
              [
                sym("lo"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("y0"), 0n]
              ]
            ],
            [sym("vzeroupper")],
            [
              sym("let"),
              [[sym("x"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("lo"), sym("hi")]]],
              [
                sym("if"),
                [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                [
                  sym("progn"),
                  [
                    sym("set!"),
                    sym("x"),
                    [
                      sym("vadd"),
                      sym("x"),
                      [
                        sym("vmul"),
                        [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                        [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                  [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                ]
              ],
              [
                sym("set!"),
                sym("res"),
                [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0n], [sym("vget"), sym("f64"), sym("x"), 1n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("k"), sym("m")],
                [
                  sym("set!"),
                  sym("res"),
                  [
                    sym("fadd"),
                    sym("res"),
                    [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
                  ]
                ]
              ]
            ]
          ],
          [sym("ret"), sym("res")]
        ]
      ],
      sym("__a64__"),
      sym("__port__")
    ]
  ]], xaAirRtPalFfiDotTail());
}

/** Supply the SSE and portable variants of the foreign f64 dot kernel. */
// local
function xaAirRtPalFfiDotSse(): unknown {
  return xaAirRtPalFfiSub([
    [
      sym("routine"),
      "rt_pal_f64_dot_sse",
      [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [
              [sym("x0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("x1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("x2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("x3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("ca"), sym("ptr"), sym("pa")],
              [sym("cb"), sym("ptr"), sym("pb")],
              [sym("k"), sym("i64"), 0n],
              [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8n]],
              [sym("res"), sym("f64"), [sym("f"), 0.0]]
            ],
            [
              sym("while"),
              [sym("<"), sym("k"), sym("lim8")],
              [
                sym("set!"),
                sym("x0"),
                [
                  sym("vadd"),
                  sym("x0"),
                  [
                    sym("vmul"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("x1"),
                [
                  sym("vadd"),
                  sym("x1"),
                  [
                    sym("vmul"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("x2"),
                [
                  sym("vadd"),
                  sym("x2"),
                  [
                    sym("vmul"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 32n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 32n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("x3"),
                [
                  sym("vadd"),
                  sym("x3"),
                  [
                    sym("vmul"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 48n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 48n]
                  ]
                ]
              ],
              [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
              [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
            ],
            [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x1")]],
            [sym("set!"), sym("x2"), [sym("vadd"), sym("x2"), sym("x3")]],
            [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x2")]],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
              [
                sym("set!"),
                sym("x0"),
                [
                  sym("vadd"),
                  sym("x0"),
                  [
                    sym("vmul"),
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                  ]
                ]
              ],
              [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
              [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
            ],
            [
              sym("set!"),
              sym("res"),
              [sym("fadd"), [sym("vget"), sym("f64"), sym("x0"), 0n], [sym("vget"), sym("f64"), sym("x0"), 1n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("k"), sym("m")],
              [
                sym("set!"),
                sym("res"),
                [
                  sym("fadd"),
                  sym("res"),
                  [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
                ]
              ]
            ],
            [sym("ret"), sym("res")]
          ]
        ],
        sym("__a64__"),
        sym("__port__")
      ]
    ]
  ], xaAirRtPalFfiDotTail());
}

/** Shared NEON (AArch64) and scalar fallback tails for rt_pal_f64_dot_norm_{avx,sse}. */
// local
function xaAirRtPalFfiDotNormTail(): unknown {
  return [
    [
      sym("__a64__"),
      sym("aarch64"),
      [
        sym("let"),
        [
          [sym("d0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("d1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("d2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("d3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("n0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("n1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("n2"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("n3"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
          [sym("ca"), sym("ptr"), sym("pa")],
          [sym("cb"), sym("ptr"), sym("pb")],
          [sym("k"), sym("i64"), 0n],
          [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8n]],
          [sym("dres"), sym("f64"), [sym("f"), 0.0]],
          [sym("nres"), sym("f64"), [sym("f"), 0.0]]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("lim8")],
          [
            sym("let"),
            [
              [
                sym("vb0"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
              ]
            ],
            [
              sym("set!"),
              sym("d0"),
              [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n], sym("vb0"), sym("d0")]
            ],
            [sym("set!"), sym("n0"), [sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
          ],
          [
            sym("let"),
            [
              [
                sym("vb1"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n]
              ]
            ],
            [
              sym("set!"),
              sym("d1"),
              [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n], sym("vb1"), sym("d1")]
            ],
            [sym("set!"), sym("n1"), [sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
          ],
          [
            sym("let"),
            [
              [
                sym("vb2"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 32n]
              ]
            ],
            [
              sym("set!"),
              sym("d2"),
              [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 32n], sym("vb2"), sym("d2")]
            ],
            [sym("set!"), sym("n2"), [sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
          ],
          [
            sym("let"),
            [
              [
                sym("vb3"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 48n]
              ]
            ],
            [
              sym("set!"),
              sym("d3"),
              [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 48n], sym("vb3"), sym("d3")]
            ],
            [sym("set!"), sym("n3"), [sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
          ],
          [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
          [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
        ],
        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d1")]],
        [sym("set!"), sym("d2"), [sym("vadd"), sym("d2"), sym("d3")]],
        [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d2")]],
        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n1")]],
        [sym("set!"), sym("n2"), [sym("vadd"), sym("n2"), sym("n3")]],
        [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n2")]],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
          [
            sym("let"),
            [
              [
                sym("vb"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
              ]
            ],
            [
              sym("set!"),
              sym("d0"),
              [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n], sym("vb"), sym("d0")]
            ],
            [sym("set!"), sym("n0"), [sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
          ],
          [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
          [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
        ],
        [
          sym("set!"),
          sym("dres"),
          [sym("fadd"), [sym("vget"), sym("f64"), sym("d0"), 0n], [sym("vget"), sym("f64"), sym("d0"), 1n]]
        ],
        [
          sym("set!"),
          sym("nres"),
          [sym("fadd"), [sym("vget"), sym("f64"), sym("n0"), 0n], [sym("vget"), sym("f64"), sym("n0"), 1n]]
        ],
        [
          sym("if"),
          [sym("<"), sym("k"), sym("m")],
          [
            sym("let"),
            [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0n]]],
            [
              sym("set!"),
              sym("dres"),
              [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], sym("sb")]]
            ],
            [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
          ]
        ],
        [sym("ret"), sym("dres"), sym("nres")]
      ]
    ],
    [
      sym("__port__"),
      sym("portable"),
      [
        sym("let"),
        [
          [sym("ca"), sym("ptr"), sym("pa")],
          [sym("cb"), sym("ptr"), sym("pb")],
          [sym("k"), sym("i64"), 0n],
          [sym("dres"), sym("f64"), [sym("f"), 0.0]],
          [sym("nres"), sym("f64"), [sym("f"), 0.0]]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("m")],
          [
            sym("let"),
            [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0n]]],
            [
              sym("set!"),
              sym("dres"),
              [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], sym("sb")]]
            ],
            [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
          ],
          [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 8n]],
          [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 8n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ],
        [sym("ret"), sym("dres"), sym("nres")]
      ]
    ]
  ];
}

/**
 * Single-pass AVX2+FMA3 (x86-64) / NEON (AArch64) fused dot(a,b) and norm2(b) kernel (m >= 4).
 * Loads b[i] once into vector registers and drives 4 independent FMA chains for dot and 4 for norm2.
 * Win64 allocates only xmm0..xmm5, too few for those eight live 256-bit accumulators, so it runs the 4-chain
 * rt_pal_f64_dot_avx twice (dot(a,b), then dot(b,b)): same lane split and summation order, bit-identical results.
 */
// local
function xaAirRtPalFfiDotNormAvx(): unknown {
  return xaAirRtPalFfiSub([[
    sym("routine"),
    "rt_pal_f64_dot_norm_avx",
    [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
    sym("->"),
    [sym("f64"), sym("f64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("x86-64-pc-windows-msvc"),
        [
          sym("let"),
          [
            [sym("dres"), sym("f64"), [sym("call"), "rt_pal_f64_dot_avx", sym("pa"), sym("pb"), sym("m")]],
            [sym("nres"), sym("f64"), [sym("call"), "rt_pal_f64_dot_avx", sym("pb"), sym("pb"), sym("m")]]
          ],
          [sym("ret"), sym("dres"), sym("nres")]
        ]
      ],
      [
        sym("x86-64"),
        [
          sym("let"),
          [
            [sym("d0"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("d1"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("d2"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("d3"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("n0"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("n1"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("n2"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("n3"), [sym("vec"), sym("f64"), 4n], [sym("vzero"), [sym("vec"), sym("f64"), 4n]]],
            [sym("ca"), sym("ptr"), sym("pa")],
            [sym("cb"), sym("ptr"), sym("pb")],
            [sym("k"), sym("i64"), 0n],
            [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
            [sym("dres"), sym("f64"), [sym("f"), 0.0]],
            [sym("nres"), sym("f64"), [sym("f"), 0.0]]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("lim16")],
            [
              sym("let"),
              [
                [
                  sym("vb0"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n]
                ]
              ],
              [
                sym("set!"),
                sym("d0"),
                [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n], sym("vb0"), sym("d0")]
              ],
              [sym("set!"), sym("n0"), [sym("vfma"), sym("vb0"), sym("vb0"), sym("n0")]]
            ],
            [
              sym("let"),
              [
                [
                  sym("vb1"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 32n]
                ]
              ],
              [
                sym("set!"),
                sym("d1"),
                [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 32n], sym("vb1"), sym("d1")]
              ],
              [sym("set!"), sym("n1"), [sym("vfma"), sym("vb1"), sym("vb1"), sym("n1")]]
            ],
            [
              sym("let"),
              [
                [
                  sym("vb2"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 64n]
                ]
              ],
              [
                sym("set!"),
                sym("d2"),
                [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 64n], sym("vb2"), sym("d2")]
              ],
              [sym("set!"), sym("n2"), [sym("vfma"), sym("vb2"), sym("vb2"), sym("n2")]]
            ],
            [
              sym("let"),
              [
                [
                  sym("vb3"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 96n]
                ]
              ],
              [
                sym("set!"),
                sym("d3"),
                [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 96n], sym("vb3"), sym("d3")]
              ],
              [sym("set!"), sym("n3"), [sym("vfma"), sym("vb3"), sym("vb3"), sym("n3")]]
            ],
            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 128n]],
            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 128n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
          ],
          [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d1")]],
          [sym("set!"), sym("d2"), [sym("vadd"), sym("d2"), sym("d3")]],
          [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d2")]],
          [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n1")]],
          [sym("set!"), sym("n2"), [sym("vadd"), sym("n2"), sym("n3")]],
          [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n2")]],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
            [
              sym("let"),
              [
                [
                  sym("vb"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n]
                ]
              ],
              [
                sym("set!"),
                sym("d0"),
                [sym("vfma"), [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n], sym("vb"), sym("d0")]
              ],
              [sym("set!"), sym("n0"), [sym("vfma"), sym("vb"), sym("vb"), sym("n0")]]
            ],
            [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
            [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
          ],
          [
            sym("let*"),
            [
              [
                sym("dhi"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("d0"), 1n]
              ],
              [
                sym("dlo"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("d0"), 0n]
              ],
              [
                sym("nhi"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("n0"), 1n]
              ],
              [
                sym("nlo"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("n0"), 0n]
              ]
            ],
            [sym("vzeroupper")],
            [
              sym("let"),
              [
                [sym("dx"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("dlo"), sym("dhi")]],
                [sym("nx"), [sym("vec"), sym("f64"), 2n], [sym("vadd"), sym("nlo"), sym("nhi")]]
              ],
              [
                sym("if"),
                [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
                [
                  sym("let"),
                  [
                    [
                      sym("vb"),
                      [sym("vec"), sym("f64"), 2n],
                      [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("dx"),
                    [
                      sym("vadd"),
                      sym("dx"),
                      [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n], sym("vb")]
                    ]
                  ],
                  [sym("set!"), sym("nx"), [sym("vadd"), sym("nx"), [sym("vmul"), sym("vb"), sym("vb")]]],
                  [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                  [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
                ]
              ],
              [
                sym("set!"),
                sym("dres"),
                [sym("fadd"), [sym("vget"), sym("f64"), sym("dx"), 0n], [sym("vget"), sym("f64"), sym("dx"), 1n]]
              ],
              [
                sym("set!"),
                sym("nres"),
                [sym("fadd"), [sym("vget"), sym("f64"), sym("nx"), 0n], [sym("vget"), sym("f64"), sym("nx"), 1n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("k"), sym("m")],
                [
                  sym("let"),
                  [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0n]]],
                  [
                    sym("set!"),
                    sym("dres"),
                    [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], sym("sb")]]
                  ],
                  [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
                ]
              ]
            ]
          ],
          [sym("ret"), sym("dres"), sym("nres")]
        ]
      ],
      sym("__a64__"),
      sym("__port__")
    ]
  ]], xaAirRtPalFfiDotNormTail());
}

/** Supply the SSE and portable fused dot and norm kernel and its result boxing. */
// local
function xaAirRtPalFfiDotNormSse(): unknown {
  return xaAirRtPalFfiSub([
    [
      sym("routine"),
      "rt_pal_f64_dot_norm_sse",
      [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]],
      sym("->"),
      [sym("f64"), sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [
              [sym("d0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("d1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("n0"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("n1"), [sym("vec"), sym("f64"), 2n], [sym("vzero"), [sym("vec"), sym("f64"), 2n]]],
              [sym("ca"), sym("ptr"), sym("pa")],
              [sym("cb"), sym("ptr"), sym("pb")],
              [sym("k"), sym("i64"), 0n],
              [sym("lim4"), sym("i64"), [sym("and"), sym("m"), -4n]],
              [sym("dres"), sym("f64"), [sym("f"), 0.0]],
              [sym("nres"), sym("f64"), [sym("f"), 0.0]]
            ],
            [
              sym("while"),
              [sym("<"), sym("k"), sym("lim4")],
              [
                sym("let"),
                [
                  [
                    sym("vb0"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                  ]
                ],
                [
                  sym("set!"),
                  sym("d0"),
                  [
                    sym("vadd"),
                    sym("d0"),
                    [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n], sym("vb0")]
                  ]
                ],
                [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), [sym("vmul"), sym("vb0"), sym("vb0")]]]
              ],
              [
                sym("let"),
                [
                  [
                    sym("vb1"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n]
                  ]
                ],
                [
                  sym("set!"),
                  sym("d1"),
                  [
                    sym("vadd"),
                    sym("d1"),
                    [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n], sym("vb1")]
                  ]
                ],
                [sym("set!"), sym("n1"), [sym("vadd"), sym("n1"), [sym("vmul"), sym("vb1"), sym("vb1")]]]
              ],
              [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
              [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
            ],
            [sym("set!"), sym("d0"), [sym("vadd"), sym("d0"), sym("d1")]],
            [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), sym("n1")]],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
              [
                sym("let"),
                [
                  [
                    sym("vb"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                  ]
                ],
                [
                  sym("set!"),
                  sym("d0"),
                  [
                    sym("vadd"),
                    sym("d0"),
                    [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n], sym("vb")]
                  ]
                ],
                [sym("set!"), sym("n0"), [sym("vadd"), sym("n0"), [sym("vmul"), sym("vb"), sym("vb")]]],
                [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 16n]],
                [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 16n]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
              ]
            ],
            [
              sym("set!"),
              sym("dres"),
              [sym("fadd"), [sym("vget"), sym("f64"), sym("d0"), 0n], [sym("vget"), sym("f64"), sym("d0"), 1n]]
            ],
            [
              sym("set!"),
              sym("nres"),
              [sym("fadd"), [sym("vget"), sym("f64"), sym("n0"), 0n], [sym("vget"), sym("f64"), sym("n0"), 1n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("k"), sym("m")],
              [
                sym("let"),
                [[sym("sb"), sym("f64"), [sym("load"), sym("f64"), sym("cb"), 0n]]],
                [
                  sym("set!"),
                  sym("dres"),
                  [sym("fadd"), sym("dres"), [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], sym("sb")]]
                ],
                [sym("set!"), sym("nres"), [sym("fadd"), sym("nres"), [sym("fmul"), sym("sb"), sym("sb")]]]
              ]
            ],
            [sym("ret"), sym("dres"), sym("nres")]
          ]
        ],
        sym("__a64__"),
        sym("__port__")
      ]
    ],
    [
      sym("routine"),
      "rt_pal_f64_box2",
      [[sym("x"), sym("f64")], [sym("y"), sym("f64")]],
      sym("->"),
      [sym("val"), sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [[sym("cur"), sym("i64"), [sym("hp-get")]], [sym("nxt"), sym("i64"), [sym("+"), sym("cur"), 32n]]],
        [
          sym("if"),
          [sym("u<="), sym("nxt"), [sym("hl-get")]],
          [
            sym("progn"),
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
              [sym("store"), sym("i64"), sym("pp"), 0n, 4312n],
              [sym("store"), sym("f64"), sym("pp"), 8n, sym("x")],
              [sym("store"), sym("i64"), sym("pp"), 16n, 4312n],
              [sym("store"), sym("f64"), sym("pp"), 24n, sym("y")],
              [
                sym("ret"),
                [sym("i64->val"), [sym("or"), sym("cur"), 5n]],
                [sym("i64->val"), [sym("or"), [sym("+"), sym("cur"), 16n], 5n]]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("xb"), sym("i64"), [sym("f64->bits"), sym("x")]],
              [sym("yb"), sym("i64"), [sym("f64->bits"), sym("y")]],
              [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
            ],
            [sym("store"), sym("i64"), sym("pp"), 0n, 4312n],
            [sym("store"), sym("i64"), sym("pp"), 8n, sym("xb")],
            [sym("store"), sym("i64"), sym("pp"), 16n, 4312n],
            [sym("store"), sym("i64"), sym("pp"), 24n, sym("yb")],
            [
              sym("ret"),
              [sym("i64->val"), [sym("or"), sym("p"), 5n]],
              [sym("i64->val"), [sym("or"), [sym("+"), sym("p"), 16n], 5n]]
            ]
          ]
        ]
      ]
    ]
  ], xaAirRtPalFfiDotNormTail());
}

/** Expose pointer-based dot operations and foreign buffer allocation. */
// local
function xaAirRtPalFfiDotAndAllocation(): unknown {
  const dotT = [
    sym("routine"),
    sym("__nm__"),
    [[sym("ap"), sym("val")], [sym("bp"), sym("val")], [sym("nv"), sym("val")]],
    sym("->"),
    sym("__rt__"),
    [sym("attrs"), sym("noguard")],
    [
      sym("if"),
      [sym("!="), [sym("tc-load"), sym("sandbox")], 0n],
      [sym("call-void"), "rt_w1s_chk_cap", 512n]
    ],
    [
      sym("let"),
      [
        [sym("wa"), sym("i64"), [sym("val->i64"), sym("ap")]],
        [sym("wb"), sym("i64"), [sym("val->i64"), sym("bp")]],
        [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]
      ],
      [
        sym("if"),
        [
          sym("and"),
          [sym("=="), [sym("and"), [sym("or"), sym("wa"), [sym("or"), sym("wb"), sym("wn")]], 7n], 0n],
          [sym(">="), [sym("or"), sym("wa"), sym("wb")], 0n]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
              sym("__eret__")
            ]
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], sym("__zret__")],
          [
            sym("let"),
            [
              [sym("a"), sym("i64"), [sym("sar"), sym("wa"), 3n]],
              [sym("b"), sym("i64"), [sym("sar"), sym("wb"), 3n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("a"), 0n], [sym("=="), sym("b"), 0n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                sym("__eret__")
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">="), sym("n"), 4n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                  0n
                ]
              ],
              sym("__avx__"),
              sym("__sse__")
            ]
          ]
        ]
      ]
    ],
    [
      sym("let*"),
      [
        [sym("a"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ap")]],
        [sym("b"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("bp")]],
        [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
        [
          sym("progn"),
          [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
          sym("__eret__")
        ]
      ],
      [sym("if"), [sym("=="), sym("n"), 0n], sym("__zret__")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("a"), 0n], [sym("=="), sym("b"), 0n]],
        [
          sym("progn"),
          [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
          sym("__eret__")
        ]
      ],
      [sym("call"), "rt_ffi_ptr_add_raw", sym("a"), [sym("shl"), sym("n"), 3n]],
      [sym("call"), "rt_ffi_ptr_add_raw", sym("b"), [sym("shl"), sym("n"), 3n]],
      [
        sym("if"),
        [
          sym("and"),
          [sym(">="), sym("n"), 4n],
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
            0n
          ]
        ],
        sym("__avx__"),
        sym("__sse__")
      ]
    ]
  ];
  const dots = xaAirRtSubRows(dotT, [sym("__nm__"), sym("__rt__"), sym("__eret__"), sym("__zret__"), sym("__avx__"), sym("__sse__")], [
    [
      sym("routine"),
      "rt_ffi_f64_dot_ptr_u",
      [sym("f64")],
      [sym("ret"), [sym("f"), 0.0]],
      [sym("ret"), [sym("f"), 0.0]],
      [
        sym("tailcall"),
        "rt_pal_f64_dot_avx",
        [sym("i64->ptr"), sym("a")],
        [sym("i64->ptr"), sym("b")],
        sym("n")
      ],
      [
        sym("tailcall"),
        "rt_pal_f64_dot_sse",
        [sym("i64->ptr"), sym("a")],
        [sym("i64->ptr"), sym("b")],
        sym("n")
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_f64_dot_norm_ptr",
      [sym("val"), sym("val")],
      [sym("ret"), [null], [null]],
      [sym("tailcall"), "rt_pal_f64_box2", [sym("f"), 0.0], [sym("f"), 0.0]],
      [
        sym("let-mv"),
        [[sym("d"), sym("f64")], [sym("n2"), sym("f64")]],
        [
          sym("call"),
          "rt_pal_f64_dot_norm_avx",
          [sym("i64->ptr"), sym("a")],
          [sym("i64->ptr"), sym("b")],
          sym("n")
        ],
        [sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
      ],
      [
        sym("let-mv"),
        [[sym("d"), sym("f64")], [sym("n2"), sym("f64")]],
        [
          sym("call"),
          "rt_pal_f64_dot_norm_sse",
          [sym("i64->ptr"), sym("a")],
          [sym("i64->ptr"), sym("b")],
          sym("n")
        ],
        [sym("tailcall"), "rt_pal_f64_box2", sym("d"), sym("n2")]
      ]
    ]
  ], null);
  return cons(
    head(dots),
    cons(
      [
        sym("routine"),
        "rt_ffi_f64_dot_ptr",
        [[sym("ap"), sym("val")], [sym("bp"), sym("val")], [sym("nv"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
          sym("tailcall"),
          "rt_f64_box",
          [sym("call"), "rt_ffi_f64_dot_ptr_u", sym("ap"), sym("bp"), sym("nv")]
        ]
      ],
      cons(
        head(tail(dots)),
        [
          [
            sym("routine"),
            "rt_ffi_alloc_buf",
            [[sym("nv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            sym("__sb__"),
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("n"), 0n], [sym("u>"), sym("n"), 1073741824n]],
                sym("__oob__")
              ],
              [
                sym("if"),
                [sym("<="), sym("n"), 1024n],
                [
                  sym("let"),
                  [[sym("m"), sym("i64"), [sym("call"), "rt_ffi_slab_alloc", sym("n")]]],
                  [
                    sym("if"),
                    [sym("=="), sym("m"), 0n],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
                  ],
                  [sym("tailcall"), "rt_ffi_u64_to_val", sym("m")]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 4095n], -4096n]],
                  [sym("m"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", sym("sz")]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
                  [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [null]]]
                ],
                [sym("tailcall"), "rt_ffi_u64_to_val", sym("m")]
              ]
            ]
          ],
          [
            sym("routine"),
            "rt_ffi_free_buf",
            [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            sym("__sb__"),
            [
              sym("let*"),
              [
                [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
              ],
              [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("n"), 0n], [sym("u>"), sym("n"), 1073741824n]],
                sym("__oob__")
              ],
              [
                sym("if"),
                [sym("and"), [sym("<="), sym("n"), 1024n], [sym("!="), [sym("and"), sym("p"), 4095n], 0n]],
                [
                  sym("progn"),
                  [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                  [sym("if"), [sym("=="), [sym("call"), "rt_ffi_slab_free", sym("p"), sym("n")], 0n], sym("__oob__")],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("if"), [sym("!="), [sym("and"), sym("p"), 4095n], 0n], sym("__oob__")],
              [
                sym("let"),
                [[sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 4095n], -4096n]]],
                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("sz")],
                [sym("call"), "rt_pal_munmap", sym("p"), sym("sz")],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      )
    )
  );
}

/** Read and write file descriptors directly into foreign memory. */
// local
function xaAirRtPalFfiFdBuffers(): unknown {
  return xaAirRtSubRows([
    sym("routine"),
    sym("__nm__"),
    [[sym("fdv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    sym("__sb__"),
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
        [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
        [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
      ],
      [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
        sym("__oob__")
      ],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">"), sym("fd"), 2147483647n]],
        [sym("tailcall"), "rt_ffi_i64_to_val", -9n]
      ],
      [sym("if"), [sym("=="), sym("n"), 0n], [sym("tailcall"), "rt_ffi_i64_to_val", 0n]],
      [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
      sym("__body__")
    ]
  ], [sym("__nm__"), sym("__body__")], [
    [
      sym("routine"),
      "rt_b_sys_fd_read_ptr",
      [
        sym("let"),
        [[sym("r"), sym("i64"), -4n]],
        [
          sym("while"),
          [sym("=="), sym("r"), -4n],
          [sym("set!"), sym("r"), [sym("call"), "rt_pal_read", sym("fd"), sym("p"), sym("n")]]
        ],
        [sym("tailcall"), "rt_ffi_i64_to_val", sym("r")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_fd_read_exact_ptr",
      [
        sym("let"),
        [[sym("got"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("got"), sym("n")],
          [
            sym("let"),
            [
              [
                sym("r"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_pal_read",
                  sym("fd"),
                  [sym("+"), sym("p"), sym("got")],
                  [sym("-"), sym("n"), sym("got")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("r"), -4n], [sym("continue")]],
            [sym("if"), [sym("<"), sym("r"), 0n], [sym("tailcall"), "rt_ffi_i64_to_val", sym("r")]],
            [
              sym("if"),
              [sym("=="), sym("r"), 0n],
              [
                sym("if"),
                [sym("=="), sym("got"), 0n],
                [sym("tailcall"), "rt_ffi_i64_to_val", 0n],
                [sym("tailcall"), "rt_ffi_i64_to_val", -1n]
              ]
            ],
            [sym("set!"), sym("got"), [sym("+"), sym("got"), sym("r")]]
          ]
        ],
        [sym("tailcall"), "rt_ffi_i64_to_val", sym("got")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_fd_write_ptr",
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
                sym("w"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_pal_write",
                  sym("fd"),
                  [sym("+"), sym("p"), sym("sent")],
                  [sym("-"), sym("n"), sym("sent")]
                ]
              ]
            ],
            [sym("if"), [sym("=="), sym("w"), -4n], [sym("continue")]],
            [sym("if"), [sym("<"), sym("w"), 0n], [sym("tailcall"), "rt_ffi_i64_to_val", sym("w")]],
            [sym("if"), [sym("=="), sym("w"), 0n], [sym("tailcall"), "rt_ffi_i64_to_val", -5n]],
            [sym("set!"), sym("sent"), [sym("+"), sym("sent"), sym("w")]]
          ]
        ],
        [sym("tailcall"), "rt_ffi_i64_to_val", sym("sent")]
      ]
    ]
  ], null);
}

/** GC-rooted single-instance FFI state cell (rt_ffi_state_root in rt_static_roots_start..end). */
// local
function xaAirRtPalFfiState(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_state_get",
      null,
      sym("val"),
      sym("__sb__"),
      [
        sym("$x11"),
        [sym("!="), [sym("tc-load"), sym("non-main")], 0n],
        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_state_thread"]],
        [sym("ret"), [null]]
      ],
      [
        sym("ret"),
        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ffi_state_root"]], 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_state_set",
      [[sym("v"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x11"),
        [sym("!="), [sym("tc-load"), sym("non-main")], 0n],
        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_state_thread"]],
        [sym("ret"), [null]]
      ],
      [
        sym("let"),
        [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
        [
          sym("if"),
          [sym(">"), sym("depth"), 0n],
          [
            sym("$x9"),
            [sym("arr"), [sym("+"), [sym("tc-load"), sym("base")], 63424n], sym("i"), 0n],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("depth")],
              [
                sym("$x9"),
                [sym("ent"), [sym("+"), sym("arr"), [sym("shl"), sym("i"), 5n]]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("ent")],
                  16n,
                  [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16n], 1n]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ]
      ],
      [
        sym("impl"),
        [
          sym("wasm32"),
          [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ffi_state_root"]], 0n, sym("v")]
        ],
        [
          sym("portable"),
          [
            sym("$x9"),
            [sym("prev"), [sym("$x6"), [sym("sym-addr"), "rt_ffi_state_root"], 0n]],
            [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ffi_state_root"]], 0n, sym("v")],
            [
              sym("call-void"),
              "rt_lib_drop_idle_if_ten",
              [sym("tc-load"), sym("base")],
              sym("prev"),
              [sym("val->i64"), sym("v")]
            ]
          ]
        ]
      ],
      [sym("ret"), sym("v")]
    ]
  ];
}

/**
 * Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2). Every builtin that
 * reads, writes, copies, allocates or frees foreign memory (and the raw-pointer sys-fd-*-ptr ones) starts with the
 * Tier-1 gate (sandbox == 2 tail-calls rt_ffi_sb_cap_val): a host closure handed to a sandbox reaches these entries
 * past every static check. So do the c-str marshalers (rt_ffi_val_to_cstr_buf, rt_ffi_cstr_to_val), behind the gate
 * air-lower emits ahead of every extern-c call and ffi-callback address. ffi-ptr-add, ffi-null-ptr, ffi-ptr-null?
 * and the scalar marshalers only compute, compare or convert integers and floats.
 * 4 KiB sub-page slab allocator for `rt_ffi_alloc_buf` / `rt_ffi_free_buf` (7 power-of-2 classes: 16..1024 B).
 * Header at slab+0..95 (32B-aligned): +0 magic, +8 class_idx, +16 live_cnt, +24 free_head, +32 prev, +40 next,
 * +48 bump_off (init 96), +56 in_list, +64..95 256-bit live-slot bitmap (O(1) double-free detection).
 */
// local
function xaAirRtPalFfiSlabRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_slab_state",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
      [sym("ret"), [sym("val->i64"), [sym("data"), "rt_d_ffi_slab_state"]]]
    ],
    [
      sym("routine"),
      "rt_ffi_slab_lock_acq",
      [[sym("st"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("st")]]],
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
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_ffi_slab_alloc",
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("c"), sym("i64"), 0n],
          [sym("csz"), sym("i64"), 16n],
          [sym("st"), sym("i64"), [sym("call"), "rt_ffi_slab_state"]],
          [sym("heads"), sym("i64"), [sym("+"), sym("st"), 8n]],
          [sym("empties"), sym("i64"), [sym("+"), sym("st"), 64n]],
          [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("st")]]
        ],
        [
          sym("while"),
          [sym("<"), sym("csz"), sym("n")],
          [sym("set!"), sym("csz"), [sym("shl"), sym("csz"), 1n]],
          [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
        ],
        [
          sym("let"),
          [
            [sym("coff"), sym("i64"), [sym("shl"), sym("c"), 3n]],
            [sym("sh"), sym("i64"), [sym("+"), sym("c"), 4n]],
            [sym("res"), sym("i64"), 0n],
            [sym("need_z"), sym("i64"), 0n]
          ],
          [sym("call-void"), "rt_ffi_slab_lock_acq", sym("st")],
          [
            sym("let"),
            [
              [
                sym("slab"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("slab"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("es"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("empties"), sym("coff")]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("es"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("empties"), sym("coff")]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("es"), 32n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("es"), 40n]], 0n, 0n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("es"), 56n]], 0n, 1n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]], 0n, sym("es")],
                    [sym("set!"), sym("slab"), sym("es")]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("slab"), 0n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("slab")]],
                  [sym("fh"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]],
                  [sym("bo"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 48n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("fh"), 0n],
                  [
                    sym("progn"),
                    [sym("set!"), sym("res"), sym("fh")],
                    [sym("set!"), sym("need_z"), 1n],
                    [sym("set!"), sym("fh"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fh")], 0n]],
                    [sym("store"), sym("i64"), sym("sp"), 24n, sym("fh")]
                  ],
                  [
                    sym("progn"),
                    [sym("set!"), sym("res"), [sym("+"), sym("slab"), sym("bo")]],
                    [sym("set!"), sym("bo"), [sym("+"), sym("bo"), sym("csz")]],
                    [sym("store"), sym("i64"), sym("sp"), 48n, sym("bo")]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("idx"),
                      sym("i64"),
                      [sym("shr"), [sym("-"), [sym("-"), sym("res"), sym("slab")], 96n], sym("sh")]
                    ],
                    [
                      sym("bptr"),
                      sym("ptr"),
                      [sym("i64->ptr"), [sym("+"), sym("slab"), 64n, [sym("shl"), [sym("shr"), sym("idx"), 6n], 3n]]]
                    ],
                    [sym("bit"), sym("i64"), [sym("shl"), 1n, [sym("and"), sym("idx"), 63n]]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("bptr"),
                    0n,
                    [sym("or"), [sym("load"), sym("i64"), sym("bptr"), 0n], sym("bit")]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("sp"),
                  16n,
                  [sym("+"), [sym("load"), sym("i64"), sym("sp"), 16n], 1n]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("fh"), 0n], [sym(">"), [sym("+"), sym("bo"), sym("csz")], 4096n]],
                  [
                    sym("let"),
                    [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 40n]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]], 0n, sym("nx")],
                    [
                      sym("if"),
                      [sym("!="), sym("nx"), 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("nx"), 32n]], 0n, 0n]
                    ],
                    [sym("store"), sym("i64"), sym("sp"), 32n, 0n],
                    [sym("store"), sym("i64"), sym("sp"), 40n, 0n],
                    [sym("store"), sym("i64"), sym("sp"), 56n, 0n]
                  ]
                ]
              ]
            ]
          ],
          [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
          [
            sym("if"),
            [sym("!="), sym("res"), 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym("!="), sym("need_z"), 0n],
                [
                  sym("let"),
                  [[sym("i"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("i"), sym("csz")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("res"), sym("i")]], 0n, 0n],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
                  ]
                ]
              ],
              [sym("ret"), sym("res")]
            ]
          ],
          [
            sym("let"),
            [[sym("ns"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", 4096n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
              [sym("ret"), 0n]
            ],
            [
              sym("let"),
              [
                [sym("nsp"), sym("ptr"), [sym("i64->ptr"), sym("ns")]],
                [sym("bo1"), sym("i64"), [sym("+"), 96n, sym("csz")]]
              ],
              [sym("store"), sym("i64"), sym("nsp"), 0n, 5063812098665367113n],
              [sym("store"), sym("i64"), sym("nsp"), 8n, sym("c")],
              [sym("store"), sym("i64"), sym("nsp"), 16n, 1n],
              [sym("store"), sym("i64"), sym("nsp"), 24n, 0n],
              [sym("store"), sym("i64"), sym("nsp"), 32n, 0n],
              [sym("store"), sym("i64"), sym("nsp"), 40n, 0n],
              [sym("store"), sym("i64"), sym("nsp"), 48n, sym("bo1")],
              [sym("store"), sym("i64"), sym("nsp"), 64n, 1n],
              [
                sym("if"),
                [sym("<="), [sym("+"), sym("bo1"), sym("csz")], 4096n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_ffi_slab_lock_acq", sym("st")],
                  [
                    sym("let"),
                    [
                      [
                        sym("oh"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]], 0n]
                      ]
                    ],
                    [sym("store"), sym("i64"), sym("nsp"), 40n, sym("oh")],
                    [sym("store"), sym("i64"), sym("nsp"), 56n, 1n],
                    [
                      sym("if"),
                      [sym("!="), sym("oh"), 0n],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("oh"), 32n]], 0n, sym("ns")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]], 0n, sym("ns")]
                  ],
                  [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n]
                ],
                [sym("store"), sym("i64"), sym("nsp"), 56n, 0n]
              ],
              [sym("ret"), [sym("+"), sym("ns"), 96n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_slab_free_none",
      [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_ffi_slab_free",
      [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("c"), sym("i64"), 0n],
          [sym("csz"), sym("i64"), 16n],
          [sym("slab"), sym("i64"), [sym("and"), sym("p"), -4096n]],
          [sym("off"), sym("i64"), [sym("-"), sym("p"), sym("slab")]]
        ],
        [
          sym("while"),
          [sym("<"), sym("csz"), sym("n")],
          [sym("set!"), sym("csz"), [sym("shl"), sym("csz"), 1n]],
          [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("off"), 96n],
            [sym("!="), [sym("and"), [sym("-"), sym("off"), 96n], [sym("-"), sym("csz"), 1n]], 0n],
            [sym(">"), [sym("+"), sym("off"), sym("csz")], 4096n]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("let*"),
          [
            [sym("coff"), sym("i64"), [sym("shl"), sym("c"), 3n]],
            [sym("sh"), sym("i64"), [sym("+"), sym("c"), 4n]],
            [sym("idx"), sym("i64"), [sym("shr"), [sym("-"), sym("off"), 96n], sym("sh")]],
            [
              sym("bptr"),
              sym("ptr"),
              [sym("i64->ptr"), [sym("+"), sym("slab"), 64n, [sym("shl"), [sym("shr"), sym("idx"), 6n], 3n]]]
            ],
            [sym("bit"), sym("i64"), [sym("shl"), 1n, [sym("and"), sym("idx"), 63n]]],
            [sym("st"), sym("i64"), [sym("call"), "rt_ffi_slab_state"]],
            [sym("heads"), sym("i64"), [sym("+"), sym("st"), 8n]],
            [sym("empties"), sym("i64"), [sym("+"), sym("st"), 64n]],
            [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("st")]],
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("slab")]],
            [sym("to_unmap"), sym("i64"), 0n],
            [sym("ok"), sym("i64"), 0n]
          ],
          [sym("call-void"), "rt_ffi_slab_lock_acq", sym("st")],
          [
            sym("let"),
            [
              [sym("live"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
              [sym("bw"), sym("i64"), [sym("load"), sym("i64"), sym("bptr"), 0n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], 5063812098665367113n],
                [sym("=="), [sym("load"), sym("i64"), sym("sp"), 8n], sym("c")],
                [sym(">"), sym("live"), 0n],
                [sym("!="), [sym("and"), sym("bw"), sym("bit")], 0n]
              ],
              [
                sym("progn"),
                [sym("set!"), sym("ok"), 1n],
                [sym("store"), sym("i64"), sym("bptr"), 0n, [sym("xor"), sym("bw"), sym("bit")]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("p")],
                  0n,
                  [sym("load"), sym("i64"), sym("sp"), 24n]
                ],
                [sym("store"), sym("i64"), sym("sp"), 24n, sym("p")],
                [sym("set!"), sym("live"), [sym("-"), sym("live"), 1n]],
                [sym("store"), sym("i64"), sym("sp"), 16n, sym("live")],
                [
                  sym("if"),
                  [sym("=="), sym("live"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("!="), [sym("load"), sym("i64"), sym("sp"), 56n], 0n],
                      [
                        sym("let"),
                        [
                          [sym("pv"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 32n]],
                          [sym("nx"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 40n]]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("pv"), 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pv"), 40n]], 0n, sym("nx")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]], 0n, sym("nx")]
                        ],
                        [
                          sym("if"),
                          [sym("!="), sym("nx"), 0n],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("nx"), 32n]], 0n, sym("pv")]
                        ],
                        [sym("store"), sym("i64"), sym("sp"), 32n, 0n],
                        [sym("store"), sym("i64"), sym("sp"), 40n, 0n],
                        [sym("store"), sym("i64"), sym("sp"), 56n, 0n]
                      ]
                    ],
                    [
                      sym("if"),
                      [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("empties"), sym("coff")]], 0n],
                        0n
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("empties"), sym("coff")]],
                        0n,
                        sym("slab")
                      ],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("sp"), 0n, 0n],
                        [sym("set!"), sym("to_unmap"), sym("slab")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), sym("sp"), 56n], 0n],
                    [
                      sym("let"),
                      [
                        [
                          sym("oh"),
                          sym("i64"),
                          [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]], 0n]
                        ]
                      ],
                      [sym("store"), sym("i64"), sym("sp"), 32n, 0n],
                      [sym("store"), sym("i64"), sym("sp"), 40n, sym("oh")],
                      [sym("store"), sym("i64"), sym("sp"), 56n, 1n],
                      [
                        sym("if"),
                        [sym("!="), sym("oh"), 0n],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("oh"), 32n]], 0n, sym("slab")]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("heads"), sym("coff")]],
                        0n,
                        sym("slab")
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
          [
            sym("if"),
            [sym("!="), sym("to_unmap"), 0n],
            [sym("call-void"), "rt_pal_munmap_raw", sym("to_unmap"), 4096n]
          ],
          [sym("ret"), sym("ok")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_slab_shutdown",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let*"),
        [
          [sym("c"), sym("i64"), 0n],
          [sym("st"), sym("i64"), [sym("call"), "rt_ffi_slab_state"]],
          [sym("empties"), sym("i64"), [sym("+"), sym("st"), 64n]],
          [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("st")]]
        ],
        [
          sym("while"),
          [sym("<"), sym("c"), 7n],
          [
            sym("let"),
            [[sym("coff"), sym("i64"), [sym("shl"), sym("c"), 3n]], [sym("es"), sym("i64"), 0n]],
            [sym("call-void"), "rt_ffi_slab_lock_acq", sym("st")],
            [
              sym("set!"),
              sym("es"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("empties"), sym("coff")]], 0n]
            ],
            [
              sym("if"),
              [sym("!="), sym("es"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("empties"), sym("coff")]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("es")], 0n, 0n]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("lp"), 0n, 0n],
            [sym("if"), [sym("!="), sym("es"), 0n], [sym("call-void"), "rt_pal_munmap_raw", sym("es"), 4096n]]
          ],
          [sym("set!"), sym("c"), [sym("+"), sym("c"), 1n]]
        ]
      ],
      [sym("ret")]
    ]
  ];
}

/** Raw unexpanded FFI routine bundle (containing both __SB__/__NUL__/__OOB__/__OVF__ and $x* shorthands). */
// local
function xaAirRtPalFfiRawUnexp(): unknown {
  const __th_1 = xaAirRtPalFfiFdBuffers();
  const __th_2 = xaAppendFast(xaAirRtPalFfiSlabRoutines(), __th_1);
  const __th_3 = xaAppendFast(xaAirRtPalFfiState(), __th_2);
  const __th_4 = xaAppendFast(xaAirRtPalFfiDotAndAllocation(), __th_3);
  const __th_5 = xaAppendFast(xaAirRtPalFfiDotNormSse(), __th_4);
  const __th_6 = xaAppendFast(xaAirRtPalFfiDotNormAvx(), __th_5);
  const __th_7 = xaAppendFast(xaAirRtPalFfiDotSse(), __th_6);
  const __th_8 = xaAppendFast(xaAirRtPalFfiDotAvx(), __th_7);
  const __th_9 = xaAppendFast(xaAirRtPalFfiF64Vectors(), __th_8);
  const __th_10 = xaAppendFast(xaAirRtPalFfiByteMemory(), __th_9);
  const __th_11 = xaAppendFast(xaAirRtPalFfiSecretMemory(), __th_10);
  const __th_12 = xaAppendFast(xaAirRtPalFfiWideScalars(), __th_11);
  const __th_13 = xaAppendFast(xaAirRtPalFfiBytesSlow(), __th_12);
  const __th_14 = xaAppendFast(xaAirRtPalFfiBytesAndStrings(), __th_13);
  const __th_15 = xaAppendFast(xaAirRtPalFfiErrorsAndPointers(), __th_14);
  const __th_16 = xaAppendFast(xaAirRtPalFfiCstrCleanup(), __th_15);
  const __th_17 = xaAppendFast(xaAirRtPalFfiCbytes(), __th_16);
  const __th_18 = xaAppendFast(xaAirRtPalFfiStringsAndCleanup(), __th_17);
  return xaAppendFast(xaAirRtPalFfiScalars(), __th_18);
}

/** Public export assembling all FFI routines (eagerly expanded). */
export function xaAirRtPalFfiRoutines(): unknown {
  return xaAirRtW1nExpandList(xaAirRtPalFfiExpand(xaAirRtPalFfiRawUnexp()), null, xaAirRtW1nStmpl(), null);
}

/** Lazy FFI routines deferring both pal-ffi-expand and $x* expansion until actually reachable. */
export function xaAirRtPalFfiRoutinesLazy(): unknown {
  return xaAirRtW1nLazyList(xaAirRtPalFfiRawUnexp(), sym("ffi"), null, null);
}

/** Scan the remaining JSON string with bounded word loads, then copy only after validation. */
// local
function xaAirRtPalFfiJsonLong(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_scan_copy_json_str_long",
      [[sym("$x7"), sym("d"), sym("room"), sym("s"), sym("start"), sym("end"), sym("j")]],
      sym("val"),
      [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("j"), 16n], sym("end")],
              [
                sym("let"),
                [
                  [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                  [sym("q"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                  [sym("b"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]]
                ],
                [
                  sym("while"),
                  [sym("<="), [sym("+"), sym("j"), 16n], sym("end")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("w"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("j")]
                      ],
                      [
                        sym("hit"),
                        sym("i64"),
                        [
                          sym("vmask"),
                          [
                            sym("vor"),
                            [sym("vgt"), sym("v32"), sym("w")],
                            [sym("vor"), [sym("veq"), sym("w"), sym("q")], [sym("veq"), sym("w"), sym("b")]]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("$x12"),
                      sym("hit"),
                      [sym("progn"), [sym("$x23"), sym("j"), [sym("ctz"), sym("hit")]], [sym("break")]]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 16n]]
                  ]
                ]
              ]
            ]
          ],
          [
            sym("portable"),
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("j"), 8n], sym("end")],
              [
                sym("$x8"),
                [
                  sym("w"),
                  [sym("load"), sym("i64"), sym("sp"), sym("j")],
                  sym("q"),
                  [sym("xor"), sym("w"), 2459565876494606882n],
                  sym("b"),
                  [sym("xor"), sym("w"), 6655295901103053916n],
                  sym("low"),
                  [sym("or"), sym("w"), [sym("-"), sym("w"), 2314885530818453536n]],
                  sym("m"),
                  [
                    sym("or"),
                    sym("low"),
                    [
                      sym("or"),
                      [sym("and"), [sym("-"), sym("q"), 72340172838076673n], [sym("xor"), sym("q"), -1n]],
                      [sym("and"), [sym("-"), sym("b"), 72340172838076673n], [sym("xor"), sym("b"), -1n]]
                    ]
                  ],
                  sym("hit"),
                  [sym("and"), sym("m"), -9187201950435737472n]
                ],
                [
                  sym("$x12"),
                  sym("hit"),
                  [sym("progn"), [sym("$x23"), sym("j"), [sym("shr"), [sym("ctz"), sym("hit")], 3n]], [sym("break")]]
                ],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("end")],
          [
            sym("$x9"),
            [sym("b"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("j")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("b"), 32n],
                [sym(">="), sym("b"), 128n],
                [sym("=="), sym("b"), 34n],
                [sym("=="), sym("b"), 92n]
              ],
              [sym("break")]
            ]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
        ],
        [sym("$x14"), [sym("=="), sym("j"), sym("end")], [sym("fix-word"), -16n]],
        [
          sym("if"),
          [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("j")]], 34n],
          [sym("ret"), [sym("fix-word"), -8n]]
        ],
        [
          sym("$x9"),
          [sym("n"), [sym("-"), sym("j"), sym("start")]],
          [sym("$x14"), [sym(">"), sym("n"), sym("room")], [sym("fix-word"), -32n]],
          [
            sym("tailcall"),
            "rt_ffi_json_copy_span",
            sym("d"),
            [sym("+"), sym("s"), sym("start")],
            sym("n"),
            [sym("+"), sym("j"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_json_copy_span",
      [[sym("$x7"), sym("d"), sym("s"), sym("n"), sym("next")]],
      sym("val"),
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("n"), 0n], [sym("=="), sym("d"), sym("s")]],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("next"), 3n]]]
      ],
      [
        sym("let"),
        [
          [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u<="), [sym("+"), sym("s"), sym("n")], sym("d")],
            [sym("u<="), [sym("+"), sym("d"), sym("n")], sym("s")]
          ],
          [sym("memcpy"), sym("dp"), sym("sp"), sym("n")],
          [
            sym("if"),
            [sym("u>"), sym("d"), sym("s")],
            [
              sym("progn"),
              [
                sym("while"),
                [sym(">="), sym("n"), 8n],
                [sym("$x24"), sym("n"), 8n],
                [sym("store"), sym("i64"), sym("dp"), sym("n"), [sym("load"), sym("i64"), sym("sp"), sym("n")]]
              ],
              [
                sym("while"),
                [sym(">"), sym("n"), 0n],
                [sym("set!"), sym("n"), [sym("-"), sym("n"), 1n]],
                [sym("store"), sym("i8"), sym("dp"), sym("n"), [sym("load"), sym("i8"), sym("sp"), sym("n")]]
              ]
            ],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("i"), 8n], sym("n")],
                [sym("store"), sym("i64"), sym("dp"), sym("i"), [sym("load"), sym("i64"), sym("sp"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("store"), sym("i8"), sym("dp"), sym("i"), [sym("load"), sym("i8"), sym("sp"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ]
        ]
      ],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("next"), 3n]]]
    ]
  ];
}

/** Emit the gated JSON scan-copy entry and its cold checked BigInt path. */
// local
function xaAirRtPalFfiJsonEntry(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_scan_copy_json_str",
      [
        [sym("dpv"), sym("val")],
        [sym("dov"), sym("val")],
        [sym("dcv"), sym("val")],
        [sym("spv"), sym("val")],
        [sym("sov"), sym("val")],
        [sym("sev"), sym("val")]
      ],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("wd"),
          [sym("val->i64"), sym("dpv")],
          sym("wo"),
          [sym("val->i64"), sym("dov")],
          sym("wc"),
          [sym("val->i64"), sym("dcv")],
          sym("ws"),
          [sym("val->i64"), sym("spv")],
          sym("wl"),
          [sym("val->i64"), sym("sov")],
          sym("we"),
          [sym("val->i64"), sym("sev")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), [sym("or"), sym("wd"), sym("wo")], sym("wc")],
                  [sym("or"), [sym("or"), sym("ws"), sym("wl")], sym("we")]
                ],
                7n
              ],
              0n
            ],
            [
              sym("<"),
              [
                sym("or"),
                [sym("or"), [sym("-"), sym("wd"), 8n], sym("wd")],
                [sym("or"), [sym("-"), sym("ws"), 8n], sym("ws")]
              ],
              0n
            ],
            [sym("u>"), sym("wo"), sym("wc")],
            [sym("u>="), [sym("or"), sym("wc"), sym("we")], 2147483648n],
            [sym("u>"), sym("wl"), sym("we")]
          ],
          "rt_ffi_scan_copy_json_str_slow",
          sym("dpv"),
          sym("dov"),
          sym("dcv"),
          sym("spv"),
          sym("sov"),
          sym("sev")
        ],
        [sym("$x14"), [sym("=="), sym("wl"), sym("we")], [sym("fix-word"), -16n]],
        [
          sym("let*"),
          [
            [sym("s_cur"), sym("i64"), [sym("shr"), [sym("+"), sym("ws"), sym("wl")], 3n]],
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s_cur")]]
          ],
          [sym("$x14"), [sym("!="), [sym("$x5"), sym("sp"), 0n], 34n], [sym("fix-word"), -16n]],
          [
            sym("$x9"),
            [
              sym("d"),
              [sym("shr"), [sym("+"), sym("wd"), sym("wo")], 3n],
              sym("room"),
              [sym("shr"), [sym("-"), sym("wc"), sym("wo")], 3n]
            ],
            [
              sym("impl"),
              [
                sym("x86-64"),
                [
                  sym("if"),
                  [sym(">="), [sym("-"), sym("we"), sym("wl")], 136n],
                  [
                    sym("let*"),
                    [
                      [
                        sym("w"),
                        [sym("vec"), sym("i8"), 16n],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), 1n]
                      ],
                      [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                      [sym("q"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                      [sym("b"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]],
                      [
                        sym("hit"),
                        sym("i64"),
                        [
                          sym("vmask"),
                          [
                            sym("vor"),
                            [sym("vgt"), sym("v32"), sym("w")],
                            [sym("vor"), [sym("veq"), sym("w"), sym("q")], [sym("veq"), sym("w"), sym("b")]]
                          ]
                        ]
                      ]
                    ],
                    [
                      sym("$x13"),
                      sym("hit"),
                      [
                        sym("$x9"),
                        [sym("s"), [sym("shr"), sym("ws"), 3n], sym("start"), [sym("+"), [sym("shr"), sym("wl"), 3n], 1n]],
                        [
                          sym("tailcall"),
                          "rt_ffi_scan_copy_json_str_long",
                          sym("d"),
                          sym("room"),
                          sym("s"),
                          sym("start"),
                          [sym("shr"), sym("we"), 3n],
                          [sym("+"), sym("start"), 16n]
                        ]
                      ]
                    ],
                    [
                      sym("$x9"),
                      [sym("n"), [sym("ctz"), sym("hit")]],
                      [
                        sym("$x14"),
                        [sym("!="), [sym("$x5"), sym("sp"), [sym("+"), sym("n"), 1n]], 34n],
                        [sym("fix-word"), -8n]
                      ],
                      [sym("$x14"), [sym("u>"), sym("n"), sym("room")], [sym("fix-word"), -32n]],
                      [
                        sym("if"),
                        [sym(">"), sym("n"), 0n],
                        [
                          sym("let"),
                          [
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                            [sym("p"), sym("ptr"), [sym("ptr+"), sym("sp"), 1n]]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("n"), 1n],
                            [sym("store"), sym("i8"), sym("dp"), 0n, [sym("load"), sym("i8"), sym("p"), 0n]],
                            [
                              sym("if"),
                              [sym("<"), sym("n"), 4n],
                              [
                                sym("let"),
                                [
                                  [sym("a"), sym("i16"), [sym("load"), sym("i16"), sym("p"), 0n]],
                                  [sym("z"), sym("i16"), [sym("load"), sym("i16"), sym("p"), [sym("-"), sym("n"), 2n]]]
                                ],
                                [sym("store"), sym("i16"), sym("dp"), 0n, sym("a")],
                                [sym("store"), sym("i16"), sym("dp"), [sym("-"), sym("n"), 2n], sym("z")]
                              ],
                              [
                                sym("if"),
                                [sym("<"), sym("n"), 8n],
                                [
                                  sym("let"),
                                  [[sym("a"), sym("i32"), [sym("load"), sym("i32"), sym("p"), 0n]], [sym("z"), sym("i32"), [sym("load"), sym("i32"), sym("p"), [sym("-"), sym("n"), 4n]]]],
                                  [sym("store"), sym("i32"), sym("dp"), 0n, sym("a")],
                                  [sym("store"), sym("i32"), sym("dp"), [sym("-"), sym("n"), 4n], sym("z")]
                                ],
                                [
                                  sym("$x9"),
                                  [sym("a"), [sym("load"), sym("i64"), sym("p"), 0n], sym("z"), [sym("load"), sym("i64"), sym("p"), [sym("-"), sym("n"), 8n]]],
                                  [sym("$x3"), sym("dp"), 0n, sym("a"), [sym("-"), sym("n"), 8n], sym("z")]
                                ]
                              ]
                            ]
                          ]
                        ]
                      ],
                      [sym("ret"), [sym("fix-word"), [sym("+"), sym("wl"), [sym("shl"), [sym("+"), sym("n"), 2n], 3n]]]]
                    ]
                  ]
                ],
                [
                  sym("$x9"),
                  [sym("s"), [sym("shr"), sym("ws"), 3n], sym("start"), [sym("+"), [sym("shr"), sym("wl"), 3n], 1n]],
                  [
                    sym("tailcall"),
                    "rt_ffi_scan_copy_json_str_long",
                    sym("d"),
                    sym("room"),
                    sym("s"),
                    sym("start"),
                    [sym("shr"), sym("we"), 3n],
                    sym("start")
                  ]
                ]
              ],
              [
                sym("portable"),
                [
                  sym("$x9"),
                  [sym("s"), [sym("shr"), sym("ws"), 3n], sym("start"), [sym("+"), [sym("shr"), sym("wl"), 3n], 1n]],
                  [
                    sym("tailcall"),
                    "rt_ffi_scan_copy_json_str_long",
                    sym("d"),
                    sym("room"),
                    sym("s"),
                    sym("start"),
                    [sym("shr"), sym("we"), 3n],
                    sym("start")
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
      "rt_ffi_scan_copy_json_str_slow",
      [
        [sym("dpv"), sym("val")],
        [sym("dov"), sym("val")],
        [sym("dcv"), sym("val")],
        [sym("spv"), sym("val")],
        [sym("sov"), sym("val")],
        [sym("sev"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("d"),
          [sym("call"), "rt_ffi_val_to_u64", sym("dpv")],
          sym("off"),
          [sym("call"), "rt_ffi_val_to_i64", sym("dov")],
          sym("cap"),
          [sym("call"), "rt_ffi_val_to_i64", sym("dcv")],
          sym("s"),
          [sym("call"), "rt_ffi_val_to_u64", sym("spv")],
          sym("lo"),
          [sym("call"), "rt_ffi_val_to_i64", sym("sov")],
          sym("end"),
          [sym("call"), "rt_ffi_val_to_i64", sym("sev")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("d"), 0n], [sym("=="), sym("s"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("u>"), sym("off"), sym("cap")],
            [sym("u>"), sym("cap"), 268435456n],
            [sym("u>"), sym("lo"), sym("end")],
            [sym("u>"), sym("end"), 268435456n]
          ],
          sym("__oob__")
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("cap")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("end")],
        [
          sym("$x14"),
          [
            sym("or"),
            [sym("=="), sym("lo"), sym("end")],
            [sym("!="), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("lo")], 34n]
          ],
          [sym("fix-word"), -16n]
        ],
        [
          sym("tailcall"),
          "rt_ffi_scan_copy_json_str_long",
          [sym("+"), sym("d"), sym("off")],
          [sym("-"), sym("cap"), sym("off")],
          sym("s"),
          [sym("+"), sym("lo"), 1n],
          sym("end"),
          [sym("+"), sym("lo"), 1n]
        ]
      ]
    ]
  ];
}

/** Share the unchecked decimal loop after both fast and cold paths have validated the spans. */
// local
function xaAirRtPalFfiParseI64Body(): unknown {
  return [
    [sym("if"), [sym("=="), sym("pos"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]],
    [
      sym("let*"),
      [
        [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]],
        [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
        [sym("neg"), sym("i64"), 0n],
        [sym("acc"), sym("i64"), 0n]
      ],
      [
        sym("if"),
        [sym("=="), sym("b"), 45n],
        [
          sym("progn"),
          [sym("set!"), sym("neg"), 1n],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
          [sym("if"), [sym("=="), sym("pos"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]],
          [sym("set!"), sym("b"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]
        ]
      ],
      [sym("set!"), sym("b"), [sym("-"), sym("b"), 48n]],
      [sym("if"), [sym("u>"), sym("b"), 9n], [sym("ret"), [sym("fix-word"), -16n]]],
      [
        sym("while"),
        [sym("u<="), sym("b"), 9n],
        [sym("set!"), sym("acc"), [sym("+"), [sym("*"), sym("acc"), 10n], sym("b")]],
        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
        [sym("if"), [sym("=="), sym("pos"), sym("end")], [sym("break")]],
        [
          sym("set!"),
          sym("b"),
          [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]], 48n]
        ]
      ],
      [sym("if"), [sym("!="), sym("neg"), 0n], [sym("set!"), sym("acc"), [sym("-"), 0n, sym("acc")]]],
      [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("acc")],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
    ]
  ];
}

/** Emit the gated decimal parser with no calls on the fixnum path and checked pointer math otherwise. */
// local
function xaAirRtPalFfiParseI64Routines(): unknown {
  return [
    xaAppendFast(
      [
        sym("routine"),
        "rt_ffi_parse_i64_to",
        [
          [sym("sv"), sym("val")],
          [sym("pv"), sym("val")],
          [sym("ev"), sym("val")],
          [sym("ov"), sym("val")],
          [sym("ofv"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        sym("__sb__")
      ],
      [
        xaAppendFast(
          [
            sym("let*"),
            [
              [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]],
              [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
              [sym("we"), sym("i64"), [sym("val->i64"), sym("ev")]],
              [sym("wo"), sym("i64"), [sym("val->i64"), sym("ov")]],
              [sym("wf"), sym("i64"), [sym("val->i64"), sym("ofv")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [
                  sym("!="),
                  [
                    sym("and"),
                    [
                      sym("or"),
                      [sym("or"), sym("ws"), sym("wp")],
                      [sym("or"), sym("we"), [sym("or"), sym("wo"), sym("wf")]]
                    ],
                    7n
                  ],
                  0n
                ],
                [
                  sym("<"),
                  [
                    sym("or"),
                    [sym("or"), [sym("-"), sym("ws"), 8n], sym("ws")],
                    [sym("or"), [sym("-"), sym("wo"), 8n], sym("wo")]
                  ],
                  0n
                ],
                [sym("u>"), sym("wp"), sym("we")],
                [sym("u>"), sym("we"), 2147483648n],
                [sym("<="), sym("wf"), [sym("-"), 0n, sym("wo")]]
              ],
              [
                sym("tailcall"),
                "rt_ffi_parse_i64_to_slow",
                sym("sv"),
                sym("pv"),
                sym("ev"),
                sym("ov"),
                sym("ofv")
              ]
            ]
          ],
          [
            xaAppendFast(
              [
                sym("let*"),
                [
                  [sym("s"), sym("i64"), [sym("shr"), sym("ws"), 3n]],
                  [sym("pos"), sym("i64"), [sym("shr"), sym("wp"), 3n]],
                  [sym("end"), sym("i64"), [sym("shr"), sym("we"), 3n]],
                  [sym("out"), sym("i64"), [sym("+"), [sym("shr"), sym("wo"), 3n], [sym("sar"), sym("wf"), 3n]]]
                ]
              ],
              xaAirRtPalFfiParseI64Body()
            )
          ]
        )
      ]
    ),
    xaAppendFast(
      [
        sym("routine"),
        "rt_ffi_parse_i64_to_slow",
        [
          [sym("sv"), sym("val")],
          [sym("pv"), sym("val")],
          [sym("ev"), sym("val")],
          [sym("ov"), sym("val")],
          [sym("ofv"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")]
      ],
      [
        xaAppendFast(
          [
            sym("let*"),
            [
              [sym("s"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("sv")]],
              [sym("pos"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("pv")]],
              [sym("end"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ev")]],
              [sym("base"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ov")]],
              [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ofv")]]
            ],
            [sym("if"), [sym("or"), [sym("=="), sym("s"), 0n], [sym("=="), sym("base"), 0n]], sym("__nul__")],
            [
              sym("if"),
              [sym("or"), [sym("u>"), sym("pos"), sym("end")], [sym("u>"), sym("end"), 268435456n]],
              sym("__oob__")
            ],
            [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("end")]
          ],
          [
            xaAppendFast(
              [
                sym("let"),
                [[sym("out"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("base"), sym("off")]]],
                [sym("call"), "rt_ffi_ptr_add_raw", sym("out"), 8n]
              ],
              xaAirRtPalFfiParseI64Body()
            )
          ]
        )
      ]
    )
  ];
}

/**
 * Shared JSON float parser kernel reached via `tailcall` from both the fast and cold entrypoints.
 * Validates `[-]DIGITS[.DIGITS][(e|E)[+|-]DIGITS]`, accumulates up to 18 significant digits into
 * an unboxed i64 mantissa, scales by 10^|e10| computed inline via IEEE-754 square-and-multiply with
 * saturating short-circuit to +/-Inf or +/-0.0, and stores raw 8 bytes at `out`. Returns `(fix-word -16)`
 * (user-visible `-2`) on any syntax error without writing to `out`, else `(fix-word (shl pos 3))`.
 * Kept in an out-of-line helper so the fast/slow entrypoints compile 100% frameless.
 */
// local
function xaAirRtPalFfiParseF64CoreBody(): unknown {
  return [[sym("if"), [sym("=="), sym("pos"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]], [
    sym("let*"),
    [
      [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]],
      [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
      [sym("neg"), sym("i64"), 0n],
      [sym("m"), sym("i64"), 0n],
      [sym("ndig"), sym("i64"), 0n],
      [sym("e10"), sym("i64"), 0n]
    ],
    [
      sym("if"),
      [sym("=="), sym("b"), 45n],
      [
        sym("progn"),
        [sym("set!"), sym("neg"), 1n],
        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
        [sym("if"), [sym("=="), sym("pos"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]],
        [sym("set!"), sym("b"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]
      ]
    ],
    [sym("if"), [sym("u>"), [sym("-"), sym("b"), 48n], 9n], [sym("ret"), [sym("fix-word"), -16n]]],
    [
      sym("while"),
      [sym("<"), sym("pos"), sym("end")],
      [
        sym("let"),
        [
          [
            sym("d"),
            sym("i64"),
            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]], 48n]
          ]
        ],
        [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
        [
          sym("if"),
          [sym("<"), sym("ndig"), 18n],
          [
            sym("if"),
            [sym("or"), [sym("!="), sym("m"), 0n], [sym("!="), sym("d"), 0n]],
            [
              sym("progn"),
              [sym("set!"), sym("m"), [sym("+"), [sym("*"), sym("m"), 10n], sym("d")]],
              [sym("set!"), sym("ndig"), [sym("+"), sym("ndig"), 1n]]
            ]
          ],
          [sym("set!"), sym("e10"), [sym("+"), sym("e10"), 1n]]
        ],
        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
      ]
    ],
    [
      sym("if"),
      [sym("<"), sym("pos"), sym("end")],
      [
        sym("if"),
        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]], 46n],
        [
          sym("progn"),
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
          [
            sym("let"),
            [[sym("frac_start"), sym("i64"), sym("pos")]],
            [
              sym("while"),
              [sym("<"), sym("pos"), sym("end")],
              [
                sym("let"),
                [
                  [
                    sym("d"),
                    sym("i64"),
                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]], 48n]
                  ]
                ],
                [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
                [
                  sym("if"),
                  [sym("<"), sym("ndig"), 18n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [sym("or"), [sym("!="), sym("m"), 0n], [sym("!="), sym("d"), 0n]],
                      [
                        sym("progn"),
                        [sym("set!"), sym("m"), [sym("+"), [sym("*"), sym("m"), 10n], sym("d")]],
                        [sym("set!"), sym("ndig"), [sym("+"), sym("ndig"), 1n]]
                      ]
                    ],
                    [sym("set!"), sym("e10"), [sym("-"), sym("e10"), 1n]]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
              ]
            ],
            [sym("if"), [sym("=="), sym("pos"), sym("frac_start")], [sym("ret"), [sym("fix-word"), -16n]]]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("<"), sym("pos"), sym("end")],
      [
        sym("let"),
        [[sym("ec"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("ec"), 101n], [sym("=="), sym("ec"), 69n]],
          [
            sym("let"),
            [[sym("es"), sym("i64"), 0n], [sym("ev"), sym("i64"), 0n], [sym("esaw"), sym("i64"), 0n]],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]],
            [sym("if"), [sym("=="), sym("pos"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]],
            [
              sym("let"),
              [[sym("eb"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
              [
                sym("if"),
                [sym("=="), sym("eb"), 45n],
                [sym("progn"), [sym("set!"), sym("es"), 1n], [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]],
                [sym("if"), [sym("=="), sym("eb"), 43n], [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]]
              ]
            ],
            [sym("if"), [sym("=="), sym("pos"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]],
            [
              sym("while"),
              [sym("<"), sym("pos"), sym("end")],
              [
                sym("let"),
                [
                  [
                    sym("d"),
                    sym("i64"),
                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]], 48n]
                  ]
                ],
                [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
                [sym("set!"), sym("esaw"), 1n],
                [
                  sym("if"),
                  [sym("<="), sym("ev"), 1000000000n],
                  [sym("set!"), sym("ev"), [sym("+"), [sym("*"), sym("ev"), 10n], sym("d")]]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
              ]
            ],
            [sym("if"), [sym("=="), sym("esaw"), 0n], [sym("ret"), [sym("fix-word"), -16n]]],
            [sym("if"), [sym("!="), sym("es"), 0n], [sym("set!"), sym("ev"), [sym("-"), 0n, sym("ev")]]],
            [sym("set!"), sym("e10"), [sym("+"), sym("e10"), sym("ev")]]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("m"), 0n],
      [
        sym("progn"),
        [
          sym("store"),
          sym("f64"),
          [sym("i64->ptr"), sym("out")],
          0n,
          [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
      ]
    ],
    [
      sym("let"),
      [[sym("val"), sym("f64"), [sym("i64->f64"), sym("m")]]],
      [
        sym("if"),
        [sym(">"), sym("e10"), 309n],
        [
          sym("progn"),
          [
            sym("store"),
            sym("f64"),
            [sym("i64->ptr"), sym("out")],
            0n,
            [
              sym("bits->f64"),
              [sym("if"), [sym("!="), sym("neg"), 0n], -4503599627370496n, 9218868437227405312n]
            ]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
        ]
      ],
      [
        sym("if"),
        [sym("<"), sym("e10"), -342n],
        [
          sym("progn"),
          [
            sym("store"),
            sym("f64"),
            [sym("i64->ptr"), sym("out")],
            0n,
            [sym("bits->f64"), [sym("if"), [sym("!="), sym("neg"), 0n], -9223372036854775808n, 0n]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
        ]
      ],
      [
        sym("if"),
        [sym("!="), sym("e10"), 0n],
        [
          sym("let"),
          [
            [
              sym("ae"),
              sym("i64"),
              [sym("if"), [sym("<"), sym("e10"), 0n], [sym("-"), 0n, sym("e10")], sym("e10")]
            ],
            [sym("pow"), sym("f64"), [sym("bits->f64"), 4607182418800017408n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("e10"), 0n],
            [
              sym("progn"),
              [
                sym("if"),
                [sym(">="), sym("ae"), 256n],
                [
                  sym("progn"),
                  [sym("set!"), sym("val"), [sym("fdiv"), sym("val"), [sym("bits->f64"), 8436737289693151036n]]],
                  [sym("set!"), sym("ae"), [sym("-"), sym("ae"), 256n]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 1n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4621819117588971520n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 2n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4636737291354636288n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 4n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4666723172467343360n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 8n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4726483295884279808n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 16n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4846369599423283200n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 32n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 5085611494797045271n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 64n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 5564284217833028085n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 128n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 6521906365687930162n]]]
              ],
              [sym("set!"), sym("val"), [sym("fdiv"), sym("val"), sym("pow")]]
            ],
            [
              sym("let"),
              [[sym("big256"), sym("i64"), [sym("if"), [sym(">"), sym("ae"), 256n], 1n, 0n]]],
              [sym("if"), [sym("!="), sym("big256"), 0n], [sym("set!"), sym("ae"), [sym("-"), sym("ae"), 256n]]],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 1n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4621819117588971520n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 2n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4636737291354636288n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 4n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4666723172467343360n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 8n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4726483295884279808n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 16n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 4846369599423283200n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 32n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 5085611494797045271n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 64n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 5564284217833028085n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 128n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 6521906365687930162n]]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("ae"), 256n], 0n],
                [sym("set!"), sym("pow"), [sym("fmul"), sym("pow"), [sym("bits->f64"), 8436737289693151036n]]]
              ],
              [sym("set!"), sym("val"), [sym("fmul"), sym("val"), sym("pow")]],
              [
                sym("if"),
                [sym("!="), sym("big256"), 0n],
                [sym("set!"), sym("val"), [sym("fmul"), sym("val"), [sym("bits->f64"), 8436737289693151036n]]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym("!="), sym("neg"), 0n],
        [
          sym("set!"),
          sym("val"),
          [sym("bits->f64"), [sym("xor"), [sym("f64->bits"), sym("val")], -9223372036854775808n]]
        ]
      ],
      [sym("store"), sym("f64"), [sym("i64->ptr"), sym("out")], 0n, sym("val")],
      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
    ]
  ]];
}

/**
 * Emit the gated f64 decimal parser: a frameless common-case inline fast path (1..15 digits,
 * optional fraction, no exponent, 1-load `rt_d_pow10_16` scaling), a cold slow path, and the
 * full-range out-of-line parse kernel (`rt_ffi_parse_f64_core`).
 */
// local
function xaAirRtPalFfiParseF64Routines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_parse_f64_to",
      [
        [sym("sv"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("ofv"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      sym("__sb__"),
      [
        sym("let*"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("we"), sym("i64"), [sym("val->i64"), sym("ev")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("ov")]],
          [sym("wf"), sym("i64"), [sym("val->i64"), sym("ofv")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), sym("ws"), sym("wp")],
                  [sym("or"), sym("we"), [sym("or"), sym("wo"), sym("wf")]]
                ],
                7n
              ],
              0n
            ],
            [
              sym("<"),
              [
                sym("or"),
                [sym("or"), [sym("-"), sym("ws"), 8n], sym("ws")],
                [sym("or"), [sym("-"), sym("wo"), 8n], sym("wo")]
              ],
              0n
            ],
            [sym("u>"), sym("wp"), sym("we")],
            [sym("u>"), sym("we"), 2147483648n],
            [sym("<="), sym("wf"), [sym("-"), 0n, sym("wo")]]
          ],
          [
            sym("tailcall"),
            "rt_ffi_parse_f64_to_slow",
            sym("sv"),
            sym("pv"),
            sym("ev"),
            sym("ov"),
            sym("ofv")
          ]
        ],
        [
          sym("let*"),
          [
            [sym("s"), sym("i64"), [sym("shr"), sym("ws"), 3n]],
            [sym("pos0"), sym("i64"), [sym("shr"), sym("wp"), 3n]],
            [sym("end"), sym("i64"), [sym("shr"), sym("we"), 3n]],
            [sym("out"), sym("i64"), [sym("+"), [sym("shr"), sym("wo"), 3n], [sym("sar"), sym("wf"), 3n]]]
          ],
          [sym("if"), [sym("=="), sym("pos0"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]],
          [
            sym("let"),
            [[sym("cur"), sym("i64"), sym("pos0")], [sym("m"), sym("i64"), 0n], [sym("nf"), sym("i64"), 0n]],
            [
              sym("let"),
              [
                [
                  sym("b"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s")], sym("cur")]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("b"), 45n],
                [
                  sym("progn"),
                  [sym("set!"), sym("nf"), 1n],
                  [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]],
                  [sym("if"), [sym("=="), sym("cur"), sym("end")], [sym("ret"), [sym("fix-word"), -16n]]],
                  [
                    sym("set!"),
                    sym("b"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s")], sym("cur")]]
                  ]
                ]
              ],
              [sym("if"), [sym("u>"), [sym("-"), sym("b"), 48n], 9n], [sym("ret"), [sym("fix-word"), -16n]]]
            ],
            [
              sym("while"),
              [sym("<"), sym("cur"), sym("end")],
              [
                sym("let"),
                [
                  [
                    sym("d"),
                    sym("i64"),
                    [
                      sym("-"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s")], sym("cur")]],
                      48n
                    ]
                  ]
                ],
                [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
                [sym("set!"), sym("m"), [sym("+"), [sym("*"), sym("m"), 10n], sym("d")]],
                [
                  sym("if"),
                  [sym(">="), sym("m"), 1000000000000000n],
                  [sym("tailcall"), "rt_ffi_parse_f64_core", sym("s"), sym("pos0"), sym("end"), sym("out")]
                ],
                [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("cur"), sym("end")],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s")], sym("cur")]],
                  46n
                ],
                [
                  sym("progn"),
                  [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]],
                  [
                    sym("while"),
                    [sym("<"), sym("cur"), sym("end")],
                    [
                      sym("let"),
                      [
                        [
                          sym("d"),
                          sym("i64"),
                          [
                            sym("-"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s")], sym("cur")]],
                            48n
                          ]
                        ]
                      ],
                      [sym("if"), [sym("u>"), sym("d"), 9n], [sym("break")]],
                      [sym("set!"), sym("m"), [sym("+"), [sym("*"), sym("m"), 10n], sym("d")]],
                      [sym("set!"), sym("nf"), [sym("+"), sym("nf"), 2n]],
                      [
                        sym("if"),
                        [sym("or"), [sym(">="), sym("m"), 1000000000000000n], [sym(">="), sym("nf"), 32n]],
                        [sym("tailcall"), "rt_ffi_parse_f64_core", sym("s"), sym("pos0"), sym("end"), sym("out")]
                      ],
                      [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1n]]
                    ]
                  ],
                  [sym("if"), [sym("<"), sym("nf"), 2n], [sym("ret"), [sym("fix-word"), -16n]]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("cur"), sym("end")],
              [
                sym("let"),
                [
                  [
                    sym("ec"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s")], sym("cur")]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("ec"), 101n], [sym("=="), sym("ec"), 69n]],
                  [sym("tailcall"), "rt_ffi_parse_f64_core", sym("s"), sym("pos0"), sym("end"), sym("out")]
                ]
              ]
            ],
            [
              sym("let"),
              [
                [sym("val"), sym("f64"), [sym("i64->f64"), sym("m")]],
                [sym("fdig"), sym("i64"), [sym("shr"), sym("nf"), 1n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("fdig"), 0n],
                [
                  sym("set!"),
                  sym("val"),
                  [
                    sym("fdiv"),
                    sym("val"),
                    [
                      sym("load"),
                      sym("f64"),
                      [
                        sym("i64->ptr"),
                        [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_pow10_16"]], [sym("shl"), sym("fdig"), 3n]]
                      ],
                      0n
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("nf"), 1n], 0n],
                [
                  sym("set!"),
                  sym("val"),
                  [sym("bits->f64"), [sym("xor"), [sym("f64->bits"), sym("val")], -9223372036854775808n]]
                ]
              ],
              [sym("store"), sym("f64"), [sym("i64->ptr"), sym("out")], 0n, sym("val")],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("cur"), 3n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_parse_f64_to_slow",
      [
        [sym("sv"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("ofv"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("s"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("sv")]],
          [sym("pos"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("pv")]],
          [sym("end"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ev")]],
          [sym("base"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ov")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ofv")]]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("s"), 0n], [sym("=="), sym("base"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [sym("or"), [sym("u>"), sym("pos"), sym("end")], [sym("u>"), sym("end"), 268435456n]],
          sym("__oob__")
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("end")],
        [
          sym("let"),
          [[sym("out"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("base"), sym("off")]]],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("out"), 8n],
          [sym("tailcall"), "rt_ffi_parse_f64_core", sym("s"), sym("pos"), sym("end"), sym("out")]
        ]
      ]
    ],
    xaAppendFast(
      [
        sym("routine"),
        "rt_ffi_parse_f64_core",
        [
          [sym("s"), sym("i64")],
          [sym("pos"), sym("i64")],
          [sym("end"), sym("i64")],
          [sym("out"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")]
      ],
      xaAirRtPalFfiParseF64CoreBody()
    )
  ];
}

/**
 * Cold slow paths for the zero-copy FFI scan, span-eq, copy-at, and memcpy entrypoints.
 * Kept out-of-line so the hot entrypoints contain zero calls and compile 100% frameless.
 */
// local
function xaAirRtPalFfiScanSlowRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_scan_slow",
      [
        [sym("pv"), sym("val")],
        [sym("sv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("mode"), sym("i64")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("p"),
          [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
          sym("lo"),
          [sym("call"), "rt_ffi_val_to_i64", sym("sv")],
          sym("hi"),
          [sym("call"), "rt_ffi_val_to_i64", sym("ev")]
        ],
        [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("or"), [sym("<"), sym("lo"), 0n], [sym("<"), sym("hi"), sym("lo")]],
            [sym("u>"), sym("hi"), 268435456n]
          ],
          sym("__oob__")
        ],
        [sym("if"), [sym(">"), sym("hi"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("hi")]],
        [
          sym("if"),
          [sym("=="), sym("mode"), 0n],
          [sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")],
          [sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_span_eq_slow",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("litv"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("wl"), [sym("val->i64"), sym("litv")]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wl"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("$x8"),
          [
            sym("n"),
            [sym("$x6"), [sym("-"), sym("wl"), 2n], 8n],
            sym("p"),
            [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
            sym("off"),
            [sym("call"), "rt_ffi_val_to_i64", sym("offv")]
          ],
          [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("off"), 0n], [sym("u>"), sym("n"), 268435456n]],
            sym("__oob__")
          ],
          [
            sym("$x9"),
            [sym("addr"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
            [sym("if"), [sym(">"), sym("n"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), sym("n")]],
            [
              sym("tailcall"),
              "rt_w1d_eq_bytes_val",
              sym("addr"),
              sym("n"),
              [sym("+"), [sym("-"), [sym("val->i64"), sym("litv")], 2n], 16n],
              sym("n")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_copy_at_slow",
      [
        [sym("dpv"), sym("val")],
        [sym("dov"), sym("val")],
        [sym("spv"), sym("val")],
        [sym("sov"), sym("val")],
        [sym("nv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("dp"),
          [sym("call"), "rt_ffi_val_to_u64", sym("dpv")],
          sym("doff"),
          [sym("call"), "rt_ffi_val_to_i64", sym("dov")],
          sym("sp"),
          [sym("call"), "rt_ffi_val_to_u64", sym("spv")],
          sym("soff"),
          [sym("call"), "rt_ffi_val_to_i64", sym("sov")],
          sym("n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("dp"), 0n], [sym("=="), sym("sp"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [
          sym("$x9"),
          [
            sym("d"),
            [sym("call"), "rt_ffi_ptr_add_raw", sym("dp"), sym("doff")],
            sym("s"),
            [sym("call"), "rt_ffi_ptr_add_raw", sym("sp"), sym("soff")]
          ],
          [sym("if"), [sym("or"), [sym("=="), sym("d"), 0n], [sym("=="), sym("s"), 0n]], sym("__nul__")],
          [
            sym("$x11"),
            [sym(">"), sym("n"), 0n],
            [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
            [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
          ],
          [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_memcpy_slow",
      [[sym("dstv"), sym("val")], [sym("srcv"), sym("val")], [sym("nv"), sym("val")]],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("d"),
          [sym("call"), "rt_ffi_val_to_u64", sym("dstv")],
          sym("s"),
          [sym("call"), "rt_ffi_val_to_u64", sym("srcv")],
          sym("n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("d"), 0n], [sym("=="), sym("s"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [
          sym("$x11"),
          [sym(">"), sym("n"), 0n],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
        ],
        [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
      ]
    ]
  ];
}

/**
 * Zero-copy FFI scan, span-eq & short-span memcpy routines (tier-1 sandbox=2 gated, bounds/wrap checked).
 * Frameless foreign-buffer byte-equality comparison (`ffi-memeq p1 o1 p2 o2 n`) delegating to SIMD `rt_w1d_eq_bytes_val`.
 */
// local
function xaAirRtPalFfiMemeqRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_memeq_slow",
      [
        [sym("p1v"), sym("val")],
        [sym("o1v"), sym("val")],
        [sym("p2v"), sym("val")],
        [sym("o2v"), sym("val")],
        [sym("nv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("p1"),
          [sym("call"), "rt_ffi_val_to_u64", sym("p1v")],
          sym("o1"),
          [sym("call"), "rt_ffi_val_to_i64", sym("o1v")],
          sym("p2"),
          [sym("call"), "rt_ffi_val_to_u64", sym("p2v")],
          sym("o2"),
          [sym("call"), "rt_ffi_val_to_i64", sym("o2v")],
          sym("n"),
          [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("p1"), 0n], [sym("=="), sym("p2"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          sym("__oob__")
        ],
        [
          sym("$x8"),
          [
            sym("a1"),
            [sym("call"), "rt_ffi_ptr_add_raw", sym("p1"), sym("o1")],
            sym("a2"),
            [sym("call"), "rt_ffi_ptr_add_raw", sym("p2"), sym("o2")]
          ],
          [sym("if"), [sym("or"), [sym("=="), sym("a1"), 0n], [sym("=="), sym("a2"), 0n]], sym("__nul__")],
          [
            sym("$x11"),
            [sym(">"), sym("n"), 0n],
            [sym("call"), "rt_ffi_ptr_add_raw", sym("a1"), sym("n")],
            [sym("call"), "rt_ffi_ptr_add_raw", sym("a2"), sym("n")]
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("true")]]],
          [sym("tailcall"), "rt_w1d_eq_bytes_val", sym("a1"), sym("n"), sym("a2"), sym("n")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_memeq",
      [
        [sym("p1v"), sym("val")],
        [sym("o1v"), sym("val")],
        [sym("p2v"), sym("val")],
        [sym("o2v"), sym("val")],
        [sym("nv"), sym("val")]
      ],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("wp1"),
          [sym("val->i64"), sym("p1v")],
          sym("wo1"),
          [sym("val->i64"), sym("o1v")],
          sym("wp2"),
          [sym("val->i64"), sym("p2v")],
          sym("wo2"),
          [sym("val->i64"), sym("o2v")],
          sym("wn"),
          [sym("val->i64"), sym("nv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), sym("wp1"), sym("wo1")],
                  [sym("or"), sym("wp2"), [sym("or"), sym("wo2"), sym("wn")]]
                ],
                7n
              ],
              0n
            ],
            [sym("<="), sym("wp1"), 0n],
            [sym("<="), sym("wp2"), 0n],
            [sym("<="), sym("wo1"), [sym("-"), 0n, sym("wp1")]],
            [sym("<="), sym("wo2"), [sym("-"), 0n, sym("wp2")]],
            [sym("u>"), sym("wn"), 2147483648n]
          ],
          "rt_ffi_memeq_slow",
          sym("p1v"),
          sym("o1v"),
          sym("p2v"),
          sym("o2v"),
          sym("nv")
        ],
        [
          sym("$x9"),
          [
            sym("n"),
            [sym("shr"), sym("wn"), 3n],
            sym("a1"),
            [sym("+"), [sym("shr"), sym("wp1"), 3n], [sym("sar"), sym("wo1"), 3n]],
            sym("a2"),
            [sym("+"), [sym("shr"), sym("wp2"), 3n], [sym("sar"), sym("wo2"), 3n]]
          ],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("true")]]],
          [
            sym("$x14"),
            [sym("=="), sym("n"), 4n],
            [
              sym("if"),
              [
                sym("=="),
                [sym("$x29"), [sym("i64->ptr"), sym("a1")], 0n],
                [sym("$x29"), [sym("i64->ptr"), sym("a2")], 0n]
              ],
              [sym("true")],
              [null]
            ]
          ],
          [
            sym("$x11"),
            [sym("u<="), sym("n"), 8n],
            [
              sym("$x14"),
              [sym("u>="), sym("n"), 4n],
              [
                sym("if"),
                [
                  sym("and"),
                  [
                    sym("=="),
                    [sym("$x29"), [sym("i64->ptr"), sym("a1")], 0n],
                    [sym("$x29"), [sym("i64->ptr"), sym("a2")], 0n]
                  ],
                  [
                    sym("=="),
                    [sym("$x29"), [sym("i64->ptr"), sym("a1")], [sym("-"), sym("n"), 4n]],
                    [sym("$x29"), [sym("i64->ptr"), sym("a2")], [sym("-"), sym("n"), 4n]]
                  ]
                ],
                [sym("true")],
                [null]
              ]
            ],
            [
              sym("$x14"),
              [sym("u>="), sym("n"), 2n],
              [
                sym("if"),
                [
                  sym("and"),
                  [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("a1")], 0n]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("a2")], 0n]]
                  ],
                  [
                    sym("=="),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i16"), [sym("i64->ptr"), sym("a1")], [sym("-"), sym("n"), 2n]]
                    ],
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i16"), [sym("i64->ptr"), sym("a2")], [sym("-"), sym("n"), 2n]]
                    ]
                  ]
                ],
                [sym("true")],
                [null]
              ]
            ],
            [
              sym("ret"),
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("$x5"), [sym("i64->ptr"), sym("a1")], 0n],
                  [sym("$x5"), [sym("i64->ptr"), sym("a2")], 0n]
                ],
                [sym("true")],
                [null]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("u<="), sym("n"), 32n],
            [
              sym("let"),
              [
                [sym("p1"), sym("ptr"), [sym("i64->ptr"), sym("a1")]],
                [sym("p2"), sym("ptr"), [sym("i64->ptr"), sym("a2")]]
              ],
              [
                sym("if"),
                [sym("u<="), sym("n"), 16n],
                [
                  sym("ret"),
                  [
                    sym("$x13"),
                    [
                      sym("or"),
                      [sym("xor"), [sym("load"), sym("i64"), sym("p1"), 0n], [sym("load"), sym("i64"), sym("p2"), 0n]],
                      [
                        sym("xor"),
                        [sym("load"), sym("i64"), sym("p1"), [sym("-"), sym("n"), 8n]],
                        [sym("load"), sym("i64"), sym("p2"), [sym("-"), sym("n"), 8n]]
                      ]
                    ],
                    [sym("true")],
                    [null]
                  ]
                ],
                [
                  sym("ret"),
                  [
                    sym("$x13"),
                    [
                      sym("or"),
                      [
                        sym("or"),
                        [sym("xor"), [sym("load"), sym("i64"), sym("p1"), 0n], [sym("load"), sym("i64"), sym("p2"), 0n]],
                        [sym("xor"), [sym("load"), sym("i64"), sym("p1"), 8n], [sym("load"), sym("i64"), sym("p2"), 8n]]
                      ],
                      [
                        sym("or"),
                        [
                          sym("xor"),
                          [sym("load"), sym("i64"), sym("p1"), [sym("-"), sym("n"), 16n]],
                          [sym("load"), sym("i64"), sym("p2"), [sym("-"), sym("n"), 16n]]
                        ],
                        [
                          sym("xor"),
                          [sym("load"), sym("i64"), sym("p1"), [sym("-"), sym("n"), 8n]],
                          [sym("load"), sym("i64"), sym("p2"), [sym("-"), sym("n"), 8n]]
                        ]
                      ]
                    ],
                    [sym("true")],
                    [null]
                  ]
                ]
              ]
            ]
          ],
          [sym("tailcall"), "rt_w1d_eq_bytes_val", sym("a1"), sym("n"), sym("a2"), sym("n")]
        ]
      ]
    ]
  ];
}

/** Portable stubs for the x86-64 BMI1/BMI2 LEB128/ZigZag hardware leaves on non-x86-64-SysV targets. */
export function xaAirRtPalFfiBmi2Nonx64Stubs(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_bmi2_probe",
      [[sym("dummy"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 2n]
    ],
    [
      sym("routine"),
      "rt_ffi_leb128_dec_bmi2",
      [
        [sym("s"), sym("i64")],
        [sym("pos"), sym("i64")],
        [sym("end"), sym("i64")],
        [sym("dst"), sym("i64")],
        [sym("mc"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("fix-word"), -8n]]
    ],
    [
      sym("routine"),
      "rt_ffi_leb128_enc_bmi2",
      [
        [sym("src"), sym("i64")],
        [sym("mc"), sym("i64")],
        [sym("out"), sym("i64")],
        [sym("pos"), sym("i64")],
        [sym("cap"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("fix-word"), -8n]]
    ]
  ];
}

/**
 * Frameless LEB128 and ZigZag varint decoders writing full 64-bit words directly to foreign memory. Every
 * `(data "rt_d_ffi_bmi2_flags")` site lowers to its own 8-byte cell, so only the `_core` routines read the BMI2 flag
 * (each probes once and keeps its own copy); the builtins tail-call them instead of testing a cell nothing writes.
 */
// local
function xaAirRtPalFfiLeb128ReadRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_read_leb128_core",
      [[sym("$x7"), sym("s"), sym("pos"), sym("end"), sym("out"), sym("zz")]],
      sym("val"),
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [sym("fp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ffi_bmi2_flags"]]]],
              [sym("bf"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0n]]
            ],
            [
              sym("$x13"),
              sym("bf"),
              [
                sym("progn"),
                [sym("set!"), sym("bf"), [sym("call"), "rt_ffi_bmi2_probe", 0n]],
                [sym("store"), sym("i64"), sym("fp"), 0n, sym("bf")]
              ]
            ],
            [
              sym("$x16"),
              [sym("=="), sym("bf"), 1n],
              "rt_ffi_leb128_dec_bmi2",
              sym("s"),
              sym("pos"),
              sym("end"),
              sym("out"),
              [sym("$x13"), sym("zz"), -1n, -2n]
            ]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [sym("if"), [sym(">="), sym("pos"), sym("end")], [sym("ret"), [sym("fix-word"), -8n]]],
      [
        sym("$x9"),
        [sym("b0"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("pos")]],
        [
          sym("if"),
          [sym("<"), sym("b0"), 128n],
          [
            sym("$x9"),
            [
              sym("v0"),
              [
                sym("$x13"),
                sym("zz"),
                sym("b0"),
                [sym("xor"), [sym("shr"), sym("b0"), 1n], [sym("-"), 0n, [sym("and"), sym("b0"), 1n]]]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("v0")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1n], 3n]]]
          ]
        ],
        [
          sym("$x9"),
          [sym("acc"), [sym("and"), sym("b0"), 127n], sym("p"), [sym("+"), sym("pos"), 1n], sym("sh"), 7n],
          [
            sym("if"),
            [sym(">="), [sym("-"), sym("end"), sym("pos")], 10n],
            [
              sym("$x9"),
              [sym("w"), [sym("shr"), [sym("$x6"), sym("s"), sym("pos")], 8n]],
              [
                sym("while"),
                [sym("<"), sym("sh"), 56n],
                [
                  sym("$x9"),
                  [sym("b"), [sym("and"), sym("w"), 255n]],
                  [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                  [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), [sym("and"), sym("b"), 127n], sym("sh")]],
                  [
                    sym("$x11"),
                    [sym("<"), sym("b"), 128n],
                    [
                      sym("$x12"),
                      sym("zz"),
                      [
                        sym("set!"),
                        sym("acc"),
                        [sym("xor"), [sym("shr"), sym("acc"), 1n], [sym("-"), 0n, [sym("and"), sym("acc"), 1n]]]
                      ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("acc")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p"), 3n]]]
                  ],
                  [sym("set!"), sym("w"), [sym("shr"), sym("w"), 8n]],
                  [sym("$x23"), sym("sh"), 7n]
                ]
              ]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("sh"), 63n],
            [sym("if"), [sym(">="), sym("p"), sym("end")], [sym("ret"), [sym("fix-word"), -8n]]],
            [
              sym("$x9"),
              [sym("b"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("p")]],
              [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
              [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), [sym("and"), sym("b"), 127n], sym("sh")]],
              [
                sym("$x13"),
                [sym("and"), sym("b"), 128n],
                [
                  sym("progn"),
                  [
                    sym("$x12"),
                    sym("zz"),
                    [
                      sym("set!"),
                      sym("acc"),
                      [sym("xor"), [sym("shr"), sym("acc"), 1n], [sym("-"), 0n, [sym("and"), sym("acc"), 1n]]]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("acc")],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p"), 3n]]]
                ]
              ],
              [sym("$x23"), sym("sh"), 7n]
            ]
          ],
          [sym("if"), [sym(">="), sym("p"), sym("end")], [sym("ret"), [sym("fix-word"), -8n]]],
          [
            sym("$x9"),
            [sym("b9"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("p")]],
            [sym("if"), [sym("u>"), sym("b9"), 1n], [sym("ret"), [sym("fix-word"), -8n]]],
            [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), sym("b9"), 63n]],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
            [
              sym("$x12"),
              sym("zz"),
              [
                sym("set!"),
                sym("acc"),
                [sym("xor"), [sym("shr"), sym("acc"), 1n], [sym("-"), 0n, [sym("and"), sym("acc"), 1n]]]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out")], 0n, sym("acc")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_leb128_slow",
      [
        [sym("sv"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("ofv"), sym("val")],
        [sym("zz"), sym("i64")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("s"),
          [sym("call"), "rt_ffi_val_to_u64", sym("sv")],
          sym("pos"),
          [sym("call"), "rt_ffi_val_to_i64", sym("pv")],
          sym("end"),
          [sym("call"), "rt_ffi_val_to_i64", sym("ev")],
          sym("base"),
          [sym("call"), "rt_ffi_val_to_u64", sym("ov")],
          sym("off"),
          [sym("call"), "rt_ffi_val_to_i64", sym("ofv")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("s"), 0n], [sym("=="), sym("base"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("pos"), 0n],
            [sym("u>"), sym("pos"), sym("end")],
            [sym("u>"), sym("end"), 268435456n]
          ],
          sym("__oob__")
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("end")],
        [
          sym("$x9"),
          [sym("out"), [sym("call"), "rt_ffi_ptr_add_raw", sym("base"), sym("off")]],
          [sym("if"), [sym("=="), sym("out"), 0n], sym("__nul__")],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("out"), 8n],
          [
            sym("tailcall"),
            "rt_ffi_read_leb128_core",
            sym("s"),
            sym("pos"),
            sym("end"),
            sym("out"),
            sym("zz")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_leb128_to",
      [
        [sym("sv"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("ofv"), sym("val")]
      ],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("sv")],
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("we"),
          [sym("val->i64"), sym("ev")],
          sym("wo"),
          [sym("val->i64"), sym("ov")],
          sym("wf"),
          [sym("val->i64"), sym("ofv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), sym("ws"), sym("wp")],
                  [sym("or"), sym("we"), [sym("or"), sym("wo"), sym("wf")]]
                ],
                7n
              ],
              0n
            ],
            [sym("<="), sym("ws"), 0n],
            [sym("<="), sym("wo"), 0n],
            [sym("<="), sym("wf"), [sym("-"), 0n, sym("wo")]],
            [sym("u>"), sym("wp"), sym("we")],
            [sym("u>"), sym("we"), 2147483648n]
          ],
          "rt_ffi_read_leb128_slow",
          sym("sv"),
          sym("pv"),
          sym("ev"),
          sym("ov"),
          sym("ofv"),
          0n
        ],
        [
          sym("tailcall"),
          "rt_ffi_read_leb128_core",
          [sym("shr"), sym("ws"), 3n],
          [sym("shr"), sym("wp"), 3n],
          [sym("shr"), sym("we"), 3n],
          [sym("+"), [sym("shr"), sym("wo"), 3n], [sym("sar"), sym("wf"), 3n]],
          0n
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_zigzag_to",
      [
        [sym("sv"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("ofv"), sym("val")]
      ],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("sv")],
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("we"),
          [sym("val->i64"), sym("ev")],
          sym("wo"),
          [sym("val->i64"), sym("ov")],
          sym("wf"),
          [sym("val->i64"), sym("ofv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), sym("ws"), sym("wp")],
                  [sym("or"), sym("we"), [sym("or"), sym("wo"), sym("wf")]]
                ],
                7n
              ],
              0n
            ],
            [sym("<="), sym("ws"), 0n],
            [sym("<="), sym("wo"), 0n],
            [sym("<="), sym("wf"), [sym("-"), 0n, sym("wo")]],
            [sym("u>"), sym("wp"), sym("we")],
            [sym("u>"), sym("we"), 2147483648n]
          ],
          "rt_ffi_read_leb128_slow",
          sym("sv"),
          sym("pv"),
          sym("ev"),
          sym("ov"),
          sym("ofv"),
          1n
        ],
        [
          sym("tailcall"),
          "rt_ffi_read_leb128_core",
          [sym("shr"), sym("ws"), 3n],
          [sym("shr"), sym("wp"), 3n],
          [sym("shr"), sym("we"), 3n],
          [sym("+"), [sym("shr"), sym("wo"), 3n], [sym("sar"), sym("wf"), 3n]],
          1n
        ]
      ]
    ]
  ];
}

/** Frameless LEB128 and ZigZag varint encoders writing directly to foreign buffers (atomic on buffer full). */
// local
function xaAirRtPalFfiLeb128WriteRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_write_leb128_core",
      [[sym("$x7"), sym("out"), sym("pos"), sym("cap"), sym("u")]],
      sym("val"),
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [sym("fp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ffi_bmi2_flags"]]]],
              [sym("bf"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0n]]
            ],
            [
              sym("$x13"),
              sym("bf"),
              [
                sym("progn"),
                [sym("set!"), sym("bf"), [sym("call"), "rt_ffi_bmi2_probe", 0n]],
                [sym("store"), sym("i64"), sym("fp"), 0n, sym("bf")]
              ]
            ],
            [
              sym("$x16"),
              [sym("=="), sym("bf"), 1n],
              "rt_ffi_leb128_enc_bmi2",
              sym("u"),
              -1n,
              sym("out"),
              sym("pos"),
              sym("cap")
            ]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [sym("if"), [sym(">="), sym("pos"), sym("cap")], [sym("ret"), [sym("fix-word"), -8n]]],
      [
        sym("$x11"),
        [sym("u<"), sym("u"), 128n],
        [sym("$x4"), [sym("i64->ptr"), sym("out")], sym("pos"), sym("u")],
        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), 1n], 3n]]]
      ],
      [
        sym("if"),
        [sym(">="), [sym("-"), sym("cap"), sym("pos")], 10n],
        [
          sym("$x9"),
          [sym("p"), sym("pos"), sym("v"), sym("u")],
          [
            sym("while"),
            [sym("u>="), sym("v"), 128n],
            [
              sym("$x4"),
              [sym("i64->ptr"), sym("out")],
              sym("p"),
              [sym("or"), [sym("and"), sym("v"), 127n], 128n]
            ],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
            [sym("set!"), sym("v"), [sym("shr"), sym("v"), 7n]]
          ],
          [sym("$x4"), [sym("i64->ptr"), sym("out")], sym("p"), sym("v")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p"), 1n], 3n]]]
        ]
      ],
      [
        sym("$x9"),
        [true, sym("u"), sym("need"), 1n],
        [
          sym("while"),
          [sym("u>="), true, 128n],
          [sym("set!"), true, [sym("shr"), true, 7n]],
          [sym("$x23"), sym("need"), 1n]
        ],
        [
          sym("if"),
          [sym(">"), [sym("+"), sym("pos"), sym("need")], sym("cap")],
          [sym("ret"), [sym("fix-word"), -8n]]
        ],
        [
          sym("$x9"),
          [sym("p"), sym("pos"), sym("v"), sym("u")],
          [
            sym("while"),
            [sym("u>="), sym("v"), 128n],
            [
              sym("$x4"),
              [sym("i64->ptr"), sym("out")],
              sym("p"),
              [sym("or"), [sym("and"), sym("v"), 127n], 128n]
            ],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
            [sym("set!"), sym("v"), [sym("shr"), sym("v"), 7n]]
          ],
          [sym("$x4"), [sym("i64->ptr"), sym("out")], sym("p"), sym("v")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("p"), 1n], 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_leb128_slow",
      [
        [sym("ov"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("cv"), sym("val")],
        [sym("vv"), sym("val")],
        [sym("zz"), sym("i64")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("out"),
          [sym("call"), "rt_ffi_val_to_u64", sym("ov")],
          sym("pos"),
          [sym("call"), "rt_ffi_val_to_i64", sym("pv")],
          sym("cap"),
          [sym("call"), "rt_ffi_val_to_i64", sym("cv")]
        ],
        [sym("if"), [sym("=="), sym("out"), 0n], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("pos"), 0n],
            [sym("u>"), sym("pos"), sym("cap")],
            [sym("u>"), sym("cap"), 268435456n]
          ],
          sym("__oob__")
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("out"), sym("cap")],
        [
          sym("$x13"),
          sym("zz"),
          [
            sym("$x9"),
            [sym("u"), [sym("call"), "rt_ffi_val_to_u64", sym("vv")]],
            [sym("tailcall"), "rt_ffi_write_leb128_core", sym("out"), sym("pos"), sym("cap"), sym("u")]
          ],
          [
            sym("$x9"),
            [sym("v"), [sym("call"), "rt_ffi_val_to_i64", sym("vv")]],
            [
              sym("tailcall"),
              "rt_ffi_write_leb128_core",
              sym("out"),
              sym("pos"),
              sym("cap"),
              [sym("xor"), [sym("shl"), sym("v"), 1n], [sym("sar"), sym("v"), 63n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_leb128",
      [[sym("ov"), sym("val")], [sym("pv"), sym("val")], [sym("cv"), sym("val")], [sym("vv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("wo"),
          [sym("val->i64"), sym("ov")],
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("wc"),
          [sym("val->i64"), sym("cv")],
          sym("wv"),
          [sym("val->i64"), sym("vv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [sym("and"), [sym("or"), [sym("or"), sym("wo"), sym("wp")], [sym("or"), sym("wc"), sym("wv")]], 7n],
              0n
            ],
            [sym("<="), sym("wo"), 0n],
            [sym("<"), sym("wv"), 0n],
            [sym("u>"), sym("wp"), sym("wc")],
            [sym("u>"), sym("wc"), 2147483648n]
          ],
          "rt_ffi_write_leb128_slow",
          sym("ov"),
          sym("pv"),
          sym("cv"),
          sym("vv"),
          0n
        ],
        [
          sym("tailcall"),
          "rt_ffi_write_leb128_core",
          [sym("shr"), sym("wo"), 3n],
          [sym("shr"), sym("wp"), 3n],
          [sym("shr"), sym("wc"), 3n],
          [sym("shr"), sym("wv"), 3n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_zigzag",
      [[sym("ov"), sym("val")], [sym("pv"), sym("val")], [sym("cv"), sym("val")], [sym("vv"), sym("val")]],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("wo"),
          [sym("val->i64"), sym("ov")],
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("wc"),
          [sym("val->i64"), sym("cv")],
          sym("wv"),
          [sym("val->i64"), sym("vv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [sym("and"), [sym("or"), [sym("or"), sym("wo"), sym("wp")], [sym("or"), sym("wc"), sym("wv")]], 7n],
              0n
            ],
            [sym("<="), sym("wo"), 0n],
            [sym("u>"), sym("wp"), sym("wc")],
            [sym("u>"), sym("wc"), 2147483648n]
          ],
          "rt_ffi_write_leb128_slow",
          sym("ov"),
          sym("pv"),
          sym("cv"),
          sym("vv"),
          1n
        ],
        [
          sym("$x9"),
          [sym("v"), [sym("sar"), sym("wv"), 3n]],
          [
            sym("tailcall"),
            "rt_ffi_write_leb128_core",
            [sym("shr"), sym("wo"), 3n],
            [sym("shr"), sym("wp"), 3n],
            [sym("shr"), sym("wc"), 3n],
            [sym("xor"), [sym("shl"), sym("v"), 1n], [sym("sar"), sym("v"), 63n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_zigzag_from_slow",
      [
        [sym("sv"), sym("val")],
        [sym("sfv"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("cv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("s"),
          [sym("call"), "rt_ffi_val_to_u64", sym("sv")],
          sym("sf"),
          [sym("call"), "rt_ffi_val_to_i64", sym("sfv")],
          sym("out"),
          [sym("call"), "rt_ffi_val_to_u64", sym("ov")],
          sym("pos"),
          [sym("call"), "rt_ffi_val_to_i64", sym("pv")],
          sym("cap"),
          [sym("call"), "rt_ffi_val_to_i64", sym("cv")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("s"), 0n], [sym("=="), sym("out"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("pos"), 0n],
            [sym("u>"), sym("pos"), sym("cap")],
            [sym("u>"), sym("cap"), 268435456n]
          ],
          sym("__oob__")
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("out"), sym("cap")],
        [
          sym("$x9"),
          [sym("saddr"), [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("sf")]],
          [sym("$x13"), sym("saddr"), sym("__nul__")],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("saddr"), 8n],
          [
            sym("$x9"),
            [sym("v"), [sym("$x6"), sym("saddr"), 0n]],
            [
              sym("tailcall"),
              "rt_ffi_write_leb128_core",
              sym("out"),
              sym("pos"),
              sym("cap"),
              [sym("xor"), [sym("shl"), sym("v"), 1n], [sym("sar"), sym("v"), 63n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_zigzag_from",
      [
        [sym("sv"), sym("val")],
        [sym("sfv"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("cv"), sym("val")]
      ],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("sv")],
          sym("wsf"),
          [sym("val->i64"), sym("sfv")],
          sym("wo"),
          [sym("val->i64"), sym("ov")],
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("wc"),
          [sym("val->i64"), sym("cv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), sym("ws"), sym("wsf")],
                  [sym("or"), sym("wo"), [sym("or"), sym("wp"), sym("wc")]]
                ],
                7n
              ],
              0n
            ],
            [sym("<="), sym("ws"), 0n],
            [sym("<="), sym("wo"), 0n],
            [sym("<="), sym("wsf"), [sym("-"), 0n, sym("ws")]],
            [sym("u>"), sym("wp"), sym("wc")],
            [sym("u>"), sym("wc"), 2147483648n]
          ],
          "rt_ffi_write_zigzag_from_slow",
          sym("sv"),
          sym("sfv"),
          sym("ov"),
          sym("pv"),
          sym("cv")
        ],
        [
          sym("$x9"),
          [sym("v"), [sym("$x6"), [sym("+"), [sym("shr"), sym("ws"), 3n], [sym("sar"), sym("wsf"), 3n]], 0n]],
          [
            sym("tailcall"),
            "rt_ffi_write_leb128_core",
            [sym("shr"), sym("wo"), 3n],
            [sym("shr"), sym("wp"), 3n],
            [sym("shr"), sym("wc"), 3n],
            [sym("xor"), [sym("shl"), sym("v"), 1n], [sym("sar"), sym("v"), 63n]]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Bulk frameless non-overlapping ZigZag LEB128 array decoder (`ffi-read-zigzag-array`).
 * Source and destination buffers must not overlap (same contract as `ffi-memcpy` / `ffi-copy-at`).
 */
// local
function xaAirRtPalFfiLeb128ReadArrayRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_read_zigzag_arr_core",
      [[sym("$x7"), sym("s"), sym("pos"), sym("end"), sym("dst"), sym("cnt")]],
      sym("val"),
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [sym("fp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ffi_bmi2_flags"]]]],
              [sym("bf"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0n]]
            ],
            [
              sym("$x13"),
              sym("bf"),
              [
                sym("progn"),
                [sym("set!"), sym("bf"), [sym("call"), "rt_ffi_bmi2_probe", 0n]],
                [sym("store"), sym("i64"), sym("fp"), 0n, sym("bf")]
              ]
            ],
            [
              sym("$x16"),
              [sym("=="), sym("bf"), 1n],
              "rt_ffi_leb128_dec_bmi2",
              sym("s"),
              sym("pos"),
              sym("end"),
              sym("dst"),
              sym("cnt")
            ]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [
        sym("$x9"),
        [
          sym("p"),
          sym("pos"),
          sym("d"),
          sym("dst"),
          sym("rem"),
          sym("cnt"),
          sym("safe"),
          [sym("-"), sym("end"), 10n]
        ],
        [
          sym("while"),
          [sym("and"), [sym(">"), sym("rem"), 0n], [sym("<="), sym("p"), sym("safe")]],
          [
            sym("$x9"),
            [sym("w"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("s")], sym("p")]],
            [
              sym("$x13"),
              [sym("and"), sym("w"), 128n],
              [
                sym("$x9"),
                [sym("b0"), [sym("and"), sym("w"), 127n]],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("d")],
                  0n,
                  [sym("xor"), [sym("shr"), sym("b0"), 1n], [sym("-"), 0n, [sym("and"), sym("b0"), 1n]]]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
              ],
              [
                sym("$x9"),
                [
                  sym("acc"),
                  [sym("and"), sym("w"), 127n],
                  sym("rw"),
                  [sym("shr"), sym("w"), 8n],
                  sym("sh"),
                  7n,
                  sym("done"),
                  0n
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                [
                  sym("while"),
                  [sym("and"), [sym("<"), sym("sh"), 56n], [sym("=="), sym("done"), 0n]],
                  [
                    sym("$x9"),
                    [sym("b"), [sym("and"), sym("rw"), 255n]],
                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                    [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), [sym("and"), sym("b"), 127n], sym("sh")]],
                    [
                      sym("if"),
                      [sym("<"), sym("b"), 128n],
                      [sym("set!"), sym("done"), 1n],
                      [sym("progn"), [sym("set!"), sym("rw"), [sym("shr"), sym("rw"), 8n]], [sym("$x23"), sym("sh"), 7n]]
                    ]
                  ]
                ],
                [
                  sym("$x13"),
                  sym("done"),
                  [
                    sym("$x9"),
                    [sym("b8"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("p")]],
                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                    [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), [sym("and"), sym("b8"), 127n], 56n]],
                    [
                      sym("if"),
                      [sym(">="), sym("b8"), 128n],
                      [
                        sym("$x9"),
                        [sym("b9"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("p")]],
                        [sym("if"), [sym("u>"), sym("b9"), 1n], [sym("ret"), [sym("fix-word"), -8n]]],
                        [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), sym("b9"), 63n]],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("d")],
                  0n,
                  [sym("xor"), [sym("shr"), sym("acc"), 1n], [sym("-"), 0n, [sym("and"), sym("acc"), 1n]]]
                ]
              ]
            ]
          ],
          [sym("$x23"), sym("d"), 8n],
          [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
        ],
        [
          sym("while"),
          [sym(">"), sym("rem"), 0n],
          [sym("if"), [sym(">="), sym("p"), sym("end")], [sym("ret"), [sym("fix-word"), -8n]]],
          [
            sym("$x9"),
            [sym("b0"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("p")]],
            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
            [
              sym("if"),
              [sym("<"), sym("b0"), 128n],
              [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), sym("d")],
                0n,
                [sym("xor"), [sym("shr"), sym("b0"), 1n], [sym("-"), 0n, [sym("and"), sym("b0"), 1n]]]
              ],
              [
                sym("$x9"),
                [sym("acc"), [sym("and"), sym("b0"), 127n], sym("sh"), 7n, sym("done"), 0n],
                [
                  sym("while"),
                  [sym("and"), [sym("<"), sym("sh"), 63n], [sym("=="), sym("done"), 0n]],
                  [sym("if"), [sym(">="), sym("p"), sym("end")], [sym("ret"), [sym("fix-word"), -8n]]],
                  [
                    sym("$x9"),
                    [sym("b"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("p")]],
                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                    [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), [sym("and"), sym("b"), 127n], sym("sh")]],
                    [
                      sym("$x13"),
                      [sym("and"), sym("b"), 128n],
                      [sym("set!"), sym("done"), 1n],
                      [sym("$x23"), sym("sh"), 7n]
                    ]
                  ]
                ],
                [
                  sym("$x13"),
                  sym("done"),
                  [
                    sym("progn"),
                    [sym("if"), [sym(">="), sym("p"), sym("end")], [sym("ret"), [sym("fix-word"), -8n]]],
                    [
                      sym("$x9"),
                      [sym("b9"), [sym("$x5"), [sym("i64->ptr"), sym("s")], sym("p")]],
                      [sym("if"), [sym("u>"), sym("b9"), 1n], [sym("ret"), [sym("fix-word"), -8n]]],
                      [sym("set!"), sym("acc"), [sym("$x20"), sym("acc"), sym("b9"), 63n]],
                      [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("d")],
                  0n,
                  [sym("xor"), [sym("shr"), sym("acc"), 1n], [sym("-"), 0n, [sym("and"), sym("acc"), 1n]]]
                ]
              ]
            ]
          ],
          [sym("$x23"), sym("d"), 8n],
          [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_zigzag_arr_slow",
      [
        [sym("sv"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("dv"), sym("val")],
        [sym("cv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("s"),
          [sym("call"), "rt_ffi_val_to_u64", sym("sv")],
          sym("pos"),
          [sym("call"), "rt_ffi_val_to_i64", sym("pv")],
          sym("end"),
          [sym("call"), "rt_ffi_val_to_i64", sym("ev")],
          sym("dst"),
          [sym("call"), "rt_ffi_val_to_u64", sym("dv")],
          sym("cnt"),
          [sym("call"), "rt_ffi_val_to_i64", sym("cv")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("s"), 0n], [sym("=="), sym("dst"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("pos"), 0n],
            [sym("u>"), sym("pos"), sym("end")],
            [sym("u>"), sym("end"), 268435456n],
            [sym("<"), sym("cnt"), 0n],
            [sym("u>"), sym("cnt"), 33554432n]
          ],
          sym("__oob__")
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("end")],
        [
          sym("if"),
          [sym(">"), sym("cnt"), 0n],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("dst"), [sym("shl"), sym("cnt"), 3n]]
        ],
        [
          sym("tailcall"),
          "rt_ffi_read_zigzag_arr_core",
          sym("s"),
          sym("pos"),
          sym("end"),
          sym("dst"),
          sym("cnt")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_zigzag_array",
      [
        [sym("sv"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("ev"), sym("val")],
        [sym("dv"), sym("val")],
        [sym("cv"), sym("val")]
      ],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("sv")],
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("we"),
          [sym("val->i64"), sym("ev")],
          sym("wd"),
          [sym("val->i64"), sym("dv")],
          sym("wc"),
          [sym("val->i64"), sym("cv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), sym("ws"), sym("wp")],
                  [sym("or"), sym("we"), [sym("or"), sym("wd"), sym("wc")]]
                ],
                7n
              ],
              0n
            ],
            [sym("<="), sym("ws"), 0n],
            [sym("<="), sym("wd"), 0n],
            [sym("u>"), sym("wp"), sym("we")],
            [sym("u>"), sym("we"), 2147483648n],
            [sym("u>"), sym("wc"), 268435456n]
          ],
          "rt_ffi_read_zigzag_arr_slow",
          sym("sv"),
          sym("pv"),
          sym("ev"),
          sym("dv"),
          sym("cv")
        ],
        [
          sym("tailcall"),
          "rt_ffi_read_zigzag_arr_core",
          [sym("shr"), sym("ws"), 3n],
          [sym("shr"), sym("wp"), 3n],
          [sym("shr"), sym("we"), 3n],
          [sym("shr"), sym("wd"), 3n],
          [sym("shr"), sym("wc"), 3n]
        ]
      ]
    ]
  ];
}

/** Bulk frameless non-overlapping ZigZag LEB128 array encoder (`ffi-write-zigzag-array`). */
// local
function xaAirRtPalFfiLeb128WriteArrayRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_write_zigzag_arr_core",
      [[sym("$x7"), sym("src"), sym("cnt"), sym("out"), sym("pos"), sym("cap")]],
      sym("val"),
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [sym("fp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_ffi_bmi2_flags"]]]],
              [sym("bf"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0n]]
            ],
            [
              sym("$x13"),
              sym("bf"),
              [
                sym("progn"),
                [sym("set!"), sym("bf"), [sym("call"), "rt_ffi_bmi2_probe", 0n]],
                [sym("store"), sym("i64"), sym("fp"), 0n, sym("bf")]
              ]
            ],
            [
              sym("$x16"),
              [sym("=="), sym("bf"), 1n],
              "rt_ffi_leb128_enc_bmi2",
              sym("src"),
              sym("cnt"),
              sym("out"),
              sym("pos"),
              sym("cap")
            ]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [
        sym("$x9"),
        [sym("s"), sym("src"), sym("rem"), sym("cnt"), sym("p"), sym("pos")],
        [
          sym("while"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("$x8"),
            [
              sym("sv"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), sym("s")], 0n],
              sym("u"),
              [sym("xor"), [sym("shl"), sym("sv"), 1n], [sym("sar"), sym("sv"), 63n]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("<"), sym("p"), sym("cap")], [sym("u<"), sym("u"), 128n]],
              [
                sym("progn"),
                [sym("$x4"), [sym("i64->ptr"), sym("out")], sym("p"), sym("u")],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
              ],
              [
                sym("if"),
                [sym(">="), [sym("-"), sym("cap"), sym("p")], 10n],
                [
                  sym("progn"),
                  [
                    sym("while"),
                    [sym("u>="), sym("u"), 128n],
                    [
                      sym("$x4"),
                      [sym("i64->ptr"), sym("out")],
                      sym("p"),
                      [sym("or"), [sym("and"), sym("u"), 127n], 128n]
                    ],
                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                    [sym("set!"), sym("u"), [sym("shr"), sym("u"), 7n]]
                  ],
                  [sym("$x4"), [sym("i64->ptr"), sym("out")], sym("p"), sym("u")],
                  [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
                ],
                [
                  sym("$x9"),
                  [true, sym("u"), sym("need"), 1n],
                  [
                    sym("while"),
                    [sym("u>="), true, 128n],
                    [sym("set!"), true, [sym("shr"), true, 7n]],
                    [sym("$x23"), sym("need"), 1n]
                  ],
                  [
                    sym("if"),
                    [sym(">"), [sym("+"), sym("p"), sym("need")], sym("cap")],
                    [sym("ret"), [sym("fix-word"), -8n]]
                  ],
                  [
                    sym("while"),
                    [sym("u>="), sym("u"), 128n],
                    [
                      sym("$x4"),
                      [sym("i64->ptr"), sym("out")],
                      sym("p"),
                      [sym("or"), [sym("and"), sym("u"), 127n], 128n]
                    ],
                    [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]],
                    [sym("set!"), sym("u"), [sym("shr"), sym("u"), 7n]]
                  ],
                  [sym("$x4"), [sym("i64->ptr"), sym("out")], sym("p"), sym("u")],
                  [sym("set!"), sym("p"), [sym("+"), sym("p"), 1n]]
                ]
              ]
            ]
          ],
          [sym("$x23"), sym("s"), 8n],
          [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("p"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_zigzag_arr_slow",
      [
        [sym("sv"), sym("val")],
        [sym("cv"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("capv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x8"),
        [
          sym("s"),
          [sym("call"), "rt_ffi_val_to_u64", sym("sv")],
          sym("cnt"),
          [sym("call"), "rt_ffi_val_to_i64", sym("cv")],
          sym("out"),
          [sym("call"), "rt_ffi_val_to_u64", sym("ov")],
          sym("pos"),
          [sym("call"), "rt_ffi_val_to_i64", sym("pv")],
          sym("cap"),
          [sym("call"), "rt_ffi_val_to_i64", sym("capv")]
        ],
        [sym("if"), [sym("or"), [sym("=="), sym("s"), 0n], [sym("=="), sym("out"), 0n]], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("cnt"), 0n],
            [sym("u>"), sym("cnt"), 33554432n],
            [sym("<"), sym("pos"), 0n],
            [sym("u>"), sym("pos"), sym("cap")],
            [sym("u>"), sym("cap"), 268435456n]
          ],
          sym("__oob__")
        ],
        [
          sym("if"),
          [sym(">"), sym("cnt"), 0n],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), [sym("shl"), sym("cnt"), 3n]]
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("out"), sym("cap")],
        [
          sym("tailcall"),
          "rt_ffi_write_zigzag_arr_core",
          sym("s"),
          sym("cnt"),
          sym("out"),
          sym("pos"),
          sym("cap")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_zigzag_array",
      [
        [sym("sv"), sym("val")],
        [sym("cv"), sym("val")],
        [sym("ov"), sym("val")],
        [sym("pv"), sym("val")],
        [sym("capv"), sym("val")]
      ],
      sym("val"),
      sym("__sb__"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("sv")],
          sym("wc"),
          [sym("val->i64"), sym("cv")],
          sym("wo"),
          [sym("val->i64"), sym("ov")],
          sym("wp"),
          [sym("val->i64"), sym("pv")],
          sym("wcap"),
          [sym("val->i64"), sym("capv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [
              sym("!="),
              [
                sym("and"),
                [
                  sym("or"),
                  [sym("or"), sym("ws"), sym("wc")],
                  [sym("or"), sym("wo"), [sym("or"), sym("wp"), sym("wcap")]]
                ],
                7n
              ],
              0n
            ],
            [sym("<="), sym("ws"), 0n],
            [sym("<="), sym("wo"), 0n],
            [sym("u>"), sym("wc"), 268435456n],
            [sym("u>"), sym("wp"), sym("wcap")],
            [sym("u>"), sym("wcap"), 2147483648n]
          ],
          "rt_ffi_write_zigzag_arr_slow",
          sym("sv"),
          sym("cv"),
          sym("ov"),
          sym("pv"),
          sym("capv")
        ],
        [
          sym("tailcall"),
          "rt_ffi_write_zigzag_arr_core",
          [sym("shr"), sym("ws"), 3n],
          [sym("shr"), sym("wc"), 3n],
          [sym("shr"), sym("wo"), 3n],
          [sym("shr"), sym("wp"), 3n],
          [sym("shr"), sym("wcap"), 3n]
        ]
      ]
    ]
  ];
}

/** Zero-division SWAR8 decimal i64 formatter writing signed 64-bit ASCII digits into foreign memory (`ffi-write-i64-dec`). */
// local
function xaAirRtPalFfiWriteI64DecRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_write_i64_dec_core",
      [
        [sym("out"), sym("i64")],
        [sym("pos"), sym("i64")],
        [sym("cap"), sym("i64")],
        [sym("v"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0n], 1n, 0n]],
          [sym("m"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0n], [sym("-"), 0n, sym("v")], sym("v")]]
        ],
        [
          sym("if"),
          [sym("u<"), sym("m"), 100000000n],
          [
            sym("let*"),
            [
              [sym("d"), sym("i64"), xaAirRtW1nDlen8(sym("m"))],
              [sym("need"), sym("i64"), [sym("+"), sym("d"), sym("neg")]]
            ],
            [
              sym("if"),
              [sym(">"), [sym("+"), sym("pos"), sym("need")], sym("cap")],
              [sym("ret"), [sym("fix-word"), -8n]]
            ],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out"), sym("pos")]]]],
              [
                sym("if"),
                [sym("!="), sym("neg"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i8"), sym("p"), 0n, [sym("trunc"), sym("i8"), 45n]],
                  [sym("set!"), sym("p"), [sym("ptr+"), sym("p"), 1n]]
                ]
              ],
              xaAirRtW1nPutD8(sym("p"), sym("m"), sym("d")),
              [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), sym("need")], 3n]]]
            ]
          ],
          [
            sym("if"),
            [sym("u<"), sym("m"), 10000000000000000n],
            [
              sym("let*"),
              [
                [sym("hi"), sym("i64"), [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867n], 26n]],
                [sym("lo"), sym("i64"), [sym("-"), sym("m"), [sym("*"), sym("hi"), 100000000n]]],
                [sym("hd"), sym("i64"), xaAirRtW1nDlen8(sym("hi"))],
                [sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("hd"), 8n], sym("neg")]]
              ],
              [
                sym("if"),
                [sym(">"), [sym("+"), sym("pos"), sym("need")], sym("cap")],
                [sym("ret"), [sym("fix-word"), -8n]]
              ],
              [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out"), sym("pos")]]]],
                [
                  sym("if"),
                  [sym("!="), sym("neg"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i8"), sym("p"), 0n, [sym("trunc"), sym("i8"), 45n]],
                    [sym("set!"), sym("p"), [sym("ptr+"), sym("p"), 1n]]
                  ]
                ],
                xaAirRtW1nPutD8(sym("p"), sym("hi"), sym("hd")),
                [
                  sym("let*"),
                  xaAirRtW1nSwar8Binds(sym("lo"), sym("dw_lo")),
                  [sym("store"), sym("i64"), sym("p"), sym("hd"), sym("dw_lo")]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), sym("need")], 3n]]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("q1"), sym("i64"), [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867n], 26n]],
                [sym("lo"), sym("i64"), [sym("-"), sym("m"), [sym("*"), sym("q1"), 100000000n]]],
                [sym("top"), sym("i64"), [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867n], 26n]],
                [sym("mid"), sym("i64"), [sym("-"), sym("q1"), [sym("*"), sym("top"), 100000000n]]],
                [
                  sym("td"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("u<"), sym("top"), 100n],
                    [sym("if"), [sym("u<"), sym("top"), 10n], 1n, 2n],
                    [sym("if"), [sym("u<"), sym("top"), 1000n], 3n, 4n]
                  ]
                ],
                [sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("td"), 16n], sym("neg")]]
              ],
              [
                sym("if"),
                [sym(">"), [sym("+"), sym("pos"), sym("need")], sym("cap")],
                [sym("ret"), [sym("fix-word"), -8n]]
              ],
              [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out"), sym("pos")]]]],
                [
                  sym("if"),
                  [sym("!="), sym("neg"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i8"), sym("p"), 0n, [sym("trunc"), sym("i8"), 45n]],
                    [sym("set!"), sym("p"), [sym("ptr+"), sym("p"), 1n]]
                  ]
                ],
                xaAirRtW1nPutD8(sym("p"), sym("top"), sym("td")),
                [
                  sym("let*"),
                  xaAirRtW1nSwar8Binds(sym("mid"), sym("dw_mid")),
                  [sym("store"), sym("i64"), sym("p"), sym("td"), sym("dw_mid")]
                ],
                [
                  sym("let*"),
                  xaAirRtW1nSwar8Binds(sym("lo"), sym("dw_lo")),
                  [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("td"), 8n], sym("dw_lo")]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), sym("need")], 3n]]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_i64_dec_slow",
      [[sym("ov"), sym("val")], [sym("pv"), sym("val")], [sym("cv"), sym("val")], [sym("vv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("out"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ov")]],
          [sym("pos"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("pv")]],
          [sym("cap"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("cv")]]
        ],
        [sym("if"), [sym("=="), sym("out"), 0n], sym("__nul__")],
        [
          sym("if"),
          [
            sym("or"),
            [sym("<"), sym("pos"), 0n],
            [sym("u>"), sym("pos"), sym("cap")],
            [sym("u>"), sym("cap"), 268435456n]
          ],
          sym("__oob__")
        ],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("out"), sym("cap")],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("vv")]]],
          [sym("tailcall"), "rt_ffi_write_i64_dec_core", sym("out"), sym("pos"), sym("cap"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_i64_dec",
      [[sym("ov"), sym("val")], [sym("pv"), sym("val")], [sym("cv"), sym("val")], [sym("vv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      sym("__sb__"),
      [
        sym("let"),
        [
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("ov")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wc"), sym("i64"), [sym("val->i64"), sym("cv")]],
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("vv")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [
              sym("!="),
              [sym("and"), [sym("or"), [sym("or"), sym("wo"), sym("wp")], [sym("or"), sym("wc"), sym("wv")]], 7n],
              0n
            ],
            [sym("<="), sym("wo"), 0n],
            [sym("u>"), sym("wp"), sym("wc")],
            [sym("u>"), sym("wc"), 2147483648n]
          ],
          [sym("tailcall"), "rt_ffi_write_i64_dec_slow", sym("ov"), sym("pv"), sym("cv"), sym("vv")]
        ],
        [
          sym("tailcall"),
          "rt_ffi_write_i64_dec_core",
          [sym("shr"), sym("wo"), 3n],
          [sym("shr"), sym("wp"), 3n],
          [sym("shr"), sym("wc"), 3n],
          [sym("sar"), sym("wv"), 3n]
        ]
      ]
    ]
  ];
}

/** Builtins (ffi-read/write-f32, ffi-read/write-u32-be, ffi-read/write-u64-be): IEEE-754 binary32 & big-endian scalar FFI. */
// local
function xaAirRtPalFfiBeF32Routines(): unknown {
  return xaAirRtPalFfiScalarList([
    [
      sym("ru"),
      "rt_ffi_read_f32_u",
      4n,
      [
        sym("ret"),
        [sym("f32->f64"), [sym("load"), sym("f32"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]]
      ],
      [sym("ret"), [sym("f32->f64"), [sym("load"), sym("f32"), [sym("i64->ptr"), sym("addr")], 0n]]]
    ],
    [
      sym("wu"),
      "rt_ffi_write_f32_u",
      4n,
      [
        sym("progn"),
        [
          sym("store"),
          sym("f32"),
          [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]],
          0n,
          [sym("f64->f32"), sym("x")]
        ],
        [sym("ret"), [null]]
      ],
      [
        sym("progn"),
        [sym("store"), sym("f32"), [sym("i64->ptr"), sym("addr")], 0n, [sym("f64->f32"), sym("x")]],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("w"),
      "rt_ffi_write_f32",
      4n,
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              [
                sym("let"),
                [[sym("bits"), sym("i32"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("v")]]],
                [sym("store"), sym("i32"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n, sym("bits")],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), 4n],
        [
          sym("let"),
          [[sym("bits"), sym("i32"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("v")]]],
          [sym("store"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0n, sym("bits")],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("r"),
      "rt_ffi_read_u32_be",
      4n,
      [
        sym("ret"),
        [
          sym("i64->val"),
          [
            sym("shl"),
            [
              sym("zext"),
              sym("i64"),
              [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]]
            ],
            3n
          ]
        ]
      ],
      [
        sym("ret"),
        [
          sym("i64->val"),
          [
            sym("shl"),
            [
              sym("zext"),
              sym("i64"),
              [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0n]]
            ],
            3n
          ]
        ]
      ]
    ],
    [
      sym("w"),
      "rt_ffi_write_u32_be",
      4n,
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wv")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [
              [sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]],
              [sym("iv"), sym("i64"), [sym("sar"), sym("wv"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ],
                [sym("u<="), sym("iv"), 4294967295n]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]],
                  0n,
                  [sym("bswap32"), [sym("trunc"), sym("i32"), sym("iv")]]
                ],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
          [sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_u32", sym("v")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), 4n],
        [
          sym("store"),
          sym("i32"),
          [sym("i64->ptr"), sym("addr")],
          0n,
          [sym("bswap32"), [sym("trunc"), sym("i32"), sym("x")]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("r"),
      "rt_ffi_read_u64_be",
      8n,
      [
        sym("let"),
        [
          [
            sym("x"),
            sym("i64"),
            [sym("bswap64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]]
          ]
        ],
        [
          sym("if"),
          [sym("u<"), sym("x"), 1152921504606846976n],
          [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3n]]]
        ],
        [sym("tailcall"), "rt_u64_to_val", sym("x")]
      ],
      [
        sym("tailcall"),
        "rt_ffi_u64_to_val",
        [sym("bswap64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n]]
      ]
    ],
    [
      sym("w"),
      "rt_ffi_write_u64_be",
      8n,
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
          [sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wv")], 7n], 0n],
            [sym(">"), sym("wp"), 0n],
            [sym(">="), sym("wv"), 0n]
          ],
          [
            sym("let"),
            [[sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]]],
            [
              sym("if"),
              [
                sym("and"),
                [sym(">"), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]],
                  0n,
                  [sym("bswap64"), [sym("shr"), sym("wv"), 3n]]
                ],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
          [sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("v")]]
        ],
        [sym("if"), [sym("=="), sym("addr"), 0n], sym("__nul__")],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), 8n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n, [sym("bswap64"), sym("x")]],
        [sym("ret"), [null]]
      ]
    ]
  ], [
    [
      sym("routine"),
      "rt_ffi_read_f32",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_f64_box", [sym("call"), "rt_ffi_read_f32_u", sym("pv"), sym("offv")]]
    ]
  ]);
}

/**
 * Scan routines for foreign-memory JSON parsing, copy-at, memeq, and LEB128/ZigZag codecs.
 * Zero-copy hardware-accelerated IEEE CRC32 over foreign buffers (`ffi-crc32`, `rt_ffi_crc32_slow`, `rt_lib_ffi_crc32`).
 */
// local
function xaAirRtPalFfiCrc32Routines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_crc32",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")], [sym("sv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      sym("__sb__"),
      [
        sym("impl"),
        [sym("wasm32"), [sym("tailcall"), "rt_ffi_crc32_slow", sym("pv"), sym("nv"), sym("sv")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
              [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]],
              [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wn")], sym("ws")], 7n], 0n],
                [sym(">"), sym("wp"), 0n],
                [sym("u<="), sym("wn"), 2147483648n]
              ],
              [
                sym("let"),
                [
                  [sym("seed"), sym("i64"), [sym("and"), [sym("sar"), sym("ws"), 3n], 4294967295n]],
                  [sym("n"), sym("i64"), [sym("shr"), sym("wn"), 3n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("n"), 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), sym("seed"), 3n]]]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("c"),
                      sym("i64"),
                      [sym("call"), "rt_crc32_ieee_raw", sym("seed"), [sym("shr"), sym("wp"), 3n], sym("n")]
                    ]
                  ],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("c"), 4294967295n], 3n]]]
                ]
              ]
            ]
          ]
        ]
      ],
      [sym("tailcall"), "rt_ffi_crc32_slow", sym("pv"), sym("nv"), sym("sv")]
    ],
    [
      sym("routine"),
      "rt_ffi_crc32_slow",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")], [sym("sv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]],
          [sym("tk"), sym("i64"), [sym("and"), [sym("val->i64"), sym("sv")], 7n]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("tk"), 0n], [sym("!="), sym("tk"), 6n]],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("let"),
          [
            [
              sym("seed"),
              sym("i64"),
              [
                sym("and"),
                [
                  sym("if"),
                  [sym("=="), sym("tk"), 0n],
                  [sym("sar"), [sym("val->i64"), sym("sv")], 3n],
                  [sym("call"), "rt_w1d_val_to_low_u64", sym("sv")]
                ],
                4294967295n
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("p"), 0n], sym("__nul__")],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
            sym("__oob__")
          ],
          [sym("if"), [sym(">"), sym("n"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]],
          [
            sym("if"),
            [sym("=="), sym("n"), 0n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("seed"), 3n]]]
          ],
          [
            sym("ret"),
            [
              sym("fix-word"),
              [
                sym("shl"),
                [sym("and"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("p"), sym("n")], 4294967295n],
                3n
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_ffi_crc32",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")], [sym("sv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]],
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wn")], sym("ws")], 7n], 0n],
            [sym("<="), sym("wp"), 0n],
            [sym("u>"), sym("wn"), 2147483648n]
          ],
          [sym("ret"), [sym("i64->val"), 15n]]
        ],
        [
          sym("let"),
          [
            [sym("seed"), sym("i64"), [sym("and"), [sym("sar"), sym("ws"), 3n], 4294967295n]],
            [sym("n"), sym("i64"), [sym("shr"), sym("wn"), 3n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("n"), 0n],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("seed"), 3n]]]
          ],
          [
            sym("let"),
            [
              [
                sym("c"),
                sym("i64"),
                [sym("call"), "rt_crc32_ieee_raw", sym("seed"), [sym("shr"), sym("wp"), 3n], sym("n")]
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("c"), 4294967295n], 3n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Raw unexpanded FFI scan/JSON/LEB128/CRC32 tail routines. */
// local
function xaAirRtPalFfiScanTailRaw(): unknown {
  const __th_1 = xaAirRtPalFfiBeF32Routines();
  const __th_2 = xaAppendFast(xaAirRtPalFfiWriteI64DecRoutines(), __th_1);
  const __th_3 = xaAppendFast(xaAirRtPalFfiLeb128WriteArrayRoutines(), __th_2);
  const __th_4 = xaAppendFast(xaAirRtPalFfiLeb128ReadArrayRoutines(), __th_3);
  const __th_5 = xaAppendFast(xaAirRtPalFfiLeb128WriteRoutines(), __th_4);
  const __th_6 = xaAppendFast(xaAirRtPalFfiLeb128ReadRoutines(), __th_5);
  const __th_7 = xaAppendFast(xaAirRtPalFfiMemeqRoutines(), __th_6);
  const __th_8 = xaAppendFast(xaAirRtPalFfiParseI64Routines(), __th_7);
  const __th_9 = xaAppendFast(xaAirRtPalFfiParseF64Routines(), __th_8);
  const __th_10 = xaAppendFast(xaAirRtPalFfiJsonLong(), __th_9);
  const __th_11 = xaAppendFast(xaAirRtPalFfiJsonEntry(), __th_10);
  const __th_12 = xaAppendFast(xaAirRtPalFfiScanSlowRoutines(), __th_11);
  return xaAppendFast(xaAirRtPalFfiCrc32Routines(), __th_12);
}

/** Assemble FFI scan routines with caller-supplied tail (eager or lazy). */
// local
function xaAirRtPalFfiScanWith(headRaw: unknown, tail_2: unknown): unknown {
  return xaAppendFast(headRaw, tail_2);
}

/** Raw unexpanded FFI scan head routines. */
// local
function xaAirRtPalFfiScanHeadRaw(): unknown {
  return [[sym("routine"), "rt_ffi_memcpy_raw", [[sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]], sym("->"), [sym("val")], [sym("attrs"), sym("noguard")], [
    sym("if"),
    [sym("u>"), sym("n"), 64n],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("tailcall"),
          "rt_w1f_u8_copy_avx_ret",
          [sym("fix-word"), [sym("shl"), sym("n"), 3n]],
          sym("d"),
          sym("s"),
          sym("n")
        ]
      ],
      [
        sym("aarch64"),
        [
          sym("tailcall"),
          "rt_w1f_u8_copy_avx_ret",
          [sym("fix-word"), [sym("shl"), sym("n"), 3n]],
          sym("d"),
          sym("s"),
          sym("n")
        ]
      ],
      [
        sym("portable"),
        [
          sym("progn"),
          [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ]
    ]
  ], [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), [sym("fix-word"), 0n]]], [
    sym("let"),
    [
      [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
      [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]]
    ],
    [
      sym("if"),
      [sym("u<="), sym("n"), 8n],
      [
        sym("if"),
        [sym("u>="), sym("n"), 4n],
        [
          sym("let"),
          [
            [sym("a0"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), 0n]],
            [sym("a1"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), [sym("-"), sym("n"), 4n]]]
          ],
          [sym("store"), sym("i32"), sym("dp"), 0n, sym("a0")],
          [sym("store"), sym("i32"), sym("dp"), [sym("-"), sym("n"), 4n], sym("a1")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ],
        [
          sym("if"),
          [sym("u>="), sym("n"), 2n],
          [
            sym("let"),
            [
              [sym("a0"), sym("i16"), [sym("load"), sym("i16"), sym("sp"), 0n]],
              [sym("a1"), sym("i16"), [sym("load"), sym("i16"), sym("sp"), [sym("-"), sym("n"), 2n]]]
            ],
            [sym("store"), sym("i16"), sym("dp"), 0n, sym("a0")],
            [sym("store"), sym("i16"), sym("dp"), [sym("-"), sym("n"), 2n], sym("a1")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
          ],
          [
            sym("progn"),
            [sym("store"), sym("i8"), sym("dp"), 0n, [sym("load"), sym("i8"), sym("sp"), 0n]],
            [sym("ret"), [sym("fix-word"), 8n]]
          ]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("u<="), sym("n"), 16n],
      [
        sym("let"),
        [
          [sym("b0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0n]],
          [sym("b1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 8n]]]
        ],
        [sym("store"), sym("i64"), sym("dp"), 0n, sym("b0")],
        [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 8n], sym("b1")],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
      ]
    ],
    [
      sym("if"),
      [sym("u<="), sym("n"), 32n],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [
              [
                sym("v0"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), 0n]
              ],
              [
                sym("v1"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("-"), sym("n"), 16n]]
              ]
            ],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), 0n, sym("v0")],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), [sym("-"), sym("n"), 16n], sym("v1")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
          ]
        ],
        [
          sym("aarch64"),
          [
            sym("let"),
            [
              [
                sym("v0"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), 0n]
              ],
              [
                sym("v1"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("-"), sym("n"), 16n]]
              ]
            ],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), 0n, sym("v0")],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), [sym("-"), sym("n"), 16n], sym("v1")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [sym("q0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0n]],
              [sym("q1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
              [sym("q2"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 16n]]],
              [sym("q3"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 8n]]]
            ],
            [sym("store"), sym("i64"), sym("dp"), 0n, sym("q0")],
            [sym("store"), sym("i64"), sym("dp"), 8n, sym("q1")],
            [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 16n], sym("q2")],
            [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 8n], sym("q3")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let"),
          [
            [
              sym("v0"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), 0n]
            ],
            [
              sym("v1"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), 16n]
            ],
            [
              sym("v2"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("-"), sym("n"), 32n]]
            ],
            [
              sym("v3"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("-"), sym("n"), 16n]]
            ]
          ],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), 0n, sym("v0")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), 16n, sym("v1")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), [sym("-"), sym("n"), 32n], sym("v2")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), [sym("-"), sym("n"), 16n], sym("v3")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ],
      [
        sym("aarch64"),
        [
          sym("let"),
          [
            [
              sym("v0"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), 0n]
            ],
            [
              sym("v1"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), 16n]
            ],
            [
              sym("v2"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("-"), sym("n"), 32n]]
            ],
            [
              sym("v3"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), [sym("-"), sym("n"), 16n]]
            ]
          ],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), 0n, sym("v0")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), 16n, sym("v1")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), [sym("-"), sym("n"), 32n], sym("v2")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("dp"), [sym("-"), sym("n"), 16n], sym("v3")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ],
      [
        sym("portable"),
        [
          sym("let"),
          [
            [sym("q0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0n]],
            [sym("q1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8n]],
            [sym("q2"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16n]],
            [sym("q3"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24n]],
            [sym("q4"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 32n]]],
            [sym("q5"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 24n]]],
            [sym("q6"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 16n]]],
            [sym("q7"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 8n]]]
          ],
          [sym("store"), sym("i64"), sym("dp"), 0n, sym("q0")],
          [sym("store"), sym("i64"), sym("dp"), 8n, sym("q1")],
          [sym("store"), sym("i64"), sym("dp"), 16n, sym("q2")],
          [sym("store"), sym("i64"), sym("dp"), 24n, sym("q3")],
          [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 32n], sym("q4")],
          [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 24n], sym("q5")],
          [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 16n], sym("q6")],
          [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 8n], sym("q7")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ]
    ]
  ]], [
    sym("routine"),
    "rt_ffi_find_json_special",
    [[sym("pv"), sym("val")], [sym("sv"), sym("val")], [sym("ev"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    sym("__sb__"),
    [
      sym("let"),
      [
        [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
        [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]],
        [sym("we"), sym("i64"), [sym("val->i64"), sym("ev")]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("ws")], sym("we")], 7n], 0n],
          [sym("<="), sym("wp"), 0n],
          [sym("<"), sym("ws"), 0n],
          [sym("<"), sym("we"), sym("ws")],
          [sym("u>"), sym("we"), 2147483648n]
        ],
        [sym("tailcall"), "rt_ffi_scan_slow", sym("pv"), sym("sv"), sym("ev"), 0n]
      ],
      [
        sym("let"),
        [
          [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3n]],
          [sym("lo"), sym("i64"), [sym("shr"), sym("ws"), 3n]],
          [sym("hi"), sym("i64"), [sym("shr"), sym("we"), 3n]]
        ],
        [sym("if"), [sym("=="), sym("lo"), sym("hi")], [sym("ret"), sym("ev")]],
        [
          sym("impl"),
          [
            sym("x86-64"),
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("lo"), 16n], sym("hi")],
              [
                sym("let*"),
                [
                  [
                    sym("w"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], [sym("i64->ptr"), sym("p")], sym("lo")]
                  ],
                  [sym("v32"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 32n]],
                  [sym("qv"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 34n]],
                  [sym("sv2"), [sym("vec"), sym("i8"), 16n], [sym("vbcast"), [sym("vec"), sym("i8"), 16n], 92n]],
                  [
                    sym("hit"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [
                        sym("vor"),
                        [sym("vgt"), sym("v32"), sym("w")],
                        [sym("vor"), [sym("veq"), sym("w"), sym("qv")], [sym("veq"), sym("w"), sym("sv2")]]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("hit"), 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]], 3n]]]
                ],
                [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 16n]],
                [sym("if"), [sym("=="), sym("lo"), sym("hi")], [sym("ret"), sym("ev")]]
              ]
            ],
            [sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]
          ],
          [sym("portable"), [sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]]
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_ffi_skip_json_ws",
    [[sym("pv"), sym("val")], [sym("sv"), sym("val")], [sym("ev"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    sym("__sb__"),
    [
      sym("let"),
      [
        [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
        [sym("ws"), sym("i64"), [sym("val->i64"), sym("sv")]],
        [sym("we"), sym("i64"), [sym("val->i64"), sym("ev")]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("ws")], sym("we")], 7n], 0n],
          [sym("<="), sym("wp"), 0n],
          [sym("<"), sym("ws"), 0n],
          [sym("<"), sym("we"), sym("ws")],
          [sym("u>"), sym("we"), 2147483648n]
        ],
        [sym("tailcall"), "rt_ffi_scan_slow", sym("pv"), sym("sv"), sym("ev"), 1n]
      ],
      [
        sym("let"),
        [
          [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3n]],
          [sym("lo"), sym("i64"), [sym("shr"), sym("ws"), 3n]],
          [sym("hi"), sym("i64"), [sym("shr"), sym("we"), 3n]]
        ],
        [sym("if"), [sym("=="), sym("lo"), sym("hi")], [sym("ret"), sym("sv")]],
        [
          sym("if"),
          [
            sym(">"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("lo")]],
            32n
          ],
          [sym("ret"), sym("sv")]
        ],
        [sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
      ]
    ]
  ], [
    sym("routine"),
    "rt_ffi_span_eq",
    [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("litv"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    sym("__sb__"),
    [
      sym("let"),
      [
        [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
        [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
        [sym("wl"), sym("i64"), [sym("val->i64"), sym("litv")]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), sym("wl"), 7n], 2n],
          [sym("!="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
          [sym("<="), sym("wp"), 0n],
          [sym("<"), sym("wo"), 0n]
        ],
        [sym("tailcall"), "rt_ffi_span_eq_slow", sym("pv"), sym("offv"), sym("litv")]
      ],
      [
        sym("let*"),
        [
          [sym("lobj"), sym("i64"), [sym("-"), sym("wl"), 2n]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lobj")], 8n]]
        ],
        [
          sym("if"),
          [sym("u>"), sym("n"), 268435456n],
          [sym("tailcall"), "rt_ffi_span_eq_slow", sym("pv"), sym("offv"), sym("litv")]
        ],
        [
          sym("tailcall"),
          "rt_w1d_eq_bytes_val",
          [sym("+"), [sym("shr"), sym("wp"), 3n], [sym("shr"), sym("wo"), 3n]],
          sym("n"),
          [sym("+"), sym("lobj"), 16n],
          sym("n")
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_ffi_copy_at",
    [
      [sym("dpv"), sym("val")],
      [sym("dov"), sym("val")],
      [sym("spv"), sym("val")],
      [sym("sov"), sym("val")],
      [sym("nv"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    sym("__sb__"),
    [
      sym("let"),
      [
        [sym("wdp"), sym("i64"), [sym("val->i64"), sym("dpv")]],
        [sym("wdo"), sym("i64"), [sym("val->i64"), sym("dov")]],
        [sym("wsp"), sym("i64"), [sym("val->i64"), sym("spv")]],
        [sym("wso"), sym("i64"), [sym("val->i64"), sym("sov")]],
        [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [
            sym("!="),
            [
              sym("and"),
              [
                sym("or"),
                [sym("or"), [sym("or"), sym("wdp"), sym("wdo")], [sym("or"), sym("wsp"), sym("wso")]],
                sym("wn")
              ],
              7n
            ],
            0n
          ],
          [
            sym("<"),
            [
              sym("or"),
              [sym("or"), [sym("-"), sym("wdp"), 8n], sym("wdp")],
              [sym("or"), [sym("-"), sym("wsp"), 8n], sym("wsp")]
            ],
            0n
          ],
          [sym("u>"), sym("wn"), 2147483648n]
        ],
        [sym("tailcall"), "rt_ffi_copy_at_slow", sym("dpv"), sym("dov"), sym("spv"), sym("sov"), sym("nv")]
      ],
      [
        sym("let"),
        [
          [sym("d"), sym("i64"), [sym("+"), [sym("shr"), sym("wdp"), 3n], [sym("sar"), sym("wdo"), 3n]]],
          [sym("s"), sym("i64"), [sym("+"), [sym("shr"), sym("wsp"), 3n], [sym("sar"), sym("wso"), 3n]]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("d"), 0n], [sym("<="), sym("s"), 0n]],
          [sym("tailcall"), "rt_ffi_copy_at_slow", sym("dpv"), sym("dov"), sym("spv"), sym("sov"), sym("nv")]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("shr"), sym("wn"), 3n]]],
          [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("fix-word"), 0n]]],
          [
            sym("if"),
            [sym("u<="), sym("n"), 16n],
            [
              sym("let"),
              [
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]]
              ],
              [
                sym("if"),
                [sym("u<="), sym("n"), 8n],
                [
                  sym("if"),
                  [sym("u>="), sym("n"), 4n],
                  [
                    sym("let"),
                    [
                      [sym("a0"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), 0n]],
                      [sym("a1"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), [sym("-"), sym("n"), 4n]]]
                    ],
                    [sym("store"), sym("i32"), sym("dp"), 0n, sym("a0")],
                    [sym("store"), sym("i32"), sym("dp"), [sym("-"), sym("n"), 4n], sym("a1")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
                  ],
                  [
                    sym("if"),
                    [sym("u>="), sym("n"), 2n],
                    [
                      sym("let"),
                      [
                        [sym("a0"), sym("i16"), [sym("load"), sym("i16"), sym("sp"), 0n]],
                        [sym("a1"), sym("i16"), [sym("load"), sym("i16"), sym("sp"), [sym("-"), sym("n"), 2n]]]
                      ],
                      [sym("store"), sym("i16"), sym("dp"), 0n, sym("a0")],
                      [sym("store"), sym("i16"), sym("dp"), [sym("-"), sym("n"), 2n], sym("a1")],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
                    ],
                    [
                      sym("progn"),
                      [sym("store"), sym("i8"), sym("dp"), 0n, [sym("load"), sym("i8"), sym("sp"), 0n]],
                      [sym("ret"), [sym("fix-word"), 8n]]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("b0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0n]],
                  [sym("b1"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("n"), 8n]]]
                ],
                [sym("store"), sym("i64"), sym("dp"), 0n, sym("b0")],
                [sym("store"), sym("i64"), sym("dp"), [sym("-"), sym("n"), 8n], sym("b1")],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
              ]
            ]
          ],
          [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
        ]
      ]
    ]
  ]];
}

/** Public export assembling FFI scan routines (eagerly expanded). */
export function xaAirRtPalFfiScanRoutines(): unknown {
  return xaAirRtPalFfiScanWith(xaAirRtPalFfiExpand(xaAirRtPalFfiScanHeadRaw()), xaAirRtW1nExpandList(xaAirRtPalFfiExpand(xaAirRtPalFfiScanTailRaw()), null, xaAirRtW1nStmpl(), null));
}

/** Lazy FFI scan routines deferring both pal-ffi-expand and $x* expansion until reachable. */
export function xaAirRtPalFfiScanRoutinesLazy(): unknown {
  return xaAirRtPalFfiScanWith(xaAirRtW1nLazyList(xaAirRtPalFfiScanHeadRaw(), sym("ffi"), null, null), xaAirRtW1nLazyList(xaAirRtPalFfiScanTailRaw(), sym("ffi"), null, null));
}

