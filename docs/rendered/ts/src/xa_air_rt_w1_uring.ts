// [Alien pure view (ts) | 23 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/**
 * Returns static data forms for uring/mmap error strings.
 * The 8208-byte (16B-aligned for .bss) spinlock-protected slot table (rt_mmap_tab) is emitted in xa_comp_mod/xa_be_a64_prog_a.
 */
export function xaAirRtW1uData(): unknown {
  return [
    [sym("data"), "rt_d_w1u_bad_vec", "string", "uring: expected vec"],
    [sym("data"), "rt_d_w1u_bad_strv", "string", "uring: expected vec of strings"],
    [sym("data"), "rt_d_w1u_max_batch", "string", "uring: batch exceeds 1024 entries"]
  ];
}

/** Acquire the mmap slot-table spinlock (matches rt_w1s_ux_lock pattern). */
export function xaAirRtW1uLockRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_lock",
    null,
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mmap_tab"]]]],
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
  ];
}

/** Release the mmap slot-table spinlock. */
export function xaAirRtW1uUnlockRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_unlock",
    null,
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mmap_tab"]], 0n, 0n]
  ];
}

/** Slot base address: rt_mmap_tab + 8 + slot_idx * 32. */
export function xaAirRtW1uSlotAddrRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_slot_addr",
    [[sym("idx"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("ret"),
      [sym("+"), [sym("+"), [sym("sym-addr"), "rt_mmap_tab"], 8n], [sym("shl"), sym("idx"), 5n]]
    ]
  ];
}

/** fd-mmap-ro: fstat-guarded read-only mmap into opaque handle (gen<<8|slot_idx). */
export function xaAirRtW1uFdMmapRoRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_mmap_ro",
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
        [sym("mlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3n]],
        [sym("moff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]]
      ],
      [
        sym("if"),
        [sym("u>"), sym("fd"), 2147483647n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -9n, 3n]]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<="), sym("mlen"), 0n],
          [sym("<"), sym("moff"), 0n],
          [sym("!="), [sym("and"), sym("moff"), 4095n], 0n]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
      ],
      [
        sym("let"),
        [[sym("st"), sym("ptr"), [sym("alloca"), 48n]]],
        [
          sym("let"),
          [[sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]]],
          [sym("if"), [sym("!="), sym("src"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]],
          [
            sym("let*"),
            [
              [sym("st_mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
              [sym("st_size"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("st_mode"), 61440n], 32768n],
                [sym("<="), sym("st_size"), 0n],
                [sym("u>"), sym("moff"), sym("st_size")],
                [sym("u>"), sym("mlen"), [sym("-"), sym("st_size"), sym("moff")]]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
            ],
            [sym("call-void"), "rt_w1u_lock"],
            [
              sym("let*"),
              [[sym("slot_idx"), sym("i64"), -1n], [sym("si"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("si"), 256n],
                [
                  sym("let"),
                  [[sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("si")]]],
                  [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0n], 0n],
                    [sym("progn"), [sym("set!"), sym("slot_idx"), sym("si")], [sym("break")]]
                  ]
                ],
                [sym("set!"), sym("si"), [sym("+"), sym("si"), 1n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("slot_idx"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1u_unlock"],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), -24n, 3n]]]
                ]
              ],
              [
                sym("let"),
                [[sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0n, 1n],
                [
                  sym("let"),
                  [[sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16n]]],
                  [
                    sym("if"),
                    [sym("<"), sym("gen"), 1n],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16n, 1n]
                  ],
                  [
                    sym("let"),
                    [[sym("gen2"), sym("i64"), [sym("if"), [sym("<"), sym("gen"), 1n], 1n, sym("gen")]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24n, 0n],
                    [sym("call-void"), "rt_w1u_unlock"],
                    [
                      sym("let"),
                      [
                        [
                          sym("addr"),
                          sym("i64"),
                          [sym("sys"), sym("mmap"), 0n, sym("mlen"), 1n, 2n, sym("fd"), sym("moff")]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("<"), sym("addr"), 0n],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_w1u_lock"],
                          [
                            sym("let"),
                            [[sym("sa2"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 0n, 0n]
                          ],
                          [sym("call-void"), "rt_w1u_unlock"],
                          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("addr"), 3n]]]
                        ],
                        [
                          sym("progn"),
                          [sym("sys-void"), sym("madvise"), sym("addr"), sym("mlen"), 3n],
                          [sym("call-void"), "rt_w1u_lock"],
                          [
                            sym("let"),
                            [[sym("sa3"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa3")], 0n, sym("addr")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa3")], 8n, sym("mlen")]
                          ],
                          [sym("call-void"), "rt_w1u_unlock"],
                          [
                            sym("ret"),
                            [sym("fix-word"), [sym("shl"), [sym("or"), [sym("shl"), sym("gen2"), 8n], sym("slot_idx")], 3n]]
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
  ];
}

/** Decode and validate opaque mmap handle under lock. Returns base addr (0 if unmapped/reserved/stale). */
export function xaAirRtW1uHandleDecodeRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_handle_decode",
    [[sym("handle"), sym("i64")], [sym("out"), sym("ptr")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255n]],
        [sym("handle_gen"), sym("i64"), [sym("shr"), sym("handle"), 8n]]
      ],
      [sym("if"), [sym("u>="), sym("slot_idx"), 256n], [sym("ret"), 0n]],
      [
        sym("let"),
        [[sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
        [
          sym("let*"),
          [
            [sym("base"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0n]],
            [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8n]],
            [sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("u<="), sym("base"), 1n], [sym("!="), sym("gen"), sym("handle_gen")]],
            [sym("ret"), 0n]
          ],
          [sym("store"), sym("i64"), sym("out"), 0n, sym("mlen")],
          [sym("ret"), sym("base")]
        ]
      ]
    ]
  ];
}

/** fd-munmap: validate handle, require active_readers == 0, clear slot, bump gen, munmap. */
export function xaAirRtW1uFdMunmapRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_munmap",
    [[sym("handle_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7n], 0n],
      [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
    ],
    [
      sym("let"),
      [[sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3n]]],
      [sym("if"), [sym("<="), sym("handle"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]],
      [sym("call-void"), "rt_w1u_lock"],
      [
        sym("let"),
        [[sym("info"), sym("ptr"), [sym("alloca"), 8n]]],
        [
          sym("let"),
          [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("info")]]],
          [
            sym("if"),
            [sym("=="), sym("base"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1u_unlock"],
              [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255n]],
              [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]],
              [sym("readers"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("readers"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1u_unlock"],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -16n, 3n]]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]],
                [sym("old_gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16n]]
              ],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8n, 0n],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16n, [sym("+"), sym("old_gen"), 1n]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24n, 0n],
              [sym("call-void"), "rt_w1u_unlock"],
              [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("sys"), sym("munmap"), sym("base"), sym("mlen")]]],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** fd-mmap-len: returns mapped byte length of handle or -EINVAL. */
export function xaAirRtW1uFdMmapLenRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_mmap_len",
    [[sym("handle_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7n], 0n],
      [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
    ],
    [
      sym("let"),
      [[sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3n]]],
      [sym("if"), [sym("<="), sym("handle"), 0n], [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]],
      [sym("call-void"), "rt_w1u_lock"],
      [
        sym("let"),
        [[sym("info"), sym("ptr"), [sym("alloca"), 8n]]],
        [
          sym("let"),
          [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("info")]]],
          [
            sym("if"),
            [sym("=="), sym("base"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1u_unlock"],
              [sym("ret"), [sym("fix-word"), [sym("shl"), -22n, 3n]]]
            ]
          ],
          [
            sym("let"),
            [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]]],
            [sym("call-void"), "rt_w1u_unlock"],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("mlen"), 3n]]]
          ]
        ]
      ]
    ]
  ];
}

/** Internal: peek handle validity and bounds without holding active_readers (prevents leak across GC alloc). */
export function xaAirRtW1uCheckRangeRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_check_range",
    [[sym("handle"), sym("i64")], [sym("off"), sym("i64")], [sym("nbytes"), sym("i64")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [sym("call-void"), "rt_w1u_lock"],
    [
      sym("let"),
      [[sym("info"), sym("ptr"), [sym("alloca"), 8n]]],
      [
        sym("let"),
        [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("info")]]],
        [
          sym("if"),
          [sym("=="), sym("base"), 0n],
          [sym("progn"), [sym("call-void"), "rt_w1u_unlock"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]]],
          [sym("call-void"), "rt_w1u_unlock"],
          [
            sym("ret"),
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>"), sym("off"), sym("mlen")],
                [sym("u>"), sym("nbytes"), [sym("-"), sym("mlen"), sym("off")]]
              ],
              0n,
              1n
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Internal: acquire reader refcount under lock, returning base (0 on failure). Writes mlen to out[0]. */
export function xaAirRtW1uAcquireReaderRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_acquire_reader",
    [[sym("handle"), sym("i64")], [sym("out"), sym("ptr")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [sym("call-void"), "rt_w1u_lock"],
    [
      sym("let"),
      [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("out")]]],
      [
        sym("if"),
        [sym("=="), sym("base"), 0n],
        [sym("progn"), [sym("call-void"), "rt_w1u_unlock"], [sym("ret"), 0n]]
      ],
      [
        sym("let*"),
        [
          [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255n]],
          [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]],
          [sym("readers"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24n]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24n, [sym("+"), sym("readers"), 1n]],
        [sym("call-void"), "rt_w1u_unlock"],
        [sym("ret"), sym("base")]
      ]
    ]
  ];
}

/** Internal: release reader refcount under lock. */
export function xaAirRtW1uReleaseReaderRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_release_reader",
    [[sym("handle"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255n]],
        [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]
      ],
      [sym("call-void"), "rt_w1u_lock"],
      [
        sym("let"),
        [[sym("readers"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24n]]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24n, [sym("-"), sym("readers"), 1n]]
      ],
      [sym("call-void"), "rt_w1u_unlock"]
    ]
  ];
}

/** fd-mmap-read-u8: bounds-checked copy from mapped region into fresh u8-vec (allocates before acquiring reader). */
export function xaAirRtW1uFdMmapReadU8Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_mmap_read_u8",
    [[sym("handle_v"), sym("val")], [sym("off_v"), sym("val")], [sym("rlen_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("rlen_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3n]],
        [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
        [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("rlen_v")], 3n]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<="), sym("handle"), 0n],
          [sym("<"), sym("off"), 0n],
          [sym("<"), sym("rlen"), 0n],
          [sym("u>"), sym("rlen"), 67108864n]
        ],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("if"),
        [sym("=="), [sym("call"), "rt_w1u_check_range", sym("handle"), sym("off"), sym("rlen")], 0n],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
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
          ]
        ],
        [sym("if"), [sym("=="), sym("rlen"), 0n], [sym("ret"), sym("u8v")]],
        [
          sym("let"),
          [[sym("info"), sym("ptr"), [sym("alloca"), 8n]]],
          [
            sym("let"),
            [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
            [
              sym("if"),
              [sym("=="), sym("base"), 0n],
              [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
            ],
            [
              sym("let"),
              [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]]],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("u>"), sym("off"), sym("mlen")],
                  [sym("u>"), sym("rlen"), [sym("-"), sym("mlen"), sym("off")]]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                  [sym("call-void"), "rt_w1s_io_err"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5n], 16n]]],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("dst")],
                  [sym("i64->ptr"), [sym("+"), sym("base"), sym("off")]],
                  sym("rlen")
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("u8v")], 5n]],
                  8n,
                  sym("rlen")
                ],
                [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                [sym("ret"), sym("u8v")]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** fd-mmap-read-i64: bounds-checked 8-byte LE i64 load returning full 64-bit value via rt_i64_to_val. */
export function xaAirRtW1uFdMmapReadI64Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_mmap_read_i64",
    [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3n]],
        [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3n]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("<="), sym("handle"), 0n], [sym("<"), sym("boff"), 0n]],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [[sym("info"), sym("ptr"), [sym("alloca"), 8n]]],
        [
          sym("let"),
          [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
          [
            sym("if"),
            [sym("=="), sym("base"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("u>"), sym("boff"), sym("mlen")],
                [sym("u>"), 8n, [sym("-"), sym("mlen"), sym("boff")]]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                [sym("call-void"), "rt_w1s_io_err"],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("v"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("boff")]], 0n]
                ]
              ],
              [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
              [sym("ret"), [sym("call"), "rt_i64_to_val", sym("v")]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** fd-mmap-read-i64-vec: bulk copy count i64s from mapped region into fresh i64-vec. */
export function xaAirRtW1uFdMmapReadI64VecRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_mmap_read_i64_vec",
    [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")], [sym("count_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("count_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3n]],
        [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3n]],
        [sym("count"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("count_v")], 3n]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<="), sym("handle"), 0n],
          [sym("<"), sym("boff"), 0n],
          [sym("<"), sym("count"), 0n],
          [sym("u>"), sym("count"), 8388608n]
        ],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [[sym("nbytes"), sym("i64"), [sym("shl"), sym("count"), 3n]]],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_w1u_check_range", sym("handle"), sym("boff"), sym("nbytes")], 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("iv"),
              sym("val"),
              [
                sym("call"),
                "rt_b_i64_vec_make",
                [sym("fix-word"), [sym("shl"), sym("count"), 3n]],
                [sym("fix-word"), 0n]
              ]
            ]
          ],
          [sym("if"), [sym("=="), sym("nbytes"), 0n], [sym("ret"), sym("iv")]],
          [
            sym("let"),
            [[sym("info"), sym("ptr"), [sym("alloca"), 8n]]],
            [
              sym("let"),
              [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
              [
                sym("if"),
                [sym("=="), sym("base"), 0n],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
              ],
              [
                sym("let"),
                [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]]],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("u>"), sym("boff"), sym("mlen")],
                    [sym("u>"), sym("nbytes"), [sym("-"), sym("mlen"), sym("boff")]]
                  ],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                    [sym("call-void"), "rt_w1s_io_err"],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("iv")], 5n], 16n]],
                  [sym("i64->ptr"), [sym("+"), sym("base"), sym("boff")]],
                  sym("nbytes")
                ],
                [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                [sym("ret"), sym("iv")]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** fd-mmap-read-f64-vec: bulk copy count IEEE-754 f64s from mapped region into fresh f64-vec (subtag 56). */
export function xaAirRtW1uFdMmapReadF64VecRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_fd_mmap_read_f64_vec",
    [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")], [sym("count_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("count_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3n]],
        [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3n]],
        [sym("count"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("count_v")], 3n]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<="), sym("handle"), 0n],
          [sym("<"), sym("boff"), 0n],
          [sym("<"), sym("count"), 0n],
          [sym("u>"), sym("count"), 8388608n]
        ],
        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
      ],
      [
        sym("let"),
        [[sym("nbytes"), sym("i64"), [sym("shl"), sym("count"), 3n]]],
        [
          sym("if"),
          [sym("=="), [sym("call"), "rt_w1u_check_range", sym("handle"), sym("boff"), sym("nbytes")], 0n],
          [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("totb"), sym("i64"), [sym("+"), 16n, sym("nbytes")]],
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("count")],
          [
            sym("let"),
            [[sym("fv"), sym("val"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]],
            [sym("if"), [sym("=="), sym("nbytes"), 0n], [sym("ret"), sym("fv")]],
            [
              sym("let"),
              [[sym("info"), sym("ptr"), [sym("alloca"), 8n]]],
              [
                sym("let"),
                [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
                [
                  sym("if"),
                  [sym("=="), sym("base"), 0n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ],
                [
                  sym("let"),
                  [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]]],
                  [
                    sym("if"),
                    [
                      sym("or"),
                      [sym("u>"), sym("boff"), sym("mlen")],
                      [sym("u>"), sym("nbytes"), [sym("-"), sym("mlen"), sym("boff")]]
                    ],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                      [sym("call-void"), "rt_w1s_io_err"],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("fv")], 5n], 16n]],
                    [sym("i64->ptr"), [sym("+"), sym("base"), sym("boff")]],
                    sym("nbytes")
                  ],
                  [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                  [sym("ret"), sym("fv")]
                ]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** uring-probe: test Linux io_uring availability by attempting io_uring_setup and closing. */
export function xaAirRtW1uUringProbeRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_uring_probe",
    null,
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("let"),
      [[sym("params"), sym("ptr"), [sym("alloca"), 120n]]],
      [sym("memset"), sym("params"), [sym("trunc"), sym("i8"), 0n], 120n],
      [
        sym("let"),
        [[sym("fd"), sym("i64"), [sym("sys"), sym("io_uring_setup"), 8n, [sym("ptr->i64"), sym("params")]]]],
        [
          sym("if"),
          [sym(">="), sym("fd"), 0n],
          [
            sym("progn"),
            [sym("sys-void"), sym("close"), sym("fd")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), 1n, 3n]]]
          ],
          [sym("ret"), [sym("fix-word"), 0n]]
        ]
      ]
    ]
  ];
}

/** Internal: perform pwrite64 batch with EINTR/short-write loops and optional fdatasync. */
export function xaAirRtW1uPwriteFallbackRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_pwrite_fallback",
    [
      [sym("fd"), sym("i64")],
      [sym("n"), sym("i64")],
      [sym("bufs_arr"), sym("i64")],
      [sym("offs_arr"), sym("i64")],
      [sym("lens_arr"), sym("i64")],
      [sym("do_sync"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [[sym("total"), sym("i64"), 0n], [sym("i"), sym("i64"), 0n]],
      [
        sym("while"),
        [sym("<"), sym("i"), sym("n")],
        [
          sym("let*"),
          [
            [
              sym("buf"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8n]]],
                0n
              ]
            ],
            [
              sym("slen"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8n]]],
                0n
              ]
            ],
            [
              sym("foff"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8n]]],
                0n
              ]
            ],
            [sym("done"), sym("i64"), 0n]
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
                    [sym("+"), sym("foff"), sym("done")]
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
              [
                sym("if"),
                [sym("<="), sym("rc"), 0n],
                [sym("ret"), [sym("if"), [sym("<"), sym("rc"), 0n], sym("rc"), -5n]]
              ],
              [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
            ]
          ],
          [sym("set!"), sym("total"), [sym("+"), sym("total"), sym("done")]]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
      ],
      [
        sym("if"),
        [sym("!="), sym("do_sync"), 0n],
        [
          sym("let"),
          [[sym("rc"), sym("i64"), -4n]],
          [
            sym("while"),
            [sym("=="), sym("rc"), -4n],
            [sym("set!"), sym("rc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
          ],
          [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), sym("rc")]]
        ]
      ],
      [sym("ret"), sym("total")]
    ]
  ];
}

/** Internal: perform pread64 batch with EINTR/short-read loops. */
export function xaAirRtW1uPreadFallbackRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_pread_fallback",
    [
      [sym("fd"), sym("i64")],
      [sym("n"), sym("i64")],
      [sym("bufs_arr"), sym("i64")],
      [sym("lens_arr"), sym("i64")],
      [sym("offs_arr"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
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
            [
              sym("buf"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8n]]],
                0n
              ]
            ],
            [
              sym("rlen"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8n]]],
                0n
              ]
            ],
            [
              sym("foff"),
              sym("i64"),
              [
                sym("load"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8n]]],
                0n
              ]
            ],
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
                    [sym("+"), sym("foff"), sym("done")]
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("rc"), -4n], [sym("continue")]],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), sym("rc")]],
              [sym("if"), [sym("=="), sym("rc"), 0n], [sym("break")]],
              [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8n]]],
            0n,
            sym("done")
          ]
        ],
        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
      ],
      [sym("ret"), 0n]
    ]
  ];
}

/**
 * Internal: real Linux io_uring SQE/CQE batch submission (IORING_OP_WRITE=23 / IORING_OP_READ=22 + FSYNC),
 * with transparent fallback to pwrite64/pread64 if io_uring_setup fails or any CQE is short.
 */
export function xaAirRtW1uUringSubmitRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_uring_submit",
    [
      [sym("fd"), sym("i64")],
      [sym("n"), sym("i64")],
      [sym("bufs_arr"), sym("i64")],
      [sym("offs_arr"), sym("i64")],
      [sym("lens_arr"), sym("i64")],
      [sym("do_sync"), sym("i64")],
      [sym("is_write"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [sym("if"), [sym("u>"), sym("fd"), 2147483647n], [sym("ret"), -9n]],
    [
      sym("let"),
      [[sym("params"), sym("ptr"), [sym("alloca"), 120n]]],
      [sym("memset"), sym("params"), [sym("trunc"), sym("i8"), 0n], 120n],
      [
        sym("let*"),
        [
          [sym("req_q"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 8n], 8n, sym("n")]],
          [
            sym("ring_fd"),
            sym("i64"),
            [sym("sys"), sym("io_uring_setup"), sym("req_q"), [sym("ptr->i64"), sym("params")]]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("ring_fd"), 0n],
          [
            sym("ret"),
            [
              sym("if"),
              [sym("!="), sym("is_write"), 0n],
              [
                sym("call"),
                "rt_w1u_pwrite_fallback",
                sym("fd"),
                sym("n"),
                sym("bufs_arr"),
                sym("offs_arr"),
                sym("lens_arr"),
                sym("do_sync")
              ],
              [
                sym("call"),
                "rt_w1u_pread_fallback",
                sym("fd"),
                sym("n"),
                sym("bufs_arr"),
                sym("lens_arr"),
                sym("offs_arr")
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("sq_ent"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 0n]]],
            [sym("cq_ent"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 4n]]],
            [sym("feats"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 20n]]],
            [
              sym("sq_off_tail"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 44n]]
            ],
            [
              sym("sq_off_mask"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 48n]]
            ],
            [
              sym("sq_off_arr"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 64n]]
            ],
            [
              sym("cq_off_head"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 80n]]
            ],
            [
              sym("cq_off_tail"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 84n]]
            ],
            [
              sym("cq_off_mask"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 88n]]
            ],
            [
              sym("cq_off_cqes"),
              sym("i64"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 100n]]
            ],
            [sym("sring_sz"), sym("i64"), [sym("+"), sym("sq_off_arr"), [sym("shl"), sym("sq_ent"), 2n]]],
            [sym("cring_sz"), sym("i64"), [sym("+"), sym("cq_off_cqes"), [sym("shl"), sym("cq_ent"), 4n]]],
            [sym("single_mm"), sym("i64"), [sym("and"), sym("feats"), 1n]],
            [
              sym("map_s_sz"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("single_mm"), 0n], [sym(">"), sym("cring_sz"), sym("sring_sz")]],
                sym("cring_sz"),
                sym("sring_sz")
              ]
            ],
            [
              sym("sq_ptr"),
              sym("i64"),
              [sym("sys"), sym("mmap"), 0n, sym("map_s_sz"), 3n, 32769n, sym("ring_fd"), 0n]
            ],
            [
              sym("cq_ptr"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), sym("sq_ptr"), 0n],
                -1n,
                [
                  sym("if"),
                  [sym("!="), sym("single_mm"), 0n],
                  sym("sq_ptr"),
                  [sym("sys"), sym("mmap"), 0n, sym("cring_sz"), 3n, 32769n, sym("ring_fd"), 134217728n]
                ]
              ]
            ],
            [sym("sqes_sz"), sym("i64"), [sym("shl"), sym("sq_ent"), 6n]],
            [
              sym("sqes_ptr"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), sym("cq_ptr"), 0n],
                -1n,
                [sym("sys"), sym("mmap"), 0n, sym("sqes_sz"), 3n, 32769n, sym("ring_fd"), 268435456n]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("sq_ptr"), 0n],
              [sym("<"), sym("cq_ptr"), 0n],
              [sym("<"), sym("sqes_ptr"), 0n]
            ],
            [
              sym("progn"),
              [
                sym("if"),
                [sym(">="), sym("sqes_ptr"), 0n],
                [sym("sys-void"), sym("munmap"), sym("sqes_ptr"), sym("sqes_sz")]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("cq_ptr"), 0n], [sym("=="), sym("single_mm"), 0n]],
                [sym("sys-void"), sym("munmap"), sym("cq_ptr"), sym("cring_sz")]
              ],
              [
                sym("if"),
                [sym(">="), sym("sq_ptr"), 0n],
                [sym("sys-void"), sym("munmap"), sym("sq_ptr"), sym("map_s_sz")]
              ],
              [sym("sys-void"), sym("close"), sym("ring_fd")],
              [
                sym("ret"),
                [
                  sym("if"),
                  [sym("!="), sym("is_write"), 0n],
                  [
                    sym("call"),
                    "rt_w1u_pwrite_fallback",
                    sym("fd"),
                    sym("n"),
                    sym("bufs_arr"),
                    sym("offs_arr"),
                    sym("lens_arr"),
                    sym("do_sync")
                  ],
                  [
                    sym("call"),
                    "rt_w1u_pread_fallback",
                    sym("fd"),
                    sym("n"),
                    sym("bufs_arr"),
                    sym("lens_arr"),
                    sym("offs_arr")
                  ]
                ]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("sq_mask"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_mask")]], 0n]
                ]
              ],
              [
                sym("sq_tail"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_tail")]], 0n]
                ]
              ],
              [sym("op_code"), sym("i64"), [sym("if"), [sym("!="), sym("is_write"), 0n], 23n, 22n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("sq_tail"), sym("i")], sym("sq_mask")]],
                  [
                    sym("sqe"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), sym("sqes_ptr"), [sym("shl"), sym("idx"), 6n]]]
                  ],
                  [
                    sym("buf"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8n]]],
                      0n
                    ]
                  ],
                  [
                    sym("slen"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8n]]],
                      0n
                    ]
                  ],
                  [
                    sym("foff"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8n]]],
                      0n
                    ]
                  ]
                ],
                [sym("memset"), sym("sqe"), [sym("trunc"), sym("i8"), 0n], 64n],
                [sym("store"), sym("i8"), sym("sqe"), 0n, [sym("trunc"), sym("i8"), sym("op_code")]],
                [sym("store"), sym("i32"), sym("sqe"), 4n, [sym("trunc"), sym("i32"), sym("fd")]],
                [sym("store"), sym("i64"), sym("sqe"), 8n, sym("foff")],
                [sym("store"), sym("i64"), sym("sqe"), 16n, sym("buf")],
                [sym("store"), sym("i32"), sym("sqe"), 24n, [sym("trunc"), sym("i32"), sym("slen")]],
                [sym("store"), sym("i64"), sym("sqe"), 32n, sym("i")],
                [
                  sym("store"),
                  sym("i32"),
                  [
                    sym("i64->ptr"),
                    [sym("+"), sym("sq_ptr"), [sym("+"), sym("sq_off_arr"), [sym("shl"), sym("idx"), 2n]]]
                  ],
                  0n,
                  [sym("trunc"), sym("i32"), sym("idx")]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("store-rel"),
              sym("i32"),
              [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_tail")]],
              0n,
              [sym("trunc"), sym("i32"), [sym("+"), sym("sq_tail"), sym("n")]]
            ],
            [
              sym("let*"),
              [
                [sym("erc"), sym("i64"), -4n],
                [sym("got"), sym("i64"), 0n],
                [sym("total"), sym("i64"), 0n],
                [sym("err_rc"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("got"), sym("n")],
                [
                  sym("set!"),
                  sym("erc"),
                  [
                    sym("sys"),
                    sym("io_uring_enter"),
                    sym("ring_fd"),
                    [sym("if"), [sym("=="), sym("got"), 0n], sym("n"), 0n],
                    [sym("-"), sym("n"), sym("got")],
                    1n,
                    0n,
                    0n
                  ]
                ],
                [sym("if"), [sym("=="), sym("erc"), -4n], [sym("continue")]],
                [
                  sym("if"),
                  [sym("<"), sym("erc"), 0n],
                  [sym("progn"), [sym("set!"), sym("err_rc"), sym("erc")], [sym("break")]]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("cq_mask"),
                      sym("i64"),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_mask")]], 0n]
                      ]
                    ],
                    [
                      sym("cq_head"),
                      sym("i64"),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_head")]], 0n]
                      ]
                    ],
                    [
                      sym("cq_tail"),
                      sym("i64"),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_tail")]], 0n]
                      ]
                    ]
                  ],
                  [
                    sym("while"),
                    [sym("!="), sym("cq_head"), sym("cq_tail")],
                    [
                      sym("let*"),
                      [
                        [sym("cidx"), sym("i64"), [sym("and"), sym("cq_head"), sym("cq_mask")]],
                        [
                          sym("cqe"),
                          sym("ptr"),
                          [
                            sym("i64->ptr"),
                            [sym("+"), sym("cq_ptr"), [sym("+"), sym("cq_off_cqes"), [sym("shl"), sym("cidx"), 4n]]]
                          ]
                        ],
                        [sym("ud"), sym("i64"), [sym("load"), sym("i64"), sym("cqe"), 0n]],
                        [sym("res"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("cqe"), 8n]]]
                      ],
                      [
                        sym("if"),
                        [sym("<"), sym("res"), 0n],
                        [sym("if"), [sym("=="), sym("err_rc"), 0n], [sym("set!"), sym("err_rc"), sym("res")]],
                        [
                          sym("if"),
                          [sym("!="), sym("is_write"), 0n],
                          [
                            sym("let*"),
                            [
                              [
                                sym("want"),
                                sym("i64"),
                                [
                                  sym("load"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ud"), 8n]]],
                                  0n
                                ]
                              ],
                              [sym("done"), sym("i64"), sym("res")],
                              [
                                sym("buf"),
                                sym("i64"),
                                [
                                  sym("load"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("ud"), 8n]]],
                                  0n
                                ]
                              ],
                              [
                                sym("foff"),
                                sym("i64"),
                                [
                                  sym("load"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("ud"), 8n]]],
                                  0n
                                ]
                              ]
                            ],
                            [
                              sym("while"),
                              [sym("<"), sym("done"), sym("want")],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("wrc"),
                                    sym("i64"),
                                    [
                                      sym("sys"),
                                      sym("pwrite64"),
                                      sym("fd"),
                                      [sym("+"), sym("buf"), sym("done")],
                                      [sym("-"), sym("want"), sym("done")],
                                      [sym("+"), sym("foff"), sym("done")]
                                    ]
                                  ]
                                ],
                                [sym("if"), [sym("=="), sym("wrc"), -4n], [sym("continue")]],
                                [
                                  sym("if"),
                                  [sym("<="), sym("wrc"), 0n],
                                  [
                                    sym("progn"),
                                    [sym("set!"), sym("err_rc"), [sym("if"), [sym("<"), sym("wrc"), 0n], sym("wrc"), -5n]],
                                    [sym("break")]
                                  ]
                                ],
                                [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("wrc")]]
                              ]
                            ],
                            [sym("set!"), sym("total"), [sym("+"), sym("total"), sym("done")]]
                          ],
                          [
                            sym("let*"),
                            [
                              [
                                sym("want"),
                                sym("i64"),
                                [
                                  sym("load"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ud"), 8n]]],
                                  0n
                                ]
                              ],
                              [sym("done"), sym("i64"), sym("res")],
                              [
                                sym("buf"),
                                sym("i64"),
                                [
                                  sym("load"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("ud"), 8n]]],
                                  0n
                                ]
                              ],
                              [
                                sym("foff"),
                                sym("i64"),
                                [
                                  sym("load"),
                                  sym("i64"),
                                  [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("ud"), 8n]]],
                                  0n
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("and"), [sym(">"), sym("res"), 0n], [sym("<"), sym("res"), sym("want")]],
                              [
                                sym("while"),
                                [sym("<"), sym("done"), sym("want")],
                                [
                                  sym("let"),
                                  [
                                    [
                                      sym("rrc"),
                                      sym("i64"),
                                      [
                                        sym("sys"),
                                        sym("pread64"),
                                        sym("fd"),
                                        [sym("+"), sym("buf"), sym("done")],
                                        [sym("-"), sym("want"), sym("done")],
                                        [sym("+"), sym("foff"), sym("done")]
                                      ]
                                    ]
                                  ],
                                  [sym("if"), [sym("=="), sym("rrc"), -4n], [sym("continue")]],
                                  [
                                    sym("if"),
                                    [sym("<"), sym("rrc"), 0n],
                                    [sym("progn"), [sym("set!"), sym("err_rc"), sym("rrc")], [sym("break")]]
                                  ],
                                  [sym("if"), [sym("=="), sym("rrc"), 0n], [sym("break")]],
                                  [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rrc")]]
                                ]
                              ]
                            ],
                            [
                              sym("store"),
                              sym("i64"),
                              [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ud"), 8n]]],
                              0n,
                              sym("done")
                            ]
                          ]
                        ]
                      ],
                      [sym("set!"), sym("cq_head"), [sym("+"), sym("cq_head"), 1n]],
                      [sym("set!"), sym("got"), [sym("+"), sym("got"), 1n]]
                    ]
                  ],
                  [
                    sym("store-rel"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_head")]],
                    0n,
                    [sym("trunc"), sym("i32"), sym("cq_head")]
                  ]
                ]
              ],
              [sym("sys-void"), sym("munmap"), sym("sqes_ptr"), sym("sqes_sz")],
              [
                sym("if"),
                [sym("=="), sym("single_mm"), 0n],
                [sym("sys-void"), sym("munmap"), sym("cq_ptr"), sym("cring_sz")]
              ],
              [sym("sys-void"), sym("munmap"), sym("sq_ptr"), sym("map_s_sz")],
              [sym("sys-void"), sym("close"), sym("ring_fd")],
              [sym("if"), [sym("<"), sym("err_rc"), 0n], [sym("ret"), sym("err_rc")]],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("is_write"), 0n], [sym("!="), sym("do_sync"), 0n]],
                [
                  sym("let"),
                  [[sym("frc"), sym("i64"), -4n]],
                  [
                    sym("while"),
                    [sym("=="), sym("frc"), -4n],
                    [sym("set!"), sym("frc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
                  ],
                  [sym("if"), [sym("<"), sym("frc"), 0n], [sym("ret"), sym("frc")]]
                ]
              ],
              [sym("ret"), [sym("if"), [sym("!="), sym("is_write"), 0n], sym("total"), 0n]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Check vec tag (5) and header kind (104), returning payload pointer or 0 on mismatch. */
export function xaAirRtW1uCheckVecRoutine(): unknown {
  return [
    sym("routine"),
    "rt_w1u_check_vec",
    [[sym("v"), sym("val")], [sym("out"), sym("ptr")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [sym("if"), [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7n], 5n], [sym("ret"), 0n]],
    [
      sym("let*"),
      [
        [sym("p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n]],
        [sym("kind"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
      ],
      [sym("if"), [sym("!="), sym("kind"), 104n], [sym("ret"), 0n]],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8n]]],
        [sym("store"), sym("i64"), sym("out"), 0n, sym("n")],
        [sym("ret"), [sym("+"), sym("p"), 16n]]
      ]
    ]
  ];
}

/**
 * uring-batch-pwrite-sync: validates vec inputs, submits via real io_uring (with pwrite64 fallback).
 * Uses 768 B stack scratch for <=32 entries and mmap scratch for 33..1024 entries (green-actor stack safe).
 */
export function xaAirRtW1uUringBatchPwriteRoutine(): unknown {
  return [
    sym("routine"),
    "rt_b_uring_batch_pwrite_sync",
    [
      [sym("fd_v"), sym("val")],
      [sym("bufs_v"), sym("val")],
      [sym("offs_v"), sym("val")],
      [sym("sync_v"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 4n],
    [
      sym("if"),
      [
        sym("or"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
        [sym("!="), [sym("and"), [sym("val->i64"), sym("sync_v")], 7n], 0n]
      ],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
        [sym("do_sync"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("sync_v")], 3n]],
        [sym("binfo"), sym("ptr"), [sym("alloca"), 8n]],
        [sym("oinfo"), sym("ptr"), [sym("alloca"), 8n]],
        [sym("bufs_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("bufs_v"), sym("binfo")]],
        [sym("offs_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("offs_v"), sym("oinfo")]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("bufs_data"), 0n], [sym("=="), sym("offs_data"), 0n]],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("bn"), sym("i64"), [sym("load"), sym("i64"), sym("binfo"), 0n]],
          [sym("on"), sym("i64"), [sym("load"), sym("i64"), sym("oinfo"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("bn"), sym("on")],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("bn"), 1024n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_max_batch"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("if"), [sym("=="), sym("bn"), 0n], [sym("ret"), [sym("fix-word"), 0n]]],
        [
          sym("let*"),
          [
            [sym("small_scr"), sym("ptr"), [sym("alloca"), 768n]],
            [sym("use_mm"), sym("i64"), [sym("if"), [sym(">"), sym("bn"), 32n], 1n, 0n]],
            [
              sym("mm_ptr"),
              sym("i64"),
              [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("call"), "rt_w1s_mmap_anon", 24576n, 0n], 0n]
            ]
          ],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("use_mm"), 0n], [sym("<"), sym("mm_ptr"), 0n]],
            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
          ],
          [
            sym("let*"),
            [
              [
                sym("base_s"),
                sym("i64"),
                [sym("if"), [sym("!="), sym("use_mm"), 0n], sym("mm_ptr"), [sym("ptr->i64"), sym("small_scr")]]
              ],
              [sym("stride"), sym("i64"), [sym("if"), [sym("!="), sym("use_mm"), 0n], 8192n, 256n]],
              [sym("bufs_arr"), sym("i64"), sym("base_s")],
              [sym("offs_arr"), sym("i64"), [sym("+"), sym("base_s"), sym("stride")]],
              [sym("lens_arr"), sym("i64"), [sym("+"), sym("base_s"), [sym("*"), sym("stride"), 2n]]],
              [sym("bp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bufs_v")], 5n], 16n]],
              [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("offs_v")], 5n], 16n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("bn")],
              [
                sym("let*"),
                [
                  [
                    sym("bv"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("bp")], [sym("*"), sym("i"), 8n]]
                  ],
                  [
                    sym("ov"),
                    sym("val"),
                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("op")], [sym("*"), sym("i"), 8n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), [sym("val->i64"), sym("bv")], 7n], 2n],
                  [
                    sym("progn"),
                    [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576n]],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_strv"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), [sym("val->i64"), sym("ov")], 7n], 0n],
                  [
                    sym("progn"),
                    [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576n]],
                    [sym("call-void"), "rt_err_not_num"],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("off_i"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("ov")], 3n]],
                    [sym("s_obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bv")], 2n]],
                    [sym("s_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("s_obj")], 8n]],
                    [sym("s_buf"), sym("i64"), [sym("+"), sym("s_obj"), 16n]]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("off_i"), 0n],
                    [
                      sym("progn"),
                      [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576n]],
                      [sym("call-void"), "rt_w1s_io_err"],
                      [sym("ret"), [null]]
                    ]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8n]]],
                    0n,
                    sym("s_buf")
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8n]]],
                    0n,
                    sym("off_i")
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8n]]],
                    0n,
                    sym("s_len")
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1u_uring_submit",
                    sym("fd"),
                    sym("bn"),
                    sym("bufs_arr"),
                    sym("offs_arr"),
                    sym("lens_arr"),
                    sym("do_sync"),
                    1n
                  ]
                ]
              ],
              [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576n]],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3n]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * uring-batch-pread-u8: GC-safe batch pread via real io_uring (with pread64 fallback).
 * Pre-allocates rooted nil output vec (kind 104) via rt_alloc, populates u8-vec elements with write barrier,
 * and uses compact 768 B stack scratch for <=32 entries (mmap scratch for 33..1024 entries).
 */
export function xaAirRtW1uUringBatchPreadU8Routine(): unknown {
  return [
    sym("routine"),
    "rt_b_uring_batch_pread_u8",
    [[sym("fd_v"), sym("val")], [sym("lens_v"), sym("val")], [sym("offs_v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("call-void"), "rt_w1s_chk_cap", 2n],
    [
      sym("if"),
      [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7n], 0n],
      [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
    ],
    [
      sym("let*"),
      [
        [sym("linfo"), sym("ptr"), [sym("alloca"), 8n]],
        [sym("oinfo"), sym("ptr"), [sym("alloca"), 8n]],
        [sym("lens_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("lens_v"), sym("linfo")]],
        [sym("offs_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("offs_v"), sym("oinfo")]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("lens_data"), 0n], [sym("=="), sym("offs_data"), 0n]],
        [
          sym("progn"),
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3n]],
          [sym("ln"), sym("i64"), [sym("load"), sym("i64"), sym("linfo"), 0n]],
          [sym("on"), sym("i64"), [sym("load"), sym("i64"), sym("oinfo"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), sym("ln"), sym("on")],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("u>"), sym("ln"), 1024n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_max_batch"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("ln"), 0n],
          [sym("ret"), [sym("call"), "rt_b_vec", 0n, [sym("i64->ptr"), 0n]]]
        ],
        [
          sym("let*"),
          [[sym("total"), sym("i64"), 0n], [sym("vi"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("vi"), sym("ln")],
            [
              sym("let*"),
              [
                [sym("lp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("lens_v")], 5n], 16n]],
                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("offs_v")], 5n], 16n]],
                [
                  sym("lv"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), sym("lp")], [sym("*"), sym("vi"), 8n]]
                ],
                [
                  sym("ov"),
                  sym("val"),
                  [sym("load"), sym("val"), [sym("i64->ptr"), sym("op")], [sym("*"), sym("vi"), 8n]]
                ]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("!="), [sym("and"), [sym("val->i64"), sym("lv")], 7n], 0n],
                  [sym("!="), [sym("and"), [sym("val->i64"), sym("ov")], 7n], 0n]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
              ],
              [
                sym("let*"),
                [
                  [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("lv")], 3n]],
                  [sym("roff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("ov")], 3n]]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("rlen"), 0n], [sym("<"), sym("roff"), 0n]],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ],
                [sym("set!"), sym("total"), [sym("+"), sym("total"), sym("rlen")]],
                [
                  sym("if"),
                  [sym("u>"), sym("total"), 67108864n],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ]
              ]
            ],
            [sym("set!"), sym("vi"), [sym("+"), sym("vi"), 1n]]
          ],
          [
            sym("let*"),
            [
              [sym("vtot"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("ln"), 3n]]],
              [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("vtot")]],
              [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
            ],
            [sym("store"), sym("i64"), sym("vpp"), 0n, [sym("or"), [sym("shl"), sym("vtot"), 8n], 104n]],
            [sym("store"), sym("i64"), sym("vpp"), 8n, sym("ln")],
            [
              sym("let"),
              [[sym("ni"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<"), sym("ni"), sym("ln")],
                [sym("store"), sym("val"), sym("vpp"), [sym("+"), 16n, [sym("*"), sym("ni"), 8n]], [null]],
                [sym("set!"), sym("ni"), [sym("+"), sym("ni"), 1n]]
              ]
            ],
            [
              sym("let"),
              [[sym("out_v"), sym("val"), [sym("i64->val"), [sym("or"), sym("vp"), 5n]]]],
              [
                sym("let"),
                [[sym("ai"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("ai"), sym("ln")],
                  [
                    sym("let*"),
                    [
                      [sym("lp2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("lens_v")], 5n], 16n]],
                      [
                        sym("lv2"),
                        sym("val"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), sym("lp2")], [sym("*"), sym("ai"), 8n]]
                      ],
                      [sym("rlen2"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("lv2")], 3n]],
                      [
                        sym("u8v"),
                        sym("val"),
                        [
                          sym("call"),
                          "rt_b_u8_vec_make",
                          [sym("fix-word"), [sym("shl"), sym("rlen2"), 3n]],
                          [sym("fix-word"), 0n]
                        ]
                      ],
                      [sym("out_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out_v")], 5n], 16n]],
                      [sym("slot_addr"), sym("i64"), [sym("+"), sym("out_p"), [sym("*"), sym("ai"), 8n]]]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("slot_addr")], 0n, sym("u8v")],
                    [sym("call-void"), "rt_rem_slot", sym("slot_addr"), [sym("val->i64"), sym("u8v")]]
                  ],
                  [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1n]]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("small_scr"), sym("ptr"), [sym("alloca"), 768n]],
                  [sym("use_mm"), sym("i64"), [sym("if"), [sym(">"), sym("ln"), 32n], 1n, 0n]],
                  [
                    sym("mm_ptr"),
                    sym("i64"),
                    [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("call"), "rt_w1s_mmap_anon", 24576n, 0n], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("use_mm"), 0n], [sym("<"), sym("mm_ptr"), 0n]],
                  [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [null]]]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("base_s"),
                      sym("i64"),
                      [sym("if"), [sym("!="), sym("use_mm"), 0n], sym("mm_ptr"), [sym("ptr->i64"), sym("small_scr")]]
                    ],
                    [sym("stride"), sym("i64"), [sym("if"), [sym("!="), sym("use_mm"), 0n], 8192n, 256n]],
                    [sym("bufs_arr"), sym("i64"), sym("base_s")],
                    [sym("lens_arr"), sym("i64"), [sym("+"), sym("base_s"), sym("stride")]],
                    [sym("offs_arr"), sym("i64"), [sym("+"), sym("base_s"), [sym("*"), sym("stride"), 2n]]],
                    [sym("bi"), sym("i64"), 0n]
                  ],
                  [
                    sym("while"),
                    [sym("<"), sym("bi"), sym("ln")],
                    [
                      sym("let*"),
                      [
                        [sym("out_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out_v")], 5n], 16n]],
                        [
                          sym("u8v"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), sym("out_p")], [sym("*"), sym("bi"), 8n]]
                        ],
                        [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5n], 16n]],
                        [sym("lp3"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("lens_v")], 5n], 16n]],
                        [sym("op3"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("offs_v")], 5n], 16n]],
                        [
                          sym("lv3"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), sym("lp3")], [sym("*"), sym("bi"), 8n]]
                        ],
                        [
                          sym("ov3"),
                          sym("val"),
                          [sym("load"), sym("val"), [sym("i64->ptr"), sym("op3")], [sym("*"), sym("bi"), 8n]]
                        ],
                        [sym("rlen3"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("lv3")], 3n]],
                        [sym("roff3"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("ov3")], 3n]]
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("bi"), 8n]]],
                        0n,
                        sym("dst")
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("bi"), 8n]]],
                        0n,
                        sym("rlen3")
                      ],
                      [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("bi"), 8n]]],
                        0n,
                        sym("roff3")
                      ]
                    ],
                    [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]]
                  ],
                  [
                    sym("let"),
                    [
                      [
                        sym("rc"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_w1u_uring_submit",
                          sym("fd"),
                          sym("ln"),
                          sym("bufs_arr"),
                          sym("offs_arr"),
                          sym("lens_arr"),
                          0n,
                          0n
                        ]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("<"), sym("rc"), 0n],
                      [
                        sym("progn"),
                        [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576n]],
                        [sym("call-void"), "rt_w1s_io_err"],
                        [sym("ret"), [null]]
                      ]
                    ],
                    [
                      sym("let"),
                      [[sym("ui"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("ui"), sym("ln")],
                        [
                          sym("let*"),
                          [
                            [sym("out_p2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out_v")], 5n], 16n]],
                            [
                              sym("u8v2"),
                              sym("val"),
                              [sym("load"), sym("val"), [sym("i64->ptr"), sym("out_p2")], [sym("*"), sym("ui"), 8n]]
                            ],
                            [
                              sym("actual"),
                              sym("i64"),
                              [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ui"), 8n]]],
                                0n
                              ]
                            ]
                          ],
                          [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("u8v2")], 5n]],
                            8n,
                            sym("actual")
                          ]
                        ],
                        [sym("set!"), sym("ui"), [sym("+"), sym("ui"), 1n]]
                      ]
                    ],
                    [sym("if"), [sym("!="), sym("use_mm"), 0n], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576n]],
                    [sym("ret"), sym("out_v")]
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

/** Assembles all uring/mmap routines for the runtime linker. */
export function xaAirRtW1uRoutines(): unknown {
  return [
    xaAirRtW1uLockRoutine(),
    xaAirRtW1uUnlockRoutine(),
    xaAirRtW1uSlotAddrRoutine(),
    xaAirRtW1uFdMmapRoRoutine(),
    xaAirRtW1uHandleDecodeRoutine(),
    xaAirRtW1uFdMunmapRoutine(),
    xaAirRtW1uFdMmapLenRoutine(),
    xaAirRtW1uCheckRangeRoutine(),
    xaAirRtW1uAcquireReaderRoutine(),
    xaAirRtW1uReleaseReaderRoutine(),
    xaAirRtW1uFdMmapReadU8Routine(),
    xaAirRtW1uFdMmapReadI64Routine(),
    xaAirRtW1uFdMmapReadI64VecRoutine(),
    xaAirRtW1uFdMmapReadF64VecRoutine(),
    xaAirRtW1uUringProbeRoutine(),
    xaAirRtW1uPwriteFallbackRoutine(),
    xaAirRtW1uPreadFallbackRoutine(),
    xaAirRtW1uUringSubmitRoutine(),
    xaAirRtW1uCheckVecRoutine(),
    xaAirRtW1uUringBatchPwriteRoutine(),
    xaAirRtW1uUringBatchPreadU8Routine()
  ];
}

