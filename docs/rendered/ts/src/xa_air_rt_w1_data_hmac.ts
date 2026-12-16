// [Alien pure view (ts) | 25 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Static error strings for invalid midstate/block arguments passed to HMAC-SHA256 and SHA-256 midstate builtins. */
export function xaAirRtW1dHmacData(): unknown {
  return [
    [
      sym("data"),
      "rt_d_hmac_sha256_bad_st",
      "string",
      "bytes-hmac-sha256-mac: state must be 64 bytes\n"
    ],
    [
      sym("data"),
      "rt_d_hmac_sha384_bad_st",
      "string",
      "bytes-hmac-sha384-mac: state must be 128 bytes\n"
    ],
    [
      sym("data"),
      "rt_d_sha256_mid_bad_blk",
      "string",
      "bytes-sha256-midstate: input length must be a positive multiple of 64\n"
    ],
    [
      sym("data"),
      "rt_d_sha256_mid_bad_arg",
      "string",
      "bytes-sha256-from-midstate: invalid state, prefix, or output length\n"
    ],
    [
      sym("data"),
      "rt_d_sha256_slice_bad_arg",
      "string",
      "bytes-sha256-slice: invalid offset, length, or total size\n"
    ],
    [sym("data"), "rt_d_cc_bad_key", "string", "bytes-chacha20: key must be 32 bytes\n"],
    [sym("data"), "rt_d_cc_bad_nonce", "string", "bytes-chacha20: nonce must be 12 bytes\n"],
    [sym("data"), "rt_d_cc_bad_ctr", "string", "bytes-chacha20: counter out of u32 range\n"],
    [sym("data"), "rt_d_cc_ctr_ovf", "string", "bytes-chacha20: counter overflow\n"],
    [
      sym("data"),
      "rt_d_hkdf_bad_arg",
      "string",
      "bytes-hkdf-sha256: invalid label, context, or output length\n"
    ]
  ];
}

/** Precompute 64-byte opaque HMAC-SHA256 midstate `ipad_st[32] || opad_st[32]` into `out_obj + 16`, wiping scratch. */
// local
function xaAirRtW1dHmacInitRawRoutine(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_hmac_sha256_init_raw",
      [[sym("$x7"), sym("kp"), sym("klen"), sym("out_obj")]],
      sym("val"),
      [
        sym("call-void"),
        "rt_w1d_hmac_sha256_midstate_raw",
        sym("kp"),
        sym("klen"),
        [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16n]]
      ],
      [
        sym("if"),
        [sym("=="), [sym("call"), "rt_w1d_sha256_hw_flag"], 0n],
        [sym("call-void"), "rt_w1d_aes_scrub_stack"]
      ],
      [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2n]]]
    ]
  ];
}

/** Frameless tailcall entrypoint `bytes-hmac-sha256-init(key) -> str(64)` plus GC-safe slow/sandbox helper. */
// local
function xaAirRtW1dHmacInitBuiltin(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_hmac_sha256_init_slow",
      [[sym("key"), sym("val")]],
      sym("val"),
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("$x8"),
          [
            sym("klen0"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 8n],
            sym("kcost"),
            [sym("select"), [sym(">"), sym("klen0"), 64n], sym("klen0"), 0n]
          ],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 2n, [sym("shr"), sym("kcost"), 6n]]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 64n]],
          [
            sym("$x2"),
            sym("ok"),
            [sym("-"), [sym("val->i64"), sym("key")], 2n],
            sym("klen"),
            [sym("$x6"), sym("ok"), 8n],
            sym("oo"),
            [sym("-"), [sym("val->i64"), sym("out")], 2n]
          ]
        ],
        [sym("tailcall"), "rt_w1d_hmac_sha256_init_raw", [sym("+"), sym("ok"), 16n], sym("klen"), sym("oo")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_hmac_sha256_init",
      [[sym("key"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("wk"), [sym("val->i64"), sym("key")]],
        [sym("$x16"), [sym("!="), [sym("and"), sym("wk"), 7n], 2n], "rt_w1d_err_not_str_val"],
        [
          sym("$x8"),
          [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 88n]],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
              [sym("u<"), sym("nxt"), sym("hp0")],
              [sym("u>"), sym("nxt"), sym("lim")]
            ],
            "rt_w1d_hmac_sha256_init_slow",
            sym("key")
          ],
          [sym("hp-set"), sym("nxt")],
          [
            sym("let*"),
            [
              [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
              [sym("$x2"), sym("ok"), [sym("-"), sym("wk"), 2n], sym("klen"), [sym("$x6"), sym("ok"), 8n]]
            ],
            [sym("$x3"), sym("op"), 0n, 22544n, 8n, 64n, 80n, 0n],
            [
              sym("tailcall"),
              "rt_w1d_hmac_sha256_init_raw",
              [sym("+"), sym("ok"), 16n],
              sym("klen"),
              sym("hp0")
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compute 32-byte HMAC-SHA256 tag from precomputed 64-byte midstate `stp` into `out_obj + 16`, wiping scratch. */
// local
function xaAirRtW1dHmacMacRawRoutine(): unknown {
  return [[sym("routine"), "rt_w1d_hmac_sha256_mac_raw", [[sym("$x7"), sym("stp"), sym("mp"), sym("mlen"), sym("out_obj")]], sym("val"), [
    sym("let*"),
    [
      [sym("scratch"), sym("ptr"), [sym("alloca"), 160n]],
      [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
      [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("stp")]],
      [sym("$x2"), sym("shani"), [sym("call"), "rt_w1d_sha256_hw_flag"], sym("pos"), 0n]
    ],
    [
      sym("vstore"),
      [sym("vec"), sym("i8"), 16n],
      sym("scratch"),
      0n,
      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sptr"), 0n]
    ],
    [
      sym("vstore"),
      [sym("vec"), sym("i8"), 16n],
      sym("scratch"),
      16n,
      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sptr"), 16n]
    ],
    [
      sym("if"),
      [sym(">="), sym("mlen"), 64n],
      [
        sym("$x9"),
        [sym("nblks"), [sym("shr"), sym("mlen"), 6n]],
        [
          sym("$x12"),
          sym("shani"),
          [sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), sym("mp"), sym("nblks")],
          [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("scratch"), sym("mp"), sym("nblks")]
        ],
        [sym("set!"), sym("pos"), [sym("shl"), sym("nblks"), 6n]]
      ]
    ],
    [
      sym("let"),
      [
        [sym("rem"), sym("i64"), [sym("-"), sym("mlen"), sym("pos")]],
        [sym("mptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("mp"), sym("pos")]]]
      ],
      [
        sym("if"),
        [sym(">="), sym("rem"), 56n],
        [
          sym("progn"),
          [
            sym("$x3"),
            sym("mblk"),
            0n,
            [sym("load"), sym("i64"), sym("mptr"), 0n],
            8n,
            [sym("load"), sym("i64"), sym("mptr"), 8n],
            16n,
            [sym("load"), sym("i64"), sym("mptr"), 16n],
            24n,
            [sym("load"), sym("i64"), sym("mptr"), 24n],
            32n,
            [sym("load"), sym("i64"), sym("mptr"), 32n],
            40n,
            [sym("load"), sym("i64"), sym("mptr"), 40n],
            48n,
            [sym("load"), sym("i64"), sym("mptr"), 48n],
            56n,
            0n
          ],
          [
            sym("$x9"),
            [sym("i"), 56n],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("rem")],
              [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
              [sym("$x23"), sym("i"), 1n]
            ]
          ],
          [sym("$x4"), sym("mblk"), sym("rem"), 128n],
          [
            sym("$x3"),
            sym("mblk"),
            64n,
            0n,
            72n,
            0n,
            80n,
            0n,
            88n,
            0n,
            96n,
            0n,
            104n,
            0n,
            112n,
            0n,
            120n,
            [sym("bswap64"), [sym("shl"), [sym("+"), 64n, sym("mlen")], 3n]]
          ],
          [
            sym("$x12"),
            sym("shani"),
            [
              sym("call-void"),
              "rt_sha256_blocks_shani",
              sym("scratch"),
              [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
              2n
            ],
            [
              sym("call-void"),
              "rt_w1d_sha256_blocks_scalar",
              sym("scratch"),
              [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
              2n
            ]
          ]
        ],
        [
          sym("$x9"),
          [sym("i"), 0n],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("rem")],
            [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
            [sym("$x23"), sym("i"), 8n]
          ],
          [
            sym("$x9"),
            [sym("z"), sym("i")],
            [
              sym("while"),
              [sym("<"), sym("z"), 56n],
              [sym("store"), sym("i64"), sym("mblk"), sym("z"), 0n],
              [sym("$x23"), sym("z"), 8n]
            ]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("rem")],
            [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
            [sym("$x23"), sym("i"), 1n]
          ],
          [sym("$x4"), sym("mblk"), sym("rem"), 128n],
          [
            sym("store"),
            sym("i64"),
            sym("mblk"),
            56n,
            [sym("bswap64"), [sym("shl"), [sym("+"), 64n, sym("mlen")], 3n]]
          ],
          [
            sym("$x12"),
            sym("shani"),
            [
              sym("call-void"),
              "rt_sha256_blocks_shani",
              sym("scratch"),
              [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
              1n
            ],
            [
              sym("call-void"),
              "rt_w1d_sha256_blocks_scalar",
              sym("scratch"),
              [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
              1n
            ]
          ]
        ]
      ]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      32n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 0n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      36n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 4n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      40n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 8n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      44n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 12n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      48n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 16n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      52n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 20n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      56n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 24n]]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("scratch"),
      60n,
      [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 28n]]
    ],
    [
      sym("let"),
      [[sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]]],
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("scratch"),
        64n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 32n]
      ],
      [
        sym("vstore"),
        [sym("vec"), sym("i8"), 16n],
        sym("scratch"),
        80n,
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 48n]
      ]
    ],
    [
      sym("vstore"),
      [sym("vec"), sym("i8"), 16n],
      sym("scratch"),
      0n,
      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sptr"), 32n]
    ],
    [
      sym("vstore"),
      [sym("vec"), sym("i8"), 16n],
      sym("scratch"),
      16n,
      [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sptr"), 48n]
    ],
    [
      sym("$x12"),
      sym("shani"),
      [
        sym("call-void"),
        "rt_sha256_blocks_shani",
        sym("scratch"),
        [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
        1n
      ],
      [
        sym("call-void"),
        "rt_w1d_sha256_blocks_scalar",
        sym("scratch"),
        [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
        1n
      ]
    ],
    [
      sym("let"),
      [[sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16n]]]],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        0n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 0n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        4n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 4n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        8n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 8n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        12n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 12n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        16n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 16n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        20n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 20n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        24n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 24n]]
      ],
      [
        sym("store"),
        sym("i32"),
        sym("op"),
        28n,
        [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), 28n]]
      ]
    ],
    [
      sym("$x9"),
      [sym("base"), [sym("ptr->i64"), sym("scratch")], sym("wi"), 0n],
      [
        sym("while"),
        [sym("<"), sym("wi"), 160n],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("wi")]], 0n, 0n],
        [sym("$x23"), sym("wi"), 8n]
      ]
    ],
    [sym("fence")],
    [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2n]]]
  ]]];
}

/** Frameless tailcall entrypoint `bytes-hmac-sha256-mac(state64, msg) -> str(32)` plus error and GC-safe slow helpers. */
// local
function xaAirRtW1dHmacMacBuiltin(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_hmac_sha256_bad_st",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hmac_sha256_bad_st"]],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_w1d_hmac_sha256_mac_slow",
      [[sym("state64"), sym("val")], [sym("msg"), sym("val")]],
      sym("val"),
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("call-void"),
          "rt_w1d_sb_charge",
          [sym("+"), 2n, [sym("shr"), [sym("$x6"), [sym("-"), [sym("val->i64"), sym("msg")], 2n], 8n], 6n]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32n]],
          [
            sym("$x2"),
            sym("os"),
            [sym("-"), [sym("val->i64"), sym("state64")], 2n],
            sym("om"),
            [sym("-"), [sym("val->i64"), sym("msg")], 2n],
            sym("mlen"),
            [sym("$x6"), sym("om"), 8n],
            sym("oo"),
            [sym("-"), [sym("val->i64"), sym("out")], 2n]
          ]
        ],
        [
          sym("tailcall"),
          "rt_w1d_hmac_sha256_mac_raw",
          [sym("+"), sym("os"), 16n],
          [sym("+"), sym("om"), 16n],
          sym("mlen"),
          sym("oo")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_hmac_sha256_mac",
      [[sym("state64"), sym("val")], [sym("msg"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("ws"), [sym("val->i64"), sym("state64")], sym("wm"), [sym("val->i64"), sym("msg")]],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wm"), 7n], 2n]
          ],
          "rt_w1d_err_not_str_val"
        ],
        [
          sym("$x9"),
          [sym("os0"), [sym("-"), sym("ws"), 2n], sym("om0"), [sym("-"), sym("wm"), 2n]],
          [sym("$x16"), [sym("!="), [sym("$x6"), sym("os0"), 8n], 64n], "rt_w1d_hmac_sha256_bad_st"],
          [
            sym("$x8"),
            [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 56n]],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              "rt_w1d_hmac_sha256_mac_slow",
              sym("state64"),
              sym("msg")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [
                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                [sym("mlen0"), sym("i64"), [sym("$x6"), sym("om0"), 8n]]
              ],
              [sym("$x3"), sym("op"), 0n, 14352n, 8n, 32n, 48n, 0n],
              [
                sym("tailcall"),
                "rt_w1d_hmac_sha256_mac_raw",
                [sym("+"), sym("os0"), 16n],
                [sym("+"), sym("om0"), 16n],
                sym("mlen0"),
                sym("hp0")
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Compress `nblks` 64-byte blocks starting from SHA-256 IV into raw 32-byte midstate `out_obj + 16`. */
// local
function xaAirRtW1dSha256MidstateRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sha256_mid_bad_blk",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sha256_mid_bad_blk"]],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_w1d_sha256_midstate_raw",
      [[sym("$x7"), sym("bp"), sym("nblks"), sym("out_obj")]],
      sym("val"),
      [
        sym("let*"),
        [
          [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16n]]],
          [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]]
        ],
        [
          sym("vstore"),
          [sym("vec"), sym("i8"), 16n],
          sym("op"),
          0n,
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 0n]
        ],
        [
          sym("vstore"),
          [sym("vec"), sym("i8"), 16n],
          sym("op"),
          16n,
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 16n]
        ],
        [
          sym("$x12"),
          sym("shani"),
          [sym("call-void"), "rt_sha256_blocks_shani", sym("op"), sym("bp"), sym("nblks")],
          [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("op"), sym("bp"), sym("nblks")]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sha256_midstate_slow",
      [[sym("blk"), sym("val")]],
      sym("val"),
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("call-void"),
          "rt_w1d_sb_charge",
          [sym("shr"), [sym("$x6"), [sym("-"), [sym("val->i64"), sym("blk")], 2n], 8n], 6n]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32n]],
          [
            sym("$x2"),
            sym("ob"),
            [sym("-"), [sym("val->i64"), sym("blk")], 2n],
            sym("nblks"),
            [sym("shr"), [sym("$x6"), sym("ob"), 8n], 6n],
            sym("oo"),
            [sym("-"), [sym("val->i64"), sym("out")], 2n]
          ]
        ],
        [sym("tailcall"), "rt_w1d_sha256_midstate_raw", [sym("+"), sym("ob"), 16n], sym("nblks"), sym("oo")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_sha256_midstate",
      [[sym("blk"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("wb"), [sym("val->i64"), sym("blk")]],
        [sym("$x16"), [sym("!="), [sym("and"), sym("wb"), 7n], 2n], "rt_w1d_err_not_str_val"],
        [
          sym("$x8"),
          [sym("ob"), [sym("-"), sym("wb"), 2n], sym("blen"), [sym("$x6"), sym("ob"), 8n]],
          [
            sym("$x16"),
            [sym("or"), [sym("<="), sym("blen"), 0n], [sym("!="), [sym("and"), sym("blen"), 63n], 0n]],
            "rt_w1d_sha256_mid_bad_blk"
          ],
          [
            sym("$x8"),
            [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 56n]],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              "rt_w1d_sha256_midstate_slow",
              sym("blk")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
              [sym("$x3"), sym("op"), 0n, 14352n, 8n, 32n, 48n, 0n],
              [
                sym("tailcall"),
                "rt_w1d_sha256_midstate_raw",
                [sym("+"), sym("ob"), 16n],
                [sym("shr"), sym("blen"), 6n],
                sym("hp0")
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Finalize SHA-256 from precomputed 32-byte midstate over `hdr || span[mp_i64..mp_i64+mlen)` with total byte length
 * `pfx + len(hdr) + mlen`, writing `out_len` (`1..32`) bytes into `out_obj + 16` and scrubbing stack scratch.
 */
// local
function xaAirRtW1dSha256FromMidRawRoutine(): unknown {
  return [[sym("routine"), "rt_w1d_sha256_from_mid_raw", [[sym("$x7"), sym("st_p"), sym("hdr_obj"), sym("mp_i64"), sym("mlen"), sym("pfx"), sym("out_obj")]], sym("val"), [
    sym("let*"),
    [
      [sym("scratch"), sym("ptr"), [sym("alloca"), 160n]],
      [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
      [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("st_p")]],
      [sym("hp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("hdr_obj"), 16n]]],
      [sym("hlen"), sym("i64"), [sym("$x6"), sym("hdr_obj"), 8n]],
      [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("mp_i64")]],
      [
        sym("$x2"),
        sym("olen"),
        [sym("$x6"), sym("out_obj"), 8n],
        sym("tot_tail"),
        [sym("+"), sym("hlen"), sym("mlen")],
        sym("tot_bits_be"),
        [sym("bswap64"), [sym("shl"), [sym("+"), sym("pfx"), sym("tot_tail")], 3n]],
        sym("shani"),
        [sym("call"), "rt_w1d_sha256_hw_flag"],
        sym("wipe_n"),
        96n
      ]
    ],
    [
      sym("$x3"),
      sym("scratch"),
      0n,
      [sym("load"), sym("i64"), sym("sptr"), 0n],
      8n,
      [sym("load"), sym("i64"), sym("sptr"), 8n],
      16n,
      [sym("load"), sym("i64"), sym("sptr"), 16n],
      24n,
      [sym("load"), sym("i64"), sym("sptr"), 24n]
    ],
    [
      sym("if"),
      [sym("<"), sym("tot_tail"), 56n],
      [
        sym("progn"),
        [sym("$x3"), sym("mblk"), 0n, 0n, 8n, 0n, 16n, 0n, 24n, 0n, 32n, 0n, 40n, 0n, 48n, 0n],
        [
          sym("$x9"),
          [sym("i"), 0n],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("i"), 8n], sym("hlen")],
            [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("hp"), sym("i")]],
            [sym("$x23"), sym("i"), 8n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("hlen")],
            [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("hp"), sym("i")]],
            [sym("$x23"), sym("i"), 1n]
          ]
        ],
        [
          sym("let"),
          [[sym("j"), sym("i64"), 0n], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("hlen")]]],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("j"), 8n], sym("mlen")],
            [sym("store"), sym("i64"), sym("dst"), sym("j"), [sym("load"), sym("i64"), sym("mp"), sym("j")]],
            [sym("$x23"), sym("j"), 8n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("mlen")],
            [sym("store"), sym("i8"), sym("dst"), sym("j"), [sym("load"), sym("i8"), sym("mp"), sym("j")]],
            [sym("$x23"), sym("j"), 1n]
          ]
        ],
        [sym("$x4"), sym("mblk"), sym("tot_tail"), 128n],
        [sym("store"), sym("i64"), sym("mblk"), 56n, sym("tot_bits_be")],
        [
          sym("$x12"),
          sym("shani"),
          [
            sym("call-void"),
            "rt_sha256_blocks_shani",
            sym("scratch"),
            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
            1n
          ],
          [
            sym("call-void"),
            "rt_w1d_sha256_blocks_scalar",
            sym("scratch"),
            [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
            1n
          ]
        ]
      ],
      [
        sym("$x9"),
        [sym("fill"), 0n, sym("hpos"), 0n, sym("mpos"), 0n],
        [sym("set!"), sym("wipe_n"), 160n],
        [
          sym("if"),
          [sym(">="), sym("hlen"), 64n],
          [
            sym("$x9"),
            [sym("nb"), [sym("shr"), sym("hlen"), 6n]],
            [
              sym("$x12"),
              sym("shani"),
              [
                sym("call-void"),
                "rt_sha256_blocks_shani",
                sym("scratch"),
                [sym("+"), sym("hdr_obj"), 16n],
                sym("nb")
              ],
              [
                sym("call-void"),
                "rt_w1d_sha256_blocks_scalar",
                sym("scratch"),
                [sym("+"), sym("hdr_obj"), 16n],
                sym("nb")
              ]
            ],
            [sym("set!"), sym("hpos"), [sym("shl"), sym("nb"), 6n]]
          ]
        ],
        [
          sym("let"),
          [
            [sym("hrem"), sym("i64"), [sym("-"), sym("hlen"), sym("hpos")]],
            [sym("hsrc"), sym("ptr"), [sym("ptr+"), sym("hp"), sym("hpos")]],
            [sym("hi"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("hi"), sym("hrem")],
            [sym("store"), sym("i8"), sym("mblk"), sym("hi"), [sym("load"), sym("i8"), sym("hsrc"), sym("hi")]],
            [sym("$x23"), sym("hi"), 1n]
          ],
          [sym("set!"), sym("fill"), sym("hrem")]
        ],
        [
          sym("if"),
          [sym(">"), sym("fill"), 0n],
          [
            sym("$x9"),
            [sym("need"), [sym("-"), 64n, sym("fill")]],
            [
              sym("if"),
              [sym(">="), sym("mlen"), sym("need")],
              [
                sym("let"),
                [[sym("k"), sym("i64"), 0n], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("fill")]]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("need")],
                  [sym("store"), sym("i8"), sym("dst"), sym("k"), [sym("load"), sym("i8"), sym("mp"), sym("k")]],
                  [sym("$x23"), sym("k"), 1n]
                ],
                [
                  sym("$x12"),
                  sym("shani"),
                  [
                    sym("call-void"),
                    "rt_sha256_blocks_shani",
                    sym("scratch"),
                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
                    1n
                  ],
                  [
                    sym("call-void"),
                    "rt_w1d_sha256_blocks_scalar",
                    sym("scratch"),
                    [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
                    1n
                  ]
                ],
                [sym("$x10"), sym("fill"), 0n, sym("mpos"), sym("need")]
              ],
              [
                sym("let"),
                [[sym("k"), sym("i64"), 0n], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("fill")]]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("mlen")],
                  [sym("store"), sym("i8"), sym("dst"), sym("k"), [sym("load"), sym("i8"), sym("mp"), sym("k")]],
                  [sym("$x23"), sym("k"), 1n]
                ],
                [sym("$x23"), sym("fill"), sym("mlen")],
                [sym("set!"), sym("mpos"), sym("mlen")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym(">="), [sym("-"), sym("mlen"), sym("mpos")], 64n],
          [
            sym("$x9"),
            [sym("nb"), [sym("shr"), [sym("-"), sym("mlen"), sym("mpos")], 6n]],
            [
              sym("$x12"),
              sym("shani"),
              [
                sym("call-void"),
                "rt_sha256_blocks_shani",
                sym("scratch"),
                [sym("+"), sym("mp_i64"), sym("mpos")],
                sym("nb")
              ],
              [
                sym("call-void"),
                "rt_w1d_sha256_blocks_scalar",
                sym("scratch"),
                [sym("+"), sym("mp_i64"), sym("mpos")],
                sym("nb")
              ]
            ],
            [sym("$x23"), sym("mpos"), [sym("shl"), sym("nb"), 6n]]
          ]
        ],
        [
          sym("let"),
          [
            [sym("mrem"), sym("i64"), [sym("-"), sym("mlen"), sym("mpos")]],
            [sym("msrc"), sym("ptr"), [sym("ptr+"), sym("mp"), sym("mpos")]],
            [sym("mi"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("mi"), sym("mrem")],
            [
              sym("store"),
              sym("i8"),
              sym("mblk"),
              [sym("+"), sym("fill"), sym("mi")],
              [sym("load"), sym("i8"), sym("msrc"), sym("mi")]
            ],
            [sym("$x23"), sym("mi"), 1n]
          ],
          [sym("$x23"), sym("fill"), sym("mrem")]
        ],
        [sym("$x4"), sym("mblk"), sym("fill"), 128n],
        [
          sym("$x9"),
          [sym("zi"), [sym("+"), sym("fill"), 1n]],
          [
            sym("if"),
            [sym(">="), sym("fill"), 56n],
            [
              sym("progn"),
              [
                sym("while"),
                [sym("<"), sym("zi"), 120n],
                [sym("$x4"), sym("mblk"), sym("zi"), 0n],
                [sym("$x23"), sym("zi"), 1n]
              ],
              [sym("store"), sym("i64"), sym("mblk"), 120n, sym("tot_bits_be")],
              [
                sym("$x12"),
                sym("shani"),
                [
                  sym("call-void"),
                  "rt_sha256_blocks_shani",
                  sym("scratch"),
                  [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
                  2n
                ],
                [
                  sym("call-void"),
                  "rt_w1d_sha256_blocks_scalar",
                  sym("scratch"),
                  [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
                  2n
                ]
              ]
            ],
            [
              sym("progn"),
              [
                sym("while"),
                [sym("<"), sym("zi"), 56n],
                [sym("$x4"), sym("mblk"), sym("zi"), 0n],
                [sym("$x23"), sym("zi"), 1n]
              ],
              [sym("store"), sym("i64"), sym("mblk"), 56n, sym("tot_bits_be")],
              [
                sym("$x12"),
                sym("shani"),
                [
                  sym("call-void"),
                  "rt_sha256_blocks_shani",
                  sym("scratch"),
                  [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
                  1n
                ],
                [
                  sym("call-void"),
                  "rt_w1d_sha256_blocks_scalar",
                  sym("scratch"),
                  [sym("+"), [sym("ptr->i64"), sym("scratch")], 32n],
                  1n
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
        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16n]]],
        [sym("wi"), sym("i64"), 0n]
      ],
      [
        sym("while"),
        [sym("<="), [sym("+"), sym("wi"), 4n], sym("olen")],
        [
          sym("store"),
          sym("i32"),
          sym("op"),
          sym("wi"),
          [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
        ],
        [sym("$x23"), sym("wi"), 4n]
      ],
      [
        sym("$x11"),
        [sym("<"), sym("wi"), sym("olen")],
        [
          sym("store"),
          sym("i32"),
          sym("mblk"),
          0n,
          [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
        ],
        [
          sym("$x9"),
          [sym("bi"), 0n, sym("rem"), [sym("-"), sym("olen"), sym("wi")]],
          [
            sym("while"),
            [sym("<"), sym("bi"), sym("rem")],
            [
              sym("store"),
              sym("i8"),
              sym("op"),
              [sym("+"), sym("wi"), sym("bi")],
              [sym("load"), sym("i8"), sym("mblk"), sym("bi")]
            ],
            [sym("$x23"), sym("bi"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("$x9"),
      [sym("base"), [sym("ptr->i64"), sym("scratch")], sym("zi"), 0n],
      [
        sym("while"),
        [sym("<"), sym("zi"), sym("wipe_n")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("zi")]], 0n, 0n],
        [sym("$x23"), sym("zi"), 8n]
      ]
    ],
    [sym("fence")],
    [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2n]]]
  ]]];
}

/** Frameless tailcall entrypoint `bytes-sha256-from-midstate(st32, hdr, msg, prefix_bytes, out_len)` plus slow/error helpers. */
// local
function xaAirRtW1dSha256FromMidBuiltin(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sha256_mid_bad_arg",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sha256_mid_bad_arg"]],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_w1d_sha256_from_mid_slow",
      [
        [sym("st32"), sym("val")],
        [sym("hdr"), sym("val")],
        [sym("msg"), sym("val")],
        [sym("pfx_v"), sym("val")],
        [sym("olen_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("pfx"),
          [sym("sar"), [sym("val->i64"), sym("pfx_v")], 3n],
          sym("olen"),
          [sym("sar"), [sym("val->i64"), sym("olen_v")], 3n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("$x9"),
            [
              sym("hl"),
              [sym("$x6"), [sym("-"), [sym("val->i64"), sym("hdr")], 2n], 8n],
              sym("ml"),
              [sym("$x6"), [sym("-"), [sym("val->i64"), sym("msg")], 2n], 8n]
            ],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 1n, [sym("shr"), [sym("+"), [sym("+"), sym("hl"), sym("ml")], 8n], 6n]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("olen")]],
            [
              sym("$x2"),
              sym("os"),
              [sym("-"), [sym("val->i64"), sym("st32")], 2n],
              sym("oh"),
              [sym("-"), [sym("val->i64"), sym("hdr")], 2n],
              sym("om"),
              [sym("-"), [sym("val->i64"), sym("msg")], 2n],
              sym("ml"),
              [sym("$x6"), sym("om"), 8n],
              sym("oo"),
              [sym("-"), [sym("val->i64"), sym("out")], 2n]
            ]
          ],
          [
            sym("tailcall"),
            "rt_w1d_sha256_from_mid_raw",
            [sym("+"), sym("os"), 16n],
            sym("oh"),
            [sym("+"), sym("om"), 16n],
            sym("ml"),
            sym("pfx"),
            sym("oo")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_sha256_from_midstate",
      [
        [sym("st32"), sym("val")],
        [sym("hdr"), sym("val")],
        [sym("msg"), sym("val")],
        [sym("pfx_v"), sym("val")],
        [sym("olen_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("st32")],
          sym("wh"),
          [sym("val->i64"), sym("hdr")],
          sym("wm"),
          [sym("val->i64"), sym("msg")],
          sym("wp"),
          [sym("val->i64"), sym("pfx_v")],
          sym("wo"),
          [sym("val->i64"), sym("olen_v")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wm"), 7n], 2n]
          ],
          "rt_w1d_err_not_str_val"
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wo"), 7n], 0n]
          ],
          "rt_w1d_err_not_num_val"
        ],
        [
          sym("$x8"),
          [
            sym("os0"),
            [sym("-"), sym("ws"), 2n],
            sym("oh0"),
            [sym("-"), sym("wh"), 2n],
            sym("om0"),
            [sym("-"), sym("wm"), 2n],
            sym("pfx"),
            [sym("sar"), sym("wp"), 3n],
            sym("olen"),
            [sym("sar"), sym("wo"), 3n],
            sym("hlen"),
            [sym("$x6"), sym("oh0"), 8n],
            sym("mlen"),
            [sym("$x6"), sym("om0"), 8n]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("!="), [sym("$x6"), sym("os0"), 8n], 32n],
              [sym("<"), sym("pfx"), 0n],
              [sym("!="), [sym("and"), sym("pfx"), 63n], 0n],
              [sym(">"), sym("pfx"), 72057594037927936n],
              [sym("<"), sym("olen"), 1n],
              [sym(">"), sym("olen"), 32n],
              [sym(">"), [sym("+"), sym("hlen"), sym("mlen")], 536870912n]
            ],
            "rt_w1d_sha256_mid_bad_arg"
          ],
          [
            sym("$x8"),
            [
              sym("totb"),
              [sym("and"), [sym("+"), sym("olen"), 24n], -8n],
              sym("hp0"),
              [sym("hp-get")],
              sym("lim"),
              [sym("hl-get")],
              sym("nxt"),
              [sym("+"), sym("hp0"), sym("totb")]
            ],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              "rt_w1d_sha256_from_mid_slow",
              sym("st32"),
              sym("hdr"),
              sym("msg"),
              sym("pfx_v"),
              sym("olen_v")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
              [sym("$x3"), sym("op"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n], 8n, sym("olen")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8n, 0n],
              [
                sym("tailcall"),
                "rt_w1d_sha256_from_mid_raw",
                [sym("+"), sym("os0"), 16n],
                sym("oh0"),
                [sym("+"), sym("om0"), 16n],
                sym("mlen"),
                sym("pfx"),
                sym("hp0")
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Frameless tailcall entrypoint `bytes-sha256-slice(hdr, data, off, slen) -> str(32)` computing zero-copy
 * SHA-256(hdr || data[off..off+slen)) via the shared SHA-NI / scalar streaming core.
 */
// local
function xaAirRtW1dSha256SliceBuiltin(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sha256_slice_bad_arg",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sha256_slice_bad_arg"]],
      [sym("ret"), [null]]
    ],
    [
      sym("routine"),
      "rt_w1d_sha256_slice_slow",
      [
        [sym("hdr"), sym("val")],
        [sym("data"), sym("val")],
        [sym("off_v"), sym("val")],
        [sym("slen_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("off"),
          [sym("sar"), [sym("val->i64"), sym("off_v")], 3n],
          sym("slen"),
          [sym("sar"), [sym("val->i64"), sym("slen_v")], 3n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("$x9"),
            [sym("hl"), [sym("$x6"), [sym("-"), [sym("val->i64"), sym("hdr")], 2n], 8n]],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 1n, [sym("shr"), [sym("+"), [sym("+"), sym("hl"), sym("slen")], 8n], 6n]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32n]],
            [
              sym("$x2"),
              sym("oh"),
              [sym("-"), [sym("val->i64"), sym("hdr")], 2n],
              sym("od"),
              [sym("-"), [sym("val->i64"), sym("data")], 2n],
              sym("oo"),
              [sym("-"), [sym("val->i64"), sym("out")], 2n]
            ]
          ],
          [
            sym("tailcall"),
            "rt_w1d_sha256_from_mid_raw",
            [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]],
            sym("oh"),
            [sym("+"), [sym("+"), sym("od"), 16n], sym("off")],
            sym("slen"),
            0n,
            sym("oo")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_sha256_slice",
      [
        [sym("hdr"), sym("val")],
        [sym("data"), sym("val")],
        [sym("off_v"), sym("val")],
        [sym("slen_v"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wh"),
          [sym("val->i64"), sym("hdr")],
          sym("wd"),
          [sym("val->i64"), sym("data")],
          sym("wo"),
          [sym("val->i64"), sym("off_v")],
          sym("wl"),
          [sym("val->i64"), sym("slen_v")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wd"), 7n], 2n]
          ],
          "rt_w1d_err_not_str_val"
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wl"), 7n], 0n]
          ],
          "rt_w1d_err_not_num_val"
        ],
        [
          sym("$x8"),
          [
            sym("oh0"),
            [sym("-"), sym("wh"), 2n],
            sym("od0"),
            [sym("-"), sym("wd"), 2n],
            sym("off"),
            [sym("sar"), sym("wo"), 3n],
            sym("slen"),
            [sym("sar"), sym("wl"), 3n],
            sym("hlen"),
            [sym("$x6"), sym("oh0"), 8n],
            sym("dlen"),
            [sym("$x6"), sym("od0"), 8n]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("<"), sym("off"), 0n],
              [sym("<"), sym("slen"), 0n],
              [sym(">"), sym("off"), sym("dlen")],
              [sym(">"), sym("slen"), [sym("-"), sym("dlen"), sym("off")]],
              [sym(">"), [sym("+"), sym("hlen"), sym("slen")], 536870912n]
            ],
            "rt_w1d_sha256_slice_bad_arg"
          ],
          [
            sym("$x8"),
            [sym("hp0"), [sym("hp-get")], sym("lim"), [sym("hl-get")], sym("nxt"), [sym("+"), sym("hp0"), 56n]],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              "rt_w1d_sha256_slice_slow",
              sym("hdr"),
              sym("data"),
              sym("off_v"),
              sym("slen_v")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
              [sym("$x3"), sym("op"), 0n, 14352n, 8n, 32n, 48n, 0n],
              [
                sym("tailcall"),
                "rt_w1d_sha256_from_mid_raw",
                [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]],
                sym("oh0"),
                [sym("+"), [sym("+"), sym("od0"), 16n], sym("off")],
                sym("slen"),
                0n,
                sym("hp0")
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Sharded MADV_DONTDUMP cache acquisition and rollback helpers for QUIC v1 packet protection SecretSlots.
 * Bundle layout in SecretSlot `h`: `aead_key(16/32) || iv(12) || hp_key(16/32)` (44 B suite 1, 76 B suites 2..3).
 */
// local
function xaAirRtW1dSslotQuicCache(): unknown {
  return [[
    sym("routine"),
    "rt_w1d_sslot_gcm_abort",
    [[sym("ep"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [sym("$x13"), sym("ep"), [sym("ret")]],
    [
      sym("let"),
      [[sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]],
      [sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
      [sym("store-rel"), sym("i64"), sym("e"), 0n, 0n],
      [sym("store-rel"), sym("i64"), sym("e"), 16n, 0n],
      [
        sym("$x9"),
        [sym("u"), [sym("-"), [sym("load"), sym("i64"), sym("e"), 32n], 1n]],
        [sym("store"), sym("i64"), sym("e"), 32n, sym("u")],
        [sym("$x13"), sym("u"), [sym("call-void"), "rt_w1d_sslot_ent_zero", sym("e")]]
      ],
      [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
    ]
  ], [sym("routine"), "rt_w1d_sslot_quic_acquire", [
    [sym("$x7"), sym("h"), sym("suite"), sym("fl")],
    [sym("rawbuf"), sym("ptr")],
    [sym("info"), sym("ptr")]
  ], sym("i64"), [sym("$x3"), sym("info"), 0n, 0n, 8n, 0n, 16n, 0n], [sym("$x14"), [sym("<="), sym("h"), 0n], -1n], [
    sym("let*"),
    [
      [
        sym("$x2"),
        sym("kl"),
        [sym("if"), [sym("=="), sym("suite"), 1n], 16n, 32n],
        sym("want"),
        [sym("+"), [sym("+"), sym("kl"), 12n], sym("kl")],
        sym("calg"),
        [sym("+"), 30n, sym("suite")],
        sym("idx"),
        [sym("and"), sym("h"), 4095n],
        sym("gen"),
        [sym("shr"), sym("h"), 12n]
      ],
      [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
      [
        sym("$x2"),
        sym("tbl"),
        [sym("load-acq"), sym("i64"), sym("hdr"), 8n],
        sym("hasc"),
        0n,
        sym("x64p"),
        0n
      ]
    ],
    [
      sym("impl"),
      [sym("x86-64"), [sym("progn"), [sym("$x10"), sym("hasc"), 1n, sym("x64p"), 1n]]],
      [sym("aarch64"), [sym("set!"), sym("hasc"), 1n]],
      [sym("portable"), [sym("set!"), sym("hasc"), 0n]]
    ],
    [sym("$x14"), [sym("or"), [sym("<="), sym("gen"), 0n], [sym("=="), sym("tbl"), 0n]], -1n],
    [
      sym("let"),
      [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7n]]]]],
      [
        sym("if"),
        [
          sym("and"),
          [sym("or"), [sym("=="), sym("suite"), 1n], [sym("=="), sym("suite"), 2n]],
          [sym("and"), [sym("!="), sym("hasc"), 0n], [sym("!="), [sym("and"), sym("fl"), 2n], 0n]]
        ],
        [
          sym("$x8"),
          [
            sym("c0"),
            [sym("load-acq"), sym("i64"), sym("hdr"), 32n],
            sym("ctbl"),
            [sym("$x12"), sym("c0"), sym("c0"), [sym("call"), "rt_w1d_sslot_gcm_table"]]
          ],
          [
            sym("$x12"),
            sym("ctbl"),
            [
              sym("$x9"),
              [sym("sh"), 0n, sym("st_p"), 1n, sym("k"), 0n],
              [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [
                  sym("portable"),
                  [
                    sym("$x9"),
                    [sym("b"), [sym("tc-load"), sym("base")]],
                    [
                      sym("set!"),
                      sym("sh"),
                      [sym("and"), [sym("+"), [sym("shr"), sym("b"), 14n], [sym("shr"), sym("b"), 18n]], 15n]
                    ]
                  ],
                  [
                    sym("$x15"),
                    [sym("!="), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0n], 0n],
                    sym("st_p"),
                    0n
                  ]
                ]
              ],
              [
                sym("$x9"),
                [sym("sbase"), [sym("+"), sym("ctbl"), [sym("shl"), sym("sh"), 15n]]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), 4n],
                  [
                    sym("let*"),
                    [
                      [
                        sym("ep"),
                        sym("i64"),
                        [
                          sym("+"),
                          sym("sbase"),
                          [sym("shl"), [sym("and"), [sym("+"), [sym("+"), sym("h"), sym("calg")], sym("k")], 15n], 11n]
                        ]
                      ],
                      [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]
                    ],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 0n], sym("h")],
                        [
                          sym("and"),
                          [sym("=="), [sym("load"), sym("i64"), sym("e"), 8n], sym("calg")],
                          [
                            sym("and"),
                            [sym("=="), [sym("load"), sym("i64"), sym("e"), 24n], sym("fl")],
                            [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 16n], 2n]
                          ]
                        ]
                      ],
                      [
                        sym("$x12"),
                        sym("st_p"),
                        [
                          sym("if"),
                          [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("gen")],
                          [sym("progn"), [sym("$x3"), sym("info"), 0n, sym("ep"), 8n, 2n], [sym("ret"), 1n]],
                          [sym("ret"), -1n]
                        ],
                        [
                          sym("progn"),
                          [sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), [sym("load"), sym("i64"), sym("e"), 0n], sym("h")],
                              [sym("and"), [sym("=="), [sym("load"), sym("i64"), sym("e"), 8n], sym("calg")], [sym("and"), [sym("=="), [sym("load"), sym("i64"), sym("e"), 24n], sym("fl")], [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 16n], 2n]]]
                            ],
                            [
                              sym("if"),
                              [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], sym("gen")],
                              [sym("progn"), [sym("store"), sym("i64"), sym("e"), 32n, [sym("+"), [sym("load"), sym("i64"), sym("e"), 32n], 1n]], [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")], [sym("$x3"), sym("info"), 0n, sym("ep"), 8n, 2n], [sym("ret"), 1n]],
                              [sym("progn"), [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")], [sym("ret"), -1n]]
                            ]
                          ],
                          [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
                        ]
                      ]
                    ]
                  ],
                  [sym("$x23"), sym("k"), 1n]
                ],
                [sym("$x14"), [sym("!="), [sym("call"), "rt_w1d_sslot_meta_len", sym("h")], sym("want")], -1n],
                [sym("call-void"), "rt_w1d_sslot_mark_shard", sym("sh")],
                [sym("set!"), sym("k"), 0n],
                [
                  sym("while"),
                  [sym("<"), sym("k"), 4n],
                  [
                    sym("let*"),
                    [
                      [
                        sym("ep"),
                        sym("i64"),
                        [
                          sym("+"),
                          sym("sbase"),
                          [sym("shl"), [sym("and"), [sym("+"), [sym("+"), sym("h"), sym("calg")], sym("k")], 15n], 11n]
                        ]
                      ],
                      [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]
                    ],
                    [
                      sym("$x11"),
                      [sym("=="), [sym("load-acq"), sym("i64"), sym("e"), 32n], 0n],
                      [sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
                      [
                        sym("$x13"),
                        [sym("load"), sym("i64"), sym("e"), 32n],
                        [
                          sym("$x9"),
                          [sym("got"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("rawbuf")]],
                          [
                            sym("if"),
                            [
                              sym("and"),
                              [sym("=="), sym("got"), sym("want")],
                              [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0n], sym("gen")]
                            ],
                            [
                              sym("progn"),
                              [sym("$x12"), [sym("load"), sym("i64"), sym("e"), 16n], [sym("call-void"), "rt_w1d_sslot_ent_zero", sym("e")]],
                              [sym("$x3"), sym("e"), 8n, sym("calg"), 24n, sym("fl"), 32n, 1n],
                              [sym("memcpy"), [sym("ptr+"), sym("e"), 40n], [sym("ptr+"), sym("rawbuf"), sym("kl")], 12n],
                              [sym("if"), [sym("or"), [sym("=="), sym("suite"), 2n], [sym("=="), sym("x64p"), 0n]], [sym("memcpy"), [sym("ptr+"), sym("e"), 1600n], [sym("ptr+"), sym("rawbuf"), [sym("+"), sym("kl"), 12n]], sym("kl")]],
                              [sym("store-rel"), sym("i64"), sym("e"), 16n, 1n],
                              [sym("store-rel"), sym("i64"), sym("e"), 0n, sym("h")],
                              [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")],
                              [sym("$x3"), sym("info"), 0n, sym("ep"), 8n, 1n, 16n, [sym("ptr->i64"), sym("rawbuf")]],
                              [sym("ret"), 1n]
                            ],
                            [
                              sym("progn"),
                              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96n],
                              [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")],
                              [sym("ret"), -1n]
                            ]
                          ]
                        ]
                      ],
                      [sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
                    ]
                  ],
                  [sym("$x23"), sym("k"), 1n]
                ]
              ]
            ]
          ]
        ]
      ],
      [
        sym("$x9"),
        [sym("bp"), [sym("call"), "rt_w1d_sslot_borrow", sym("h"), sym("want"), sym("rawbuf")]],
        [sym("$x14"), [sym("=="), sym("bp"), 0n], -1n],
        [sym("store"), sym("i64"), sym("info"), 16n, sym("bp")],
        [sym("ret"), 1n]
      ]
    ]
  ]]];
}

/** RFC 9001 Section 5 header protection (AES-128/256-ECB & ChaCha20), AEAD slow dispatch, and RFC 9000 App A.3 PN. */
// local
function xaAirRtW1dSslotQuicOps(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sslot_quic_decode_pn",
      [[sym("$x7"), sym("largest"), sym("trunc_pn"), sym("pn_len")]],
      sym("i64"),
      [
        sym("$x8"),
        [
          sym("exp_pn"),
          [sym("+"), sym("largest"), 1n],
          sym("pn_win"),
          [sym("shl"), 1n, [sym("shl"), sym("pn_len"), 3n]],
          sym("pn_hwin"),
          [sym("shr"), sym("pn_win"), 1n],
          sym("pn_mask"),
          [sym("-"), sym("pn_win"), 1n],
          sym("lim"),
          [sym("shl"), 1n, 62n],
          sym("cand"),
          [
            sym("or"),
            [sym("and"), sym("exp_pn"), [sym("xor"), sym("pn_mask"), -1n]],
            [sym("and"), sym("trunc_pn"), sym("pn_mask")]
          ]
        ],
        [
          sym("$x14"),
          [
            sym("and"),
            [sym("<="), sym("cand"), [sym("-"), sym("exp_pn"), sym("pn_hwin")]],
            [sym("<"), sym("cand"), [sym("-"), sym("lim"), sym("pn_win")]]
          ],
          [sym("+"), sym("cand"), sym("pn_win")]
        ],
        [
          sym("$x14"),
          [
            sym("and"),
            [sym(">"), sym("cand"), [sym("+"), sym("exp_pn"), sym("pn_hwin")]],
            [sym(">="), sym("cand"), sym("pn_win")]
          ],
          [sym("-"), sym("cand"), sym("pn_win")]
        ],
        [sym("ret"), sym("cand")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_quic_hp",
      [
        [
          sym("$x7"),
          sym("suite"),
          sym("fl"),
          sym("hpp"),
          sym("cep"),
          sym("cmode"),
          sym("samplep"),
          sym("maskp")
        ]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("suite"), 1n], [sym("=="), sym("suite"), 2n]],
        [
          sym("$x9"),
          [sym("c5"), 0n],
          [
            sym("impl"),
            [sym("x86-64"), [sym("set!"), sym("c5"), 1n]],
            [sym("aarch64"), [sym("set!"), sym("c5"), 1n]],
            [sym("portable"), [sym("set!"), sym("c5"), 0n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("!="), [sym("and"), sym("fl"), 2n], 0n],
              [sym("!="), sym("c5"), 0n],
              [sym("!="), sym("cep"), 0n]
            ],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
              [
                sym("$x3"),
                sym("ctx"),
                0n,
                sym("hpp"),
                8n,
                sym("samplep"),
                16n,
                sym("maskp"),
                24n,
                [sym("+"), sym("cep"), 1536n],
                32n,
                sym("cmode")
              ],
              [
                sym("if"),
                [sym("=="), sym("suite"), 1n],
                [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
              ],
              [sym("ret")]
            ]
          ],
          [
            sym("$x9"),
            [
              sym("kp_use"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("cep"), 0n], [sym("=="), sym("cmode"), 2n]],
                [sym("+"), sym("cep"), 1600n],
                sym("hpp")
              ]
            ],
            [
              sym("$x12"),
              [sym("and"), sym("fl"), 2n],
              [
                sym("let"),
                [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
                [sym("$x3"), sym("ctx"), 0n, sym("kp_use"), 8n, sym("samplep"), 16n, sym("maskp"), 24n, 0n, 32n, 0n],
                [
                  sym("if"),
                  [sym("=="), sym("suite"), 1n],
                  [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                  [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                ]
              ],
              [
                sym("progn"),
                [
                  sym("call-void"),
                  "rt_w1d_aes_ecb_enc_sw_run",
                  sym("kp_use"),
                  [sym("if"), [sym("=="), sym("suite"), 1n], 10n, 14n],
                  sym("samplep"),
                  sym("maskp")
                ],
                [sym("call-void"), "rt_w1d_aes_scrub_stack"]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("ctr"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("samplep")], 0n]]
          ],
          [sym("blk"), sym("ptr"), [sym("alloca"), 64n]]
        ],
        [
          sym("call-void"),
          "rt_w1d_chacha20_block_hw",
          sym("hpp"),
          [sym("+"), sym("samplep"), 4n],
          sym("ctr"),
          [sym("ptr->i64"), sym("blk")],
          sym("fl")
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("maskp")],
          0n,
          [sym("load"), sym("i64"), sym("blk"), 0n]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 64n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_quic_aead",
      [
        [
          sym("$x7"),
          sym("suite"),
          sym("fl"),
          sym("kp"),
          sym("cep"),
          sym("cmode"),
          sym("np"),
          sym("ap"),
          sym("alen"),
          sym("ip"),
          sym("plen"),
          sym("op"),
          sym("tagp"),
          sym("isdec")
        ]
      ],
      sym("i64"),
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("suite"), 1n], [sym("=="), sym("suite"), 2n]],
        [
          sym("let"),
          [[sym("ctx"), sym("ptr"), [sym("alloca"), 112n]]],
          [
            sym("$x3"),
            sym("ctx"),
            0n,
            sym("kp"),
            8n,
            sym("np"),
            16n,
            sym("ap"),
            24n,
            sym("alen"),
            32n,
            sym("ip"),
            40n,
            sym("plen"),
            48n,
            sym("op"),
            56n,
            sym("tagp"),
            64n,
            sym("isdec"),
            72n,
            sym("fl"),
            80n,
            12n,
            88n,
            sym("cep"),
            96n,
            sym("cmode"),
            104n,
            0n
          ],
          [
            sym("$x12"),
            [sym("and"), sym("fl"), 2n],
            [
              sym("if"),
              [sym("=="), sym("suite"), 1n],
              [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]],
              [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]]]
            ],
            [
              sym("ret"),
              [sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), [sym("if"), [sym("=="), sym("suite"), 1n], 10n, 14n]]
            ]
          ]
        ]
      ],
      [
        sym("$x12"),
        [sym("and"), sym("fl"), 68n],
        [
          sym("let"),
          [[sym("ctx"), sym("ptr"), [sym("alloca"), 88n]]],
          [sym("call-void"), "rt_w1d_cc_ctx_init", sym("ctx"), sym("kp"), sym("np"), sym("ap"), sym("alen")],
          [
            sym("ret"),
            [sym("call"), "rt_w1d_cc_aead_hw", sym("ctx"), sym("ip"), sym("plen"), sym("op"), sym("isdec")]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("otk"), sym("ptr"), [sym("alloca"), 64n]], [sym("ok"), sym("i64"), 0n]],
        [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0n, sym("otk")],
        [
          sym("$x13"),
          sym("isdec"),
          [
            sym("progn"),
            [
              sym("if"),
              [sym(">"), sym("plen"), 0n],
              [
                sym("call-void"),
                "rt_w1d_chacha20_xor_sw",
                sym("kp"),
                sym("np"),
                1n,
                sym("ip"),
                sym("plen"),
                sym("op")
              ]
            ],
            [
              sym("call-void"),
              "rt_w1d_poly1305_aead",
              sym("otk"),
              sym("ap"),
              sym("alen"),
              sym("op"),
              sym("plen"),
              sym("tagp")
            ],
            [sym("set!"), sym("ok"), 1n]
          ],
          [
            sym("let"),
            [[sym("tag"), sym("ptr"), [sym("alloca"), 16n]]],
            [
              sym("call-void"),
              "rt_w1d_poly1305_aead",
              sym("otk"),
              sym("ap"),
              sym("alen"),
              sym("ip"),
              sym("plen"),
              [sym("ptr->i64"), sym("tag")]
            ],
            [
              sym("$x11"),
              [sym("=="), [sym("call"), "rt_w1d_aead_tag_eq", [sym("ptr->i64"), sym("tag")], sym("tagp")], 1n],
              [
                sym("if"),
                [sym(">"), sym("plen"), 0n],
                [
                  sym("call-void"),
                  "rt_w1d_chacha20_xor_sw",
                  sym("kp"),
                  sym("np"),
                  1n,
                  sym("ip"),
                  sym("plen"),
                  sym("op")
                ]
              ],
              [sym("set!"), sym("ok"), 1n]
            ],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tag"), 16n]
          ]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64n],
        [sym("ret"), sym("ok")]
      ]
    ]
  ];
}

/** Raw-pointer QUIC v1 packet seal executor (`rt_w1d_sslot_quic_seal_exec`). */
// local
function xaAirRtW1dSslotQuicSealExec(): unknown {
  return [[sym("routine"), "rt_w1d_sslot_quic_seal_exec", [
    [
      sym("$x7"),
      sym("suite"),
      sym("h"),
      sym("pn"),
      sym("pn_off"),
      sym("pn_len"),
      sym("ip"),
      sym("pt_len"),
      sym("op")
    ]
  ], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard"), sym("noinline")], [sym("let*"), [
    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
    [sym("rawbuf"), sym("ptr"), [sym("alloca"), 96n]],
    [sym("info"), sym("ptr"), [sym("alloca"), 24n]],
    [
      sym("acq"),
      sym("i64"),
      [
        sym("call"),
        "rt_w1d_sslot_quic_acquire",
        sym("h"),
        sym("suite"),
        sym("fl"),
        sym("rawbuf"),
        sym("info")
      ]
    ]
  ], [sym("$x14"), [sym("<"), sym("acq"), 0n], -1n], [
    sym("let*"),
    [
      [
        sym("$x2"),
        sym("cep"),
        [sym("load"), sym("i64"), sym("info"), 0n],
        sym("cmode"),
        [sym("load"), sym("i64"), sym("info"), 8n],
        sym("basep"),
        [sym("load"), sym("i64"), sym("info"), 16n],
        sym("kl"),
        [sym("if"), [sym("=="), sym("suite"), 1n], 16n, 32n],
        sym("kp"),
        [sym("if"), [sym("=="), sym("cmode"), 2n], 0n, sym("basep")],
        sym("ivp"),
        [
          sym("if"),
          [sym("=="), sym("cmode"), 2n],
          [sym("+"), sym("cep"), 40n],
          [sym("+"), sym("basep"), sym("kl")]
        ],
        sym("hpp"),
        [
          sym("if"),
          [sym("=="), sym("cmode"), 2n],
          [sym("+"), sym("cep"), 1600n],
          [sym("+"), sym("basep"), [sym("+"), sym("kl"), 12n]]
        ],
        sym("hdr_len"),
        [sym("+"), sym("pn_off"), sym("pn_len")]
      ],
      [sym("optr"), sym("ptr"), [sym("i64->ptr"), sym("op")]],
      [sym("iv"), sym("ptr"), [sym("i64->ptr"), sym("ivp")]],
      [
        sym("b0"),
        sym("i64"),
        [sym("or"), [sym("and"), [sym("$x5"), sym("optr"), 0n], 252n], [sym("-"), sym("pn_len"), 1n]]
      ],
      [sym("nonce"), sym("ptr"), [sym("alloca"), 16n]],
      [sym("mask"), sym("ptr"), [sym("alloca"), 16n]],
      [sym("$x2"), sym("ok"), 0n, sym("mc"), 0n]
    ],
    [sym("$x4"), sym("optr"), 0n, sym("b0")],
    [
      sym("if"),
      [sym("=="), sym("pn_len"), 4n],
      [
        sym("store"),
        sym("i32"),
        [sym("i64->ptr"), [sym("+"), sym("op"), sym("pn_off")]],
        0n,
        [sym("bswap32"), [sym("trunc"), sym("i32"), sym("pn")]]
      ],
      [
        sym("$x9"),
        [sym("j"), 0n],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("pn_len")],
          [
            sym("$x4"),
            [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pn_off"), sym("j")]]],
            0n,
            [
              sym("and"),
              [sym("shr"), sym("pn"), [sym("shl"), [sym("-"), [sym("-"), sym("pn_len"), 1n], sym("j")], 3n]],
              255n
            ]
          ],
          [sym("$x23"), sym("j"), 1n]
        ]
      ]
    ],
    [sym("store"), sym("i32"), sym("nonce"), 0n, [sym("load"), sym("i32"), sym("iv"), 0n]],
    [
      sym("store"),
      sym("i32"),
      sym("nonce"),
      4n,
      [
        sym("trunc"),
        sym("i32"),
        [
          sym("xor"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 4n]],
          [
            sym("zext"),
            sym("i64"),
            [sym("bswap32"), [sym("trunc"), sym("i32"), [sym("shr"), sym("pn"), 32n]]]
          ]
        ]
      ]
    ],
    [
      sym("store"),
      sym("i32"),
      sym("nonce"),
      8n,
      [
        sym("trunc"),
        sym("i32"),
        [
          sym("xor"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 8n]],
          [sym("zext"), sym("i64"), [sym("bswap32"), [sym("trunc"), sym("i32"), sym("pn")]]]
        ]
      ]
    ],
    [
      sym("if"),
      [
        sym("and"),
        [sym("or"), [sym("=="), sym("suite"), 1n], [sym("=="), sym("suite"), 2n]],
        [sym("!="), [sym("and"), sym("fl"), 2n], 0n]
      ],
      [
        sym("let"),
        [[sym("ctx"), sym("ptr"), [sym("alloca"), 112n]]],
        [
          sym("$x3"),
          sym("ctx"),
          0n,
          sym("kp"),
          8n,
          [sym("ptr->i64"), sym("nonce")],
          16n,
          sym("op"),
          24n,
          sym("hdr_len"),
          32n,
          sym("ip"),
          40n,
          sym("pt_len"),
          48n,
          [sym("+"), sym("op"), sym("hdr_len")],
          56n,
          [sym("+"), sym("op"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
          64n,
          0n,
          72n,
          sym("fl"),
          80n,
          12n,
          88n,
          sym("cep"),
          96n,
          sym("cmode"),
          104n,
          0n
        ],
        [
          sym("set!"),
          sym("ok"),
          [sym("call"), "rt_w1d_aes_gcm_hw_cached", sym("ctx"), sym("suite"), sym("cmode"), sym("pt_len")]
        ]
      ],
      [
        sym("set!"),
        sym("ok"),
        [
          sym("call"),
          "rt_w1d_sslot_quic_aead",
          sym("suite"),
          sym("fl"),
          sym("kp"),
          sym("cep"),
          sym("cmode"),
          [sym("ptr->i64"), sym("nonce")],
          sym("op"),
          sym("hdr_len"),
          sym("ip"),
          sym("pt_len"),
          [sym("+"), sym("op"), sym("hdr_len")],
          [sym("+"), sym("op"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
          0n
        ]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ok"), 1n],
      [
        sym("$x9"),
        [sym("b0_mask"), [sym("-"), 31n, [sym("and"), [sym("shr"), sym("b0"), 3n], 16n]], sym("c5"), 0n],
        [
          sym("impl"),
          [sym("x86-64"), [sym("set!"), sym("c5"), 1n]],
          [sym("aarch64"), [sym("set!"), sym("c5"), 1n]],
          [sym("portable"), [sym("set!"), sym("c5"), 0n]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("or"), [sym("=="), sym("suite"), 1n], [sym("=="), sym("suite"), 2n]],
            [
              sym("and"),
              [sym("!="), [sym("and"), sym("fl"), 2n], 0n],
              [sym("and"), [sym("!="), sym("c5"), 0n], [sym("!="), sym("cep"), 0n]]
            ]
          ],
          [
            sym("let"),
            [[sym("ectx"), sym("ptr"), [sym("alloca"), 40n]]],
            [
              sym("$x3"),
              sym("ectx"),
              0n,
              sym("hpp"),
              8n,
              [sym("+"), sym("op"), [sym("+"), sym("pn_off"), 4n]],
              16n,
              [sym("ptr->i64"), sym("mask")],
              24n,
              [sym("+"), sym("cep"), 1536n],
              32n,
              sym("cmode")
            ],
            [
              sym("if"),
              [sym("=="), sym("suite"), 1n],
              [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ectx")]],
              [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ectx")]]
            ]
          ],
          [
            sym("call-void"),
            "rt_w1d_sslot_quic_hp",
            sym("suite"),
            sym("fl"),
            sym("hpp"),
            sym("cep"),
            sym("cmode"),
            [sym("+"), sym("op"), [sym("+"), sym("pn_off"), 4n]],
            [sym("ptr->i64"), sym("mask")]
          ]
        ],
        [
          sym("$x4"),
          sym("optr"),
          0n,
          [sym("xor"), sym("b0"), [sym("and"), [sym("$x5"), sym("mask"), 0n], sym("b0_mask")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("pn_len"), 4n],
          [
            sym("let"),
            [[sym("pptr"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("op"), sym("pn_off")]]]],
            [
              sym("store"),
              sym("i32"),
              sym("pptr"),
              0n,
              [
                sym("trunc"),
                sym("i32"),
                [
                  sym("xor"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("pptr"), 0n]],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("mask"), 1n]]
                ]
              ]
            ]
          ],
          [
            sym("$x9"),
            [sym("j"), 0n],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("pn_len")],
              [
                sym("let*"),
                [
                  [
                    sym("pptr"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pn_off"), sym("j")]]]
                  ],
                  [sym("cur"), sym("i64"), [sym("$x5"), sym("pptr"), 0n]]
                ],
                [
                  sym("$x4"),
                  sym("pptr"),
                  0n,
                  [sym("xor"), sym("cur"), [sym("$x5"), sym("mask"), [sym("+"), 1n, sym("j")]]]
                ]
              ],
              [sym("$x23"), sym("j"), 1n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("impl"),
      [sym("wasm32"), [sym("progn")]],
      [
        sym("portable"),
        [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0n]]
      ]
    ],
    [
      sym("if"),
      [
        sym("and"),
        [sym("!="), sym("cep"), 0n],
        [sym("or"), [sym("!="), sym("cmode"), 2n], [sym("!="), sym("mc"), 0n]]
      ],
      [
        sym("if"),
        [sym("and"), [sym("=="), sym("cmode"), 1n], [sym("!="), sym("ok"), 1n]],
        [sym("call-void"), "rt_w1d_sslot_gcm_abort", sym("cep")],
        [sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("basep"), [sym("ptr->i64"), sym("rawbuf")]],
      [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96n]
    ],
    [sym("store-rel"), sym("i64"), sym("nonce"), 0n, 0n],
    [sym("store-rel"), sym("i64"), sym("nonce"), 8n, 0n],
    [sym("store-rel"), sym("i64"), sym("mask"), 0n, 0n],
    [sym("store-rel"), sym("i64"), sym("mask"), 8n, 0n],
    [sym("ret"), sym("ok")]
  ]]]];
}

/** Zero-allocation QUIC v1 packet seal builtin entrypoints (`secret-slot-quic-1rtt-seal-into`). */
// local
function xaAirRtW1dSslotQuicSealInto(): unknown {
  return [[
    sym("routine"),
    "rt_w1d_sslot_quic_seal_into",
    [
      [sym("affine"), sym("i64")],
      [sym("pkt"), sym("val")],
      [sym("suitev"), sym("val")],
      [sym("hv"), sym("val")],
      [sym("pnv"), sym("val")],
      [sym("pnoffv"), sym("val")],
      [sym("pnlenv"), sym("val")],
      [sym("pt"), sym("val")],
      [sym("ptlenv"), sym("val")]
    ],
    sym("->"),
    [sym("val")],
    [
      sym("$x9"),
      [
        sym("dw"),
        [sym("val->i64"), sym("pkt")],
        sym("sw"),
        [sym("val->i64"), sym("pt")],
        sym("ws"),
        [sym("val->i64"), sym("suitev")],
        sym("wh"),
        [sym("val->i64"), sym("hv")],
        sym("wo"),
        [sym("val->i64"), sym("pnoffv")],
        sym("wl"),
        [sym("val->i64"), sym("pnlenv")],
        sym("wpl"),
        [sym("val->i64"), sym("ptlenv")]
      ],
      [sym("$x16"), [sym("!="), [sym("and"), sym("dw"), 7n], 5n], "rt_w1d_err_not_u8v_val", sym("dw")],
      [
        sym("$x16"),
        [sym("!="), [sym("and"), [sym("$x6"), sym("dw"), -5n], 248n], 248n],
        "rt_w1d_err_not_u8v_val",
        sym("dw")
      ],
      [sym("$x16"), [sym("!="), [sym("and"), sym("sw"), 7n], 5n], "rt_w1d_err_not_u8v_val", sym("sw")],
      [
        sym("$x16"),
        [sym("!="), [sym("and"), [sym("$x6"), sym("sw"), -5n], 248n], 248n],
        "rt_w1d_err_not_u8v_val",
        sym("sw")
      ],
      [
        sym("$x11"),
        [
          sym("!="),
          [
            sym("and"),
            [
              sym("or"),
              [sym("or"), sym("ws"), sym("wh")],
              [sym("or"), [sym("or"), sym("wo"), sym("wl")], sym("wpl")]
            ],
            7n
          ],
          0n
        ],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [null]]
      ],
      [
        sym("$x8"),
        [
          sym("pn"),
          [sym("call"), "rt_w1d_val_to_i64", sym("pnv")],
          sym("suite"),
          [sym("sar"), sym("ws"), 3n],
          sym("h"),
          [sym("sar"), sym("wh"), 3n],
          sym("pn_off"),
          [sym("sar"), sym("wo"), 3n],
          sym("pn_len"),
          [sym("sar"), sym("wl"), 3n],
          sym("pt_len"),
          [sym("sar"), sym("wpl"), 3n],
          sym("dlen"),
          [sym("$x6"), sym("dw"), 3n],
          sym("srclen"),
          [sym("$x6"), sym("sw"), 3n],
          sym("same"),
          [sym("if"), [sym("=="), sym("dw"), sym("sw")], 1n, 0n],
          sym("u32lim"),
          [sym("shl"), 1n, 32n]
        ],
        [
          sym("$x11"),
          [
            sym("or"),
            [sym("<"), sym("suite"), 1n],
            [sym(">"), sym("suite"), 3n],
            [sym("<"), sym("pn"), 0n],
            [sym(">="), sym("pn"), [sym("shl"), 1n, 62n]]
          ],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
          [sym("ret"), [null]]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("<"), sym("pn_off"), 1n],
            [sym("<"), sym("pn_len"), 1n],
            [sym(">"), sym("pn_len"), 4n],
            [sym("<"), sym("pt_len"), 0n],
            [sym("<"), [sym("+"), sym("pn_len"), sym("pt_len")], 4n]
          ],
          "rt_prim_oob_val"
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym(">="), sym("pt_len"), sym("u32lim")],
            [sym(">"), sym("pn_off"), [sym("-"), sym("dlen"), sym("pn_len")]]
          ],
          [
            sym("if"),
            [sym(">="), sym("pt_len"), sym("u32lim")],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
              [sym("ret"), [null]]
            ],
            [sym("tailcall"), "rt_prim_oob_val"]
          ]
        ],
        [
          sym("$x9"),
          [sym("hdr_len"), [sym("+"), sym("pn_off"), sym("pn_len")]],
          [
            sym("$x11"),
            [sym(">="), sym("hdr_len"), sym("u32lim")],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
            [sym("ret"), [null]]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("<"), [sym("-"), sym("dlen"), sym("hdr_len")], 16n],
              [sym(">"), sym("pt_len"), [sym("-"), [sym("-"), sym("dlen"), sym("hdr_len")], 16n]]
            ],
            "rt_prim_oob_val"
          ],
          [
            sym("$x13"),
            sym("same"),
            [sym("$x16"), [sym(">"), sym("pt_len"), sym("srclen")], "rt_prim_oob_val"],
            [
              sym("$x16"),
              [sym(">"), sym("pt_len"), [sym("-"), sym("srclen"), sym("hdr_len")]],
              "rt_prim_oob_val"
            ]
          ],
          [
            sym("$x9"),
            [
              sym("sb"),
              [sym("tc-load"), sym("sandbox")],
              sym("reuse"),
              0n,
              sym("obj"),
              0n,
              sym("dobj"),
              [sym("-"), [sym("val->i64"), sym("pkt")], 5n]
            ],
            [
              sym("$x15"),
              [
                sym("and"),
                [sym("!="), sym("affine"), 0n],
                [sym("!="), sym("sb"), 2n],
                [
                  sym("or"),
                  [
                    sym("and"),
                    [sym("=="), [sym("tc-load"), sym("arena-base")], 0n],
                    [
                      sym("and"),
                      [sym("u>="), sym("dobj"), [sym("tc-load"), sym("nursery-start")]],
                      [sym("u<"), sym("dobj"), [sym("tc-load"), sym("nursery-end")]]
                    ]
                  ],
                  [sym("=="), [sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1n]
                ]
              ],
              sym("reuse"),
              1n
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [
                  sym("+"),
                  [sym("+"), 2n, [sym("shr"), [sym("+"), sym("hdr_len"), sym("pt_len")], 4n]],
                  [sym("$x13"), sym("reuse"), [sym("shr"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n], 6n], 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("reuse"), 1n],
              [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("pkt")], 5n]],
              [
                sym("$x9"),
                [sym("total"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n]],
                [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                [
                  sym("$x9"),
                  [sym("dsrc"), [sym("-"), [sym("val->i64"), sym("pkt")], 5n]],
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
                    [sym("and"), [sym("$x6"), sym("dsrc"), 0n], -5n]
                  ]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5n]]],
                [
                  sym("$x2"),
                  sym("ip"),
                  [
                    sym("+"),
                    [sym("+"), [sym("val->i64"), sym("pt")], 11n],
                    [sym("if"), [sym("=="), sym("same"), 1n], sym("hdr_len"), 0n]
                  ],
                  sym("op"),
                  [sym("+"), [sym("val->i64"), sym("res")], 11n],
                  sym("rc"),
                  [
                    sym("call"),
                    "rt_w1d_sslot_quic_seal_exec",
                    sym("suite"),
                    sym("h"),
                    sym("pn"),
                    sym("pn_off"),
                    sym("pn_len"),
                    sym("ip"),
                    sym("pt_len"),
                    sym("op")
                  ]
                ]
              ],
              [
                sym("$x11"),
                [sym("!="), sym("rc"), 1n],
                [
                  sym("$x13"),
                  sym("rc"),
                  [
                    sym("call-void"),
                    "rt_w1d_sslot_zero_bytes",
                    [sym("i64->ptr"), sym("op")],
                    [sym("+"), sym("hdr_len"), [sym("+"), sym("pt_len"), 16n]]
                  ]
                ],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ]
    ]
  ], [
    sym("routine"),
    "rt_b_secret_slot_quic_1rtt_seal_into",
    [
      [sym("pkt"), sym("val")],
      [sym("suite"), sym("val")],
      [sym("h"), sym("val")],
      [sym("pn"), sym("val")],
      [sym("pnoff"), sym("val")],
      [sym("pnlen"), sym("val")],
      [sym("pt"), sym("val")],
      [sym("ptlen"), sym("val")]
    ],
    sym("val"),
    [
      sym("tailcall"),
      "rt_w1d_sslot_quic_seal_into",
      0n,
      sym("pkt"),
      sym("suite"),
      sym("h"),
      sym("pn"),
      sym("pnoff"),
      sym("pnlen"),
      sym("pt"),
      sym("ptlen")
    ]
  ], [
    sym("routine"),
    "rt_fbip_secret_slot_quic_1rtt_seal_into",
    [
      [sym("pkt"), sym("val")],
      [sym("suite"), sym("val")],
      [sym("h"), sym("val")],
      [sym("pn"), sym("val")],
      [sym("pnoff"), sym("val")],
      [sym("pnlen"), sym("val")],
      [sym("pt"), sym("val")],
      [sym("ptlen"), sym("val")]
    ],
    sym("val"),
    [
      sym("tailcall"),
      "rt_w1d_sslot_quic_seal_into",
      1n,
      sym("pkt"),
      sym("suite"),
      sym("h"),
      sym("pn"),
      sym("pnoff"),
      sym("pnlen"),
      sym("pt"),
      sym("ptlen")
    ]
  ]];
}

/** Raw-pointer QUIC v1 packet open executor (`rt_w1d_sslot_quic_open_exec`). */
// local
function xaAirRtW1dSslotQuicOpenExec(): unknown {
  return [[sym("routine"), "rt_w1d_sslot_quic_open_exec", [
    [
      sym("$x7"),
      sym("suite"),
      sym("h"),
      sym("largest"),
      sym("pn_off"),
      sym("sp"),
      sym("op"),
      sym("pkt_len")
    ]
  ], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard"), sym("noinline")], [sym("let*"), [
    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
    [sym("rawbuf"), sym("ptr"), [sym("alloca"), 96n]],
    [sym("info"), sym("ptr"), [sym("alloca"), 24n]],
    [
      sym("acq"),
      sym("i64"),
      [
        sym("call"),
        "rt_w1d_sslot_quic_acquire",
        sym("h"),
        sym("suite"),
        sym("fl"),
        sym("rawbuf"),
        sym("info")
      ]
    ]
  ], [sym("$x14"), [sym("<"), sym("acq"), 0n], -1n], [
    sym("let*"),
    [
      [
        sym("$x2"),
        sym("cep"),
        [sym("load"), sym("i64"), sym("info"), 0n],
        sym("cmode"),
        [sym("load"), sym("i64"), sym("info"), 8n],
        sym("basep"),
        [sym("load"), sym("i64"), sym("info"), 16n],
        sym("kl"),
        [sym("if"), [sym("=="), sym("suite"), 1n], 16n, 32n],
        sym("kp"),
        [sym("if"), [sym("=="), sym("cmode"), 2n], 0n, sym("basep")],
        sym("ivp"),
        [
          sym("if"),
          [sym("=="), sym("cmode"), 2n],
          [sym("+"), sym("cep"), 40n],
          [sym("+"), sym("basep"), sym("kl")]
        ],
        sym("hpp"),
        [
          sym("if"),
          [sym("=="), sym("cmode"), 2n],
          [sym("+"), sym("cep"), 1600n],
          [sym("+"), sym("basep"), [sym("+"), sym("kl"), 12n]]
        ]
      ],
      [sym("nonce"), sym("ptr"), [sym("alloca"), 16n]],
      [sym("mask"), sym("ptr"), [sym("alloca"), 16n]],
      [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
      [sym("optr"), sym("ptr"), [sym("i64->ptr"), sym("op")]],
      [sym("iv"), sym("ptr"), [sym("i64->ptr"), sym("ivp")]],
      [sym("c5"), sym("i64"), 0n]
    ],
    [
      sym("impl"),
      [sym("x86-64"), [sym("set!"), sym("c5"), 1n]],
      [sym("aarch64"), [sym("set!"), sym("c5"), 1n]],
      [sym("portable"), [sym("set!"), sym("c5"), 0n]]
    ],
    [
      sym("if"),
      [
        sym("and"),
        [sym("or"), [sym("=="), sym("suite"), 1n], [sym("=="), sym("suite"), 2n]],
        [
          sym("and"),
          [sym("!="), [sym("and"), sym("fl"), 2n], 0n],
          [sym("and"), [sym("!="), sym("c5"), 0n], [sym("!="), sym("cep"), 0n]]
        ]
      ],
      [
        sym("let"),
        [[sym("ectx"), sym("ptr"), [sym("alloca"), 40n]]],
        [
          sym("$x3"),
          sym("ectx"),
          0n,
          sym("hpp"),
          8n,
          [sym("+"), sym("sp"), [sym("+"), sym("pn_off"), 4n]],
          16n,
          [sym("ptr->i64"), sym("mask")],
          24n,
          [sym("+"), sym("cep"), 1536n],
          32n,
          sym("cmode")
        ],
        [
          sym("if"),
          [sym("=="), sym("suite"), 1n],
          [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ectx")]],
          [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ectx")]]
        ]
      ],
      [
        sym("call-void"),
        "rt_w1d_sslot_quic_hp",
        sym("suite"),
        sym("fl"),
        sym("hpp"),
        sym("cep"),
        sym("cmode"),
        [sym("+"), sym("sp"), [sym("+"), sym("pn_off"), 4n]],
        [sym("ptr->i64"), sym("mask")]
      ]
    ],
    [
      sym("$x8"),
      [
        sym("prot_b0"),
        [sym("$x5"), sym("sptr"), 0n],
        sym("b0_mask"),
        [sym("-"), 31n, [sym("and"), [sym("shr"), sym("prot_b0"), 3n], 16n]],
        sym("b0"),
        [sym("xor"), sym("prot_b0"), [sym("and"), [sym("$x5"), sym("mask"), 0n], sym("b0_mask")]],
        sym("pn_len"),
        [sym("+"), [sym("and"), sym("b0"), 3n], 1n],
        sym("hdr_len"),
        [sym("+"), sym("pn_off"), sym("pn_len")],
        sym("pt_len"),
        [sym("-"), [sym("-"), sym("pkt_len"), sym("hdr_len")], 16n],
        sym("trunc_pn"),
        0n
      ],
      [
        sym("if"),
        [sym("and"), [sym("!="), sym("op"), sym("sp")], [sym(">"), sym("pn_off"), 1n]],
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), sym("op"), 1n]],
          [sym("i64->ptr"), [sym("+"), sym("sp"), 1n]],
          [sym("-"), sym("pn_off"), 1n]
        ]
      ],
      [sym("$x4"), sym("optr"), 0n, sym("b0")],
      [
        sym("if"),
        [sym("=="), sym("pn_len"), 4n],
        [
          sym("let"),
          [
            [
              sym("pnb32"),
              sym("i32"),
              [
                sym("trunc"),
                sym("i32"),
                [
                  sym("xor"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sp"), sym("pn_off")]], 0n]
                  ],
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("mask"), 1n]]
                ]
              ]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), [sym("+"), sym("op"), sym("pn_off")]],
            0n,
            sym("pnb32")
          ],
          [sym("set!"), sym("trunc_pn"), [sym("zext"), sym("i64"), [sym("bswap32"), sym("pnb32")]]]
        ],
        [
          sym("$x9"),
          [sym("j"), 0n],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("pn_len")],
            [
              sym("$x9"),
              [
                sym("pnb"),
                [
                  sym("xor"),
                  [sym("$x5"), [sym("i64->ptr"), [sym("+"), sym("sp"), [sym("+"), sym("pn_off"), sym("j")]]], 0n],
                  [sym("$x5"), sym("mask"), [sym("+"), 1n, sym("j")]]
                ]
              ],
              [sym("set!"), sym("trunc_pn"), [sym("or"), [sym("shl"), sym("trunc_pn"), 8n], sym("pnb")]],
              [
                sym("$x4"),
                [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("pn_off"), sym("j")]]],
                0n,
                sym("pnb")
              ]
            ],
            [sym("$x23"), sym("j"), 1n]
          ]
        ]
      ],
      [
        sym("$x8"),
        [
          sym("full_pn"),
          [sym("call"), "rt_w1d_sslot_quic_decode_pn", sym("largest"), sym("trunc_pn"), sym("pn_len")],
          sym("ok"),
          0n,
          sym("aead_ran"),
          0n,
          sym("mc"),
          0n
        ],
        [
          sym("$x11"),
          [sym("and"), [sym(">="), sym("full_pn"), 0n], [sym("<"), sym("full_pn"), [sym("shl"), 1n, 62n]]],
          [sym("store"), sym("i32"), sym("nonce"), 0n, [sym("load"), sym("i32"), sym("iv"), 0n]],
          [
            sym("store"),
            sym("i32"),
            sym("nonce"),
            4n,
            [
              sym("trunc"),
              sym("i32"),
              [
                sym("xor"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 4n]],
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("bswap32"), [sym("trunc"), sym("i32"), [sym("shr"), sym("full_pn"), 32n]]]
                ]
              ]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("nonce"),
            8n,
            [
              sym("trunc"),
              sym("i32"),
              [
                sym("xor"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("iv"), 8n]],
                [sym("zext"), sym("i64"), [sym("bswap32"), [sym("trunc"), sym("i32"), sym("full_pn")]]]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("or"), [sym("=="), sym("suite"), 1n], [sym("=="), sym("suite"), 2n]],
              [sym("!="), [sym("and"), sym("fl"), 2n], 0n]
            ],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 112n]]],
              [
                sym("$x3"),
                sym("ctx"),
                0n,
                sym("kp"),
                8n,
                [sym("ptr->i64"), sym("nonce")],
                16n,
                sym("op"),
                24n,
                sym("hdr_len"),
                32n,
                [sym("+"), sym("sp"), sym("hdr_len")],
                40n,
                sym("pt_len"),
                48n,
                [sym("+"), sym("op"), sym("hdr_len")],
                56n,
                [sym("+"), sym("sp"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
                64n,
                1n,
                72n,
                sym("fl"),
                80n,
                12n,
                88n,
                sym("cep"),
                96n,
                sym("cmode"),
                104n,
                0n
              ],
              [
                sym("set!"),
                sym("ok"),
                [sym("call"), "rt_w1d_aes_gcm_hw_cached", sym("ctx"), sym("suite"), sym("cmode"), sym("pt_len")]
              ]
            ],
            [
              sym("set!"),
              sym("ok"),
              [
                sym("call"),
                "rt_w1d_sslot_quic_aead",
                sym("suite"),
                sym("fl"),
                sym("kp"),
                sym("cep"),
                sym("cmode"),
                [sym("ptr->i64"), sym("nonce")],
                sym("op"),
                sym("hdr_len"),
                [sym("+"), sym("sp"), sym("hdr_len")],
                sym("pt_len"),
                [sym("+"), sym("op"), sym("hdr_len")],
                [sym("+"), sym("sp"), [sym("+"), sym("hdr_len"), sym("pt_len")]],
                1n
              ]
            ]
          ],
          [sym("set!"), sym("aead_ran"), 1n]
        ],
        [
          sym("impl"),
          [sym("wasm32"), [sym("progn")]],
          [
            sym("portable"),
            [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0n]]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("cep"), 0n],
            [sym("or"), [sym("!="), sym("cmode"), 2n], [sym("!="), sym("mc"), 0n]]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("cmode"), 1n], [sym("=="), sym("aead_ran"), 0n]],
            [sym("call-void"), "rt_w1d_sslot_gcm_abort", sym("cep")],
            [sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("basep"), [sym("ptr->i64"), sym("rawbuf")]],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96n]
        ],
        [sym("store-rel"), sym("i64"), sym("nonce"), 0n, 0n],
        [sym("store-rel"), sym("i64"), sym("nonce"), 8n, 0n],
        [sym("store-rel"), sym("i64"), sym("mask"), 0n, 0n],
        [sym("store-rel"), sym("i64"), sym("mask"), 8n, 0n],
        [
          sym("$x11"),
          [sym("=="), sym("ok"), 1n],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("op"), [sym("-"), sym("pkt_len"), 16n]]],
            0n,
            sym("full_pn")
          ],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), [sym("+"), sym("op"), [sym("-"), sym("pkt_len"), 8n]]],
            0n,
            [sym("trunc"), sym("i32"), sym("hdr_len")]
          ],
          [
            sym("store"),
            sym("i32"),
            [sym("i64->ptr"), [sym("+"), sym("op"), [sym("-"), sym("pkt_len"), 4n]]],
            0n,
            [sym("trunc"), sym("i32"), sym("pt_len")]
          ],
          [sym("ret"), 1n]
        ],
        [sym("call-void"), "rt_w1d_sslot_zero_bytes", sym("optr"), sym("pkt_len")],
        [sym("ret"), 0n]
      ]
    ]
  ]]]];
}

/** Zero-allocation QUIC v1 packet open builtin entrypoints (`secret-slot-quic-1rtt-open-into`). */
// local
function xaAirRtW1dSslotQuicOpenInto(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sslot_quic_open_into",
      [
        [sym("affine"), sym("i64")],
        [sym("dst"), sym("val")],
        [sym("suitev"), sym("val")],
        [sym("hv"), sym("val")],
        [sym("largestv"), sym("val")],
        [sym("pnoffv"), sym("val")],
        [sym("pkt"), sym("val")],
        [sym("pktlenv"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("$x9"),
        [
          sym("dw"),
          [sym("val->i64"), sym("dst")],
          sym("sw"),
          [sym("val->i64"), sym("pkt")],
          sym("ws"),
          [sym("val->i64"), sym("suitev")],
          sym("wh"),
          [sym("val->i64"), sym("hv")],
          sym("wo"),
          [sym("val->i64"), sym("pnoffv")],
          sym("wl"),
          [sym("val->i64"), sym("pktlenv")]
        ],
        [sym("$x16"), [sym("!="), [sym("and"), sym("dw"), 7n], 5n], "rt_w1d_err_not_u8v_val", sym("dw")],
        [
          sym("$x16"),
          [sym("!="), [sym("and"), [sym("$x6"), sym("dw"), -5n], 248n], 248n],
          "rt_w1d_err_not_u8v_val",
          sym("dw")
        ],
        [sym("$x16"), [sym("!="), [sym("and"), sym("sw"), 7n], 5n], "rt_w1d_err_not_u8v_val", sym("sw")],
        [
          sym("$x16"),
          [sym("!="), [sym("and"), [sym("$x6"), sym("sw"), -5n], 248n], 248n],
          "rt_w1d_err_not_u8v_val",
          sym("sw")
        ],
        [
          sym("$x11"),
          [
            sym("!="),
            [sym("and"), [sym("or"), [sym("or"), sym("ws"), sym("wh")], [sym("or"), sym("wo"), sym("wl")]], 7n],
            0n
          ],
          [sym("call-void"), "rt_err_not_num"],
          [sym("ret"), [null]]
        ],
        [
          sym("$x8"),
          [
            sym("largest"),
            [sym("call"), "rt_w1d_val_to_i64", sym("largestv")],
            sym("suite"),
            [sym("sar"), sym("ws"), 3n],
            sym("h"),
            [sym("sar"), sym("wh"), 3n],
            sym("pn_off"),
            [sym("sar"), sym("wo"), 3n],
            sym("pkt_len"),
            [sym("sar"), sym("wl"), 3n],
            sym("dlen"),
            [sym("$x6"), sym("dw"), 3n],
            sym("srclen"),
            [sym("$x6"), sym("sw"), 3n],
            sym("u32lim"),
            [sym("shl"), 1n, 32n]
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym("<"), sym("suite"), 1n],
              [sym(">"), sym("suite"), 3n],
              [sym("<"), sym("largest"), -1n],
              [sym(">="), sym("largest"), [sym("shl"), 1n, 62n]]
            ],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
            [sym("ret"), [null]]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("<"), sym("pn_off"), 1n],
              [sym("<"), sym("pkt_len"), 0n],
              [sym(">"), sym("pkt_len"), sym("srclen")],
              [sym(">"), sym("pkt_len"), sym("dlen")]
            ],
            "rt_prim_oob_val"
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym(">="), sym("pn_off"), [sym("-"), sym("u32lim"), 4n]],
              [sym(">="), sym("pkt_len"), sym("u32lim")]
            ],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
            [sym("ret"), [null]]
          ],
          [
            sym("$x9"),
            [
              sym("sb"),
              [sym("tc-load"), sym("sandbox")],
              sym("reuse"),
              0n,
              sym("obj"),
              0n,
              sym("dobj"),
              [sym("-"), [sym("val->i64"), sym("dst")], 5n]
            ],
            [
              sym("$x15"),
              [
                sym("and"),
                [sym("!="), sym("affine"), 0n],
                [sym("!="), sym("sb"), 2n],
                [
                  sym("or"),
                  [
                    sym("and"),
                    [sym("=="), [sym("tc-load"), sym("arena-base")], 0n],
                    [
                      sym("and"),
                      [sym("u>="), sym("dobj"), [sym("tc-load"), sym("nursery-start")]],
                      [sym("u<"), sym("dobj"), [sym("tc-load"), sym("nursery-end")]]
                    ]
                  ],
                  [sym("=="), [sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1n]
                ]
              ],
              sym("reuse"),
              1n
            ],
            [
              sym("$x11"),
              [
                sym("or"),
                [sym("<"), sym("pkt_len"), 21n],
                [sym(">"), sym("pn_off"), [sym("-"), sym("pkt_len"), 20n]]
              ],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("reuse"), 1n], [sym(">"), sym("pkt_len"), 0n]],
                [
                  sym("call-void"),
                  "rt_w1d_sslot_zero_bytes",
                  [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("dst")], 11n]],
                  sym("pkt_len")
                ]
              ],
              [sym("ret"), [null]]
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [
                  sym("+"),
                  [sym("+"), 2n, [sym("shr"), sym("pkt_len"), 4n]],
                  [sym("$x13"), sym("reuse"), [sym("shr"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n], 6n], 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("reuse"), 1n],
              [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
              [
                sym("$x9"),
                [sym("total"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n]],
                [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                [
                  sym("$x9"),
                  [sym("dsrc"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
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
                    [sym("and"), [sym("$x6"), sym("dsrc"), 0n], -5n]
                  ]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5n]]],
                [
                  sym("$x2"),
                  sym("sp"),
                  [sym("+"), [sym("val->i64"), sym("pkt")], 11n],
                  sym("op"),
                  [sym("+"), [sym("val->i64"), sym("res")], 11n],
                  sym("rc"),
                  [
                    sym("call"),
                    "rt_w1d_sslot_quic_open_exec",
                    sym("suite"),
                    sym("h"),
                    sym("largest"),
                    sym("pn_off"),
                    sym("sp"),
                    sym("op"),
                    sym("pkt_len")
                  ]
                ]
              ],
              [
                sym("$x11"),
                [sym("<"), sym("rc"), 0n],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ],
              [sym("$x14"), [sym("=="), sym("rc"), 1n], sym("res")],
              [sym("ret"), [null]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_quic_1rtt_open_into",
      [
        [sym("dst"), sym("val")],
        [sym("suite"), sym("val")],
        [sym("h"), sym("val")],
        [sym("largest"), sym("val")],
        [sym("pnoff"), sym("val")],
        [sym("pkt"), sym("val")],
        [sym("pktlen"), sym("val")]
      ],
      sym("val"),
      [
        sym("tailcall"),
        "rt_w1d_sslot_quic_open_into",
        0n,
        sym("dst"),
        sym("suite"),
        sym("h"),
        sym("largest"),
        sym("pnoff"),
        sym("pkt"),
        sym("pktlen")
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_secret_slot_quic_1rtt_open_into",
      [
        [sym("dst"), sym("val")],
        [sym("suite"), sym("val")],
        [sym("h"), sym("val")],
        [sym("largest"), sym("val")],
        [sym("pnoff"), sym("val")],
        [sym("pkt"), sym("val")],
        [sym("pktlen"), sym("val")]
      ],
      sym("val"),
      [
        sym("tailcall"),
        "rt_w1d_sslot_quic_open_into",
        1n,
        sym("dst"),
        sym("suite"),
        sym("h"),
        sym("largest"),
        sym("pnoff"),
        sym("pkt"),
        sym("pktlen")
      ]
    ]
  ];
}

/** Pre-expanded HW AES-GCM cache-HIT dispatcher + fast SecretSlot AES-128/256-ECB raw and string builtins. */
// local
function xaAirRtW1dSslotEcbRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_aes_gcm_hw_cached",
      [[sym("ctx"), sym("ptr")], [sym("$x7"), sym("alg"), sym("cmode"), sym("plen")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("cmode"), 2n], [sym("<"), sym("plen"), 256n]],
            [
              sym("if"),
              [sym("=="), sym("alg"), 1n],
              [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_fast_hw", [sym("ptr->i64"), sym("ctx")]]],
              [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_fast_hw", [sym("ptr->i64"), sym("ctx")]]]
            ]
          ]
        ],
        [sym("portable"), [sym("progn")]]
      ],
      [
        sym("if"),
        [sym("=="), sym("alg"), 1n],
        [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]],
        [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_ecb_exec_slow",
      [[sym("$x7"), sym("alg"), sym("h"), sym("fl"), sym("bp"), sym("op")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noinline")],
      [
        sym("let"),
        [
          [
            sym("$x2"),
            sym("wantk"),
            [sym("if"), [sym("=="), sym("alg"), 5n], 16n, 32n],
            sym("nr"),
            [sym("if"), [sym("=="), sym("alg"), 5n], 10n, 14n]
          ],
          [sym("kbuf"), sym("ptr"), [sym("alloca"), 96n]],
          [sym("info"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("c5"), sym("i64"), 0n]
        ],
        [
          sym("impl"),
          [sym("x86-64"), [sym("set!"), sym("c5"), 1n]],
          [sym("aarch64"), [sym("set!"), sym("c5"), 1n]],
          [sym("portable"), [sym("set!"), sym("c5"), 0n]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), [sym("and"), sym("fl"), 2n], 0n], [sym("!="), sym("c5"), 0n]],
          [
            sym("$x9"),
            [
              sym("klen"),
              [sym("call"), "rt_w1d_sslot_gcm_acquire", sym("h"), sym("alg"), sym("fl"), sym("kbuf"), sym("info")]
            ],
            [
              sym("$x11"),
              [sym("!="), sym("klen"), sym("wantk")],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
              [sym("ret"), -1n]
            ],
            [
              sym("let"),
              [
                [
                  sym("$x2"),
                  sym("cep"),
                  [sym("load"), sym("i64"), sym("info"), 0n],
                  sym("cmode"),
                  [sym("load"), sym("i64"), sym("info"), 8n]
                ],
                [sym("ctx"), sym("ptr"), [sym("alloca"), 40n]],
                [sym("mc"), sym("i64"), 0n]
              ],
              [
                sym("$x3"),
                sym("ctx"),
                0n,
                [sym("ptr->i64"), sym("kbuf")],
                8n,
                sym("bp"),
                16n,
                sym("op"),
                24n,
                sym("cep"),
                32n,
                sym("cmode")
              ],
              [
                sym("if"),
                [sym("=="), sym("alg"), 5n],
                [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
              ],
              [
                sym("impl"),
                [sym("wasm32"), [sym("progn")]],
                [
                  sym("portable"),
                  [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0n]]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("cep"), 0n],
                  [sym("or"), [sym("!="), sym("cmode"), 2n], [sym("!="), sym("mc"), 0n]]
                ],
                [sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
              ],
              [
                sym("if"),
                [sym("!="), sym("cmode"), 2n],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32n]
              ],
              [sym("ret"), 1n]
            ]
          ]
        ],
        [
          sym("$x9"),
          [sym("kp"), [sym("call"), "rt_w1d_sslot_borrow", sym("h"), sym("wantk"), sym("kbuf")]],
          [sym("$x14"), [sym("=="), sym("kp"), 0n], -1n],
          [
            sym("$x12"),
            [sym("and"), sym("fl"), 2n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
              [sym("$x3"), sym("ctx"), 0n, sym("kp"), 8n, sym("bp"), 16n, sym("op"), 24n, 0n, 32n, 0n],
              [
                sym("if"),
                [sym("=="), sym("alg"), 5n],
                [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
              ]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_aes_ecb_enc_sw_run", sym("kp"), sym("nr"), sym("bp"), sym("op")],
              [sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("kp"), [sym("ptr->i64"), sym("kbuf")]],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32n]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_ecb_exec",
      [[sym("$x7"), sym("alg"), sym("h"), sym("bp"), sym("op"), sym("olen")]],
      sym("i64"),
      [sym("$x14"), [sym("<="), sym("h"), 0n], -1n],
      [
        sym("$x8"),
        [
          sym("f0"),
          [
            sym("load-acq"),
            sym("i64"),
            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]],
            0n
          ],
          sym("fl"),
          [sym("$x12"), sym("f0"), sym("f0"), [sym("call"), "rt_w1d_aead_hw_flags"]],
          sym("fast_arch"),
          0n,
          sym("mc"),
          1n
        ],
        [
          sym("impl"),
          [sym("x86-64"), [sym("set!"), sym("fast_arch"), 1n]],
          [sym("aarch64"), [sym("set!"), sym("fast_arch"), 1n]],
          [sym("portable"), [sym("set!"), sym("fast_arch"), 0n]]
        ],
        [
          sym("impl"),
          [sym("wasm32"), [sym("progn")]],
          [
            sym("portable"),
            [sym("set!"), sym("mc"), [sym("$x6"), [sym("sym-addr"), "rt_multicore_active"], 0n]]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("fast_arch"), 0n],
            [sym("=="), sym("mc"), 0n],
            [sym("!="), [sym("and"), sym("fl"), 2n], 0n]
          ],
          [
            sym("let*"),
            [
              [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
              [
                sym("$x2"),
                sym("ctbl"),
                [sym("load-acq"), sym("i64"), sym("hdr"), 32n],
                sym("tbl"),
                [sym("load-acq"), sym("i64"), sym("hdr"), 8n]
              ]
            ],
            [
              sym("if"),
              [sym("and"), [sym("!="), sym("ctbl"), 0n], [sym("!="), sym("tbl"), 0n]],
              [
                sym("$x9"),
                [sym("sh"), 0n],
                [
                  sym("impl"),
                  [sym("wasm32"), [sym("progn")]],
                  [
                    sym("portable"),
                    [
                      sym("$x9"),
                      [sym("b"), [sym("tc-load"), sym("base")]],
                      [
                        sym("set!"),
                        sym("sh"),
                        [sym("and"), [sym("+"), [sym("shr"), sym("b"), 14n], [sym("shr"), sym("b"), 18n]], 15n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("ep"),
                      sym("i64"),
                      [
                        sym("+"),
                        [sym("+"), sym("ctbl"), [sym("shl"), sym("sh"), 15n]],
                        [sym("shl"), [sym("and"), [sym("+"), sym("h"), sym("alg")], 15n], 11n]
                      ]
                    ],
                    [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("and"),
                      [sym("=="), [sym("load"), sym("i64"), sym("e"), 0n], sym("h")],
                      [sym("=="), [sym("load"), sym("i64"), sym("e"), 8n], sym("alg")],
                      [sym("=="), [sym("load"), sym("i64"), sym("e"), 24n], sym("fl")],
                      [sym("=="), [sym("load"), sym("i64"), sym("e"), 16n], 2n]
                    ],
                    [
                      sym("let"),
                      [
                        [
                          sym("sp"),
                          sym("ptr"),
                          [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), [sym("and"), sym("h"), 4095n], 7n]]]
                        ]
                      ],
                      [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], [sym("shr"), sym("h"), 12n]],
                        [
                          sym("let"),
                          [[sym("ctx"), sym("ptr"), [sym("alloca"), 40n]]],
                          [
                            sym("$x3"),
                            sym("ctx"),
                            0n,
                            0n,
                            8n,
                            sym("bp"),
                            16n,
                            sym("op"),
                            24n,
                            sym("ep"),
                            32n,
                            [sym("if"), [sym("=="), sym("olen"), 5n], 6n, 2n]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("alg"), 5n],
                            [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]],
                            [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ctx")]]
                          ],
                          [sym("ret"), 1n]
                        ],
                        [sym("ret"), -1n]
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
          [sym("=="), sym("olen"), 16n],
          [
            sym("tailcall"),
            "rt_w1d_sslot_ecb_exec_slow",
            sym("alg"),
            sym("h"),
            sym("fl"),
            sym("bp"),
            sym("op")
          ],
          [
            sym("let*"),
            [
              [sym("tmp"), sym("ptr"), [sym("alloca"), 16n]],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("call"),
                  "rt_w1d_sslot_ecb_exec_slow",
                  sym("alg"),
                  sym("h"),
                  sym("fl"),
                  sym("bp"),
                  [sym("ptr->i64"), sym("tmp")]
                ]
              ]
            ],
            [
              sym("$x11"),
              [sym("<"), sym("rc"), 0n],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16n],
              [sym("ret"), -1n]
            ],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), sym("op")],
              0n,
              [sym("load"), sym("i32"), sym("tmp"), 0n]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), sym("op")],
              4n,
              [sym("load"), sym("i8"), sym("tmp"), 4n]
            ],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16n],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_ecb_str_slow",
      [[sym("$x7"), sym("alg"), sym("h")], [sym("blk"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noinline")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("call-void"), "rt_w1d_sb_charge", 4n]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 16n]],
          [
            sym("rc"),
            sym("i64"),
            [
              sym("call"),
              "rt_w1d_sslot_ecb_exec",
              sym("alg"),
              sym("h"),
              [sym("+"), [sym("-"), [sym("val->i64"), sym("blk")], 2n], 16n],
              [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n],
              16n
            ]
          ]
        ],
        [
          sym("$x11"),
          [sym("<"), sym("rc"), 0n],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
          [sym("ret"), [null]]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_ecb_str",
      [[sym("alg"), sym("i64")], [sym("hv"), sym("val")], [sym("blk"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [sym("wh"), [sym("val->i64"), sym("hv")], sym("wb"), [sym("val->i64"), sym("blk")]],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), sym("wh"), 7n], 0n],
          [sym("call-void"), "rt_err_not_num"],
          [sym("ret"), [null]]
        ],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), sym("wb"), 7n], 2n],
          [sym("call-void"), "rt_err_not_str"],
          [sym("ret"), [null]]
        ],
        [
          sym("$x11"),
          [sym("!="), [sym("$x6"), [sym("-"), sym("wb"), 2n], 8n], 16n],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
          [sym("ret"), [null]]
        ],
        [
          sym("$x8"),
          [
            sym("h"),
            [sym("sar"), sym("wh"), 3n],
            sym("hp0"),
            [sym("hp-get")],
            sym("lim"),
            [sym("hl-get")],
            sym("nxt"),
            [sym("+"), sym("hp0"), 40n]
          ],
          [
            sym("$x16"),
            [
              sym("or"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
              [sym("u<"), sym("nxt"), sym("hp0")],
              [sym("u>"), sym("nxt"), sym("lim")]
            ],
            "rt_w1d_sslot_ecb_str_slow",
            sym("alg"),
            sym("h"),
            sym("blk")
          ],
          [sym("hp-set"), sym("nxt")],
          [
            sym("let"),
            [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
            [sym("$x3"), sym("op"), 0n, 10256n, 8n, 16n, 32n, 0n],
            [
              sym("$x11"),
              [
                sym("<"),
                [
                  sym("call"),
                  "rt_w1d_sslot_ecb_exec",
                  sym("alg"),
                  sym("h"),
                  [sym("+"), [sym("-"), sym("wb"), 2n], 16n],
                  [sym("+"), sym("hp0"), 16n],
                  16n
                ],
                0n
              ],
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aes256_ecb",
      [[sym("hv"), sym("val")], [sym("blk"), sym("val")]],
      sym("val"),
      [sym("tailcall"), "rt_w1d_sslot_ecb_str", 6n, sym("hv"), sym("blk")]
    ]
  ];
}

/** Zero-allocation FBIP `!u8-vec` SecretSlot ECB/HP & word builtins (`secret-slot-aes{128,256}-ecb-into`, `-ecb-u64`, `-hp-mask5`). */
// local
function xaAirRtW1dSslotEcbIntoRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sslot_ecb_into",
      [
        [sym("$x7"), sym("affine"), sym("alg")],
        [sym("dst"), sym("val")],
        [sym("hv"), sym("val")],
        [sym("src"), sym("val")],
        [sym("olenv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("dw"),
          [sym("val->i64"), sym("dst")],
          sym("sw"),
          [sym("val->i64"), sym("src")],
          sym("wh"),
          [sym("val->i64"), sym("hv")],
          sym("wo"),
          [sym("val->i64"), sym("olenv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("dw"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("$x6"), sym("dw"), -5n], 248n], 248n]
          ],
          "rt_w1d_err_not_u8v_val",
          sym("dw")
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("sw"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("$x6"), sym("sw"), -5n], 248n], 248n]
          ],
          "rt_w1d_err_not_u8v_val",
          sym("sw")
        ],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), [sym("or"), sym("wh"), sym("wo")], 7n], 0n],
          [sym("call-void"), "rt_err_not_num"],
          [sym("ret"), [null]]
        ],
        [
          sym("$x9"),
          [
            sym("h"),
            [sym("sar"), sym("wh"), 3n],
            sym("olen"),
            [sym("sar"), sym("wo"), 3n],
            sym("dlen"),
            [sym("$x6"), sym("dw"), 3n],
            sym("slen"),
            [sym("$x6"), sym("sw"), 3n]
          ],
          [
            sym("$x11"),
            [sym("and"), [sym("!="), sym("olen"), 5n], [sym("!="), sym("olen"), 16n]],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
            [sym("ret"), [null]]
          ],
          [
            sym("$x16"),
            [sym("or"), [sym("<"), sym("slen"), 16n], [sym("<"), sym("dlen"), sym("olen")]],
            "rt_prim_oob_val"
          ],
          [
            sym("$x9"),
            [
              sym("sb"),
              [sym("tc-load"), sym("sandbox")],
              sym("reuse"),
              0n,
              sym("obj"),
              0n,
              sym("dobj"),
              [sym("-"), [sym("val->i64"), sym("dst")], 5n]
            ],
            [
              sym("$x15"),
              [
                sym("and"),
                [sym("!="), sym("affine"), 0n],
                [sym("!="), sym("sb"), 2n],
                [
                  sym("or"),
                  [
                    sym("and"),
                    [sym("=="), [sym("tc-load"), sym("arena-base")], 0n],
                    [
                      sym("and"),
                      [sym("u>="), sym("dobj"), [sym("tc-load"), sym("nursery-start")]],
                      [sym("u<"), sym("dobj"), [sym("tc-load"), sym("nursery-end")]]
                    ]
                  ],
                  [sym("=="), [sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1n]
                ]
              ],
              sym("reuse"),
              1n
            ],
            [
              sym("if"),
              [sym("=="), sym("sb"), 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [
                  sym("+"),
                  4n,
                  [sym("$x13"), sym("reuse"), [sym("shr"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n], 6n], 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("reuse"), 1n],
              [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
              [
                sym("$x9"),
                [sym("total"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n]],
                [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                [
                  sym("$x9"),
                  [sym("dsrc"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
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
                    [sym("and"), [sym("$x6"), sym("dsrc"), 0n], -5n]
                  ]
                ]
              ]
            ],
            [
              sym("let"),
              [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5n]]]],
              [
                sym("$x11"),
                [
                  sym("<"),
                  [
                    sym("call"),
                    "rt_w1d_sslot_ecb_exec",
                    sym("alg"),
                    sym("h"),
                    [sym("+"), [sym("val->i64"), sym("src")], 11n],
                    [sym("+"), [sym("val->i64"), sym("res")], 11n],
                    sym("olen")
                  ],
                  0n
                ],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ],
              [sym("ret"), sym("res")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aes128_ecb_into",
      [
        [sym("dst"), sym("val")],
        [sym("h"), sym("val")],
        [sym("src"), sym("val")],
        [sym("olen"), sym("val")]
      ],
      sym("val"),
      [sym("tailcall"), "rt_w1d_sslot_ecb_into", 0n, 5n, sym("dst"), sym("h"), sym("src"), sym("olen")]
    ],
    [
      sym("routine"),
      "rt_fbip_secret_slot_aes128_ecb_into",
      [
        [sym("dst"), sym("val")],
        [sym("h"), sym("val")],
        [sym("src"), sym("val")],
        [sym("olen"), sym("val")]
      ],
      sym("val"),
      [sym("tailcall"), "rt_w1d_sslot_ecb_into", 1n, 5n, sym("dst"), sym("h"), sym("src"), sym("olen")]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aes256_ecb_into",
      [
        [sym("dst"), sym("val")],
        [sym("h"), sym("val")],
        [sym("src"), sym("val")],
        [sym("olen"), sym("val")]
      ],
      sym("val"),
      [sym("tailcall"), "rt_w1d_sslot_ecb_into", 0n, 6n, sym("dst"), sym("h"), sym("src"), sym("olen")]
    ],
    [
      sym("routine"),
      "rt_fbip_secret_slot_aes256_ecb_into",
      [
        [sym("dst"), sym("val")],
        [sym("h"), sym("val")],
        [sym("src"), sym("val")],
        [sym("olen"), sym("val")]
      ],
      sym("val"),
      [sym("tailcall"), "rt_w1d_sslot_ecb_into", 1n, 6n, sym("dst"), sym("h"), sym("src"), sym("olen")]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_ecb_word",
      [
        [sym("mask5"), sym("i64")],
        [sym("hv"), sym("val")],
        [sym("src"), sym("val")],
        [sym("offv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wh"),
          [sym("val->i64"), sym("hv")],
          sym("ws"),
          [sym("val->i64"), sym("src")],
          sym("wo"),
          [sym("val->i64"), sym("offv")]
        ],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), [sym("or"), sym("wh"), sym("wo")], 7n], 0n],
          [sym("call-void"), "rt_err_not_num"],
          [sym("ret"), [null]]
        ],
        [
          sym("$x9"),
          [sym("tag"), [sym("and"), sym("ws"), 7n], sym("slen"), 0n, sym("sbase"), 0n],
          [
            sym("if"),
            [sym("=="), sym("tag"), 2n],
            [
              sym("progn"),
              [
                sym("$x10"),
                sym("slen"),
                [sym("$x6"), [sym("-"), sym("ws"), 2n], 8n],
                sym("sbase"),
                [sym("+"), [sym("-"), sym("ws"), 2n], 16n]
              ]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("tag"), 5n],
                [sym("=="), [sym("and"), [sym("$x6"), sym("ws"), -5n], 248n], 248n]
              ],
              [
                sym("progn"),
                [sym("$x10"), sym("slen"), [sym("$x6"), sym("ws"), 3n], sym("sbase"), [sym("+"), sym("ws"), 11n]]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ]
            ]
          ],
          [
            sym("$x9"),
            [sym("h"), [sym("sar"), sym("wh"), 3n], sym("off"), [sym("sar"), sym("wo"), 3n]],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym("<"), sym("off"), 0n],
                [sym("<"), sym("slen"), 16n],
                [sym(">"), sym("off"), [sym("-"), sym("slen"), 16n]]
              ],
              "rt_prim_oob_val"
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("call-void"), "rt_w1d_sb_charge", 4n]
            ],
            [
              sym("let"),
              [[sym("out16"), sym("ptr"), [sym("alloca"), 16n]]],
              [sym("$x3"), sym("out16"), 0n, 0n, 8n, 0n],
              [
                sym("$x9"),
                [
                  sym("rc"),
                  [
                    sym("call"),
                    "rt_w1d_sslot_ecb_exec",
                    5n,
                    sym("h"),
                    [sym("+"), sym("sbase"), sym("off")],
                    [sym("ptr->i64"), sym("out16")],
                    [sym("$x12"), sym("mask5"), 5n, 16n]
                  ],
                  sym("w"),
                  [sym("load"), sym("i64"), sym("out16"), 0n]
                ],
                [sym("store-rel"), sym("i64"), sym("out16"), 0n, 0n],
                [sym("store-rel"), sym("i64"), sym("out16"), 8n, 0n],
                [sym("fence")],
                [
                  sym("$x11"),
                  [sym("<"), sym("rc"), 0n],
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                  [sym("ret"), [null]]
                ],
                [
                  sym("$x12"),
                  sym("mask5"),
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("w"), 1099511627775n], 3n]]],
                  [sym("tailcall"), "rt_w1d_u64_to_val", sym("w")]
                ]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aes128_ecb_u64",
      [[sym("hv"), sym("val")], [sym("src"), sym("val")], [sym("offv"), sym("val")]],
      sym("val"),
      [sym("tailcall"), "rt_w1d_sslot_ecb_word", 0n, sym("hv"), sym("src"), sym("offv")]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aes128_hp_mask5",
      [[sym("hv"), sym("val")], [sym("src"), sym("val")], [sym("offv"), sym("val")]],
      sym("val"),
      [sym("tailcall"), "rt_w1d_sslot_ecb_word", 1n, sym("hv"), sym("src"), sym("offv")]
    ]
  ];
}

/** Native fast stack-only HKDF-SHA256 expand and TLS 1.3 HKDF-Expand-Label string builtins. */
// local
function xaAirRtW1dHkdfBuiltins(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_hkdf_expand_slow",
      [[sym("prk"), sym("val")], [sym("info"), sym("val")], [sym("olen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noinline")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("$x8"),
          [
            sym("p0"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("prk")], 2n], 8n],
            sym("i0"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("info")], 2n], 8n]
          ],
          [
            sym("call-void"),
            "rt_w1d_sb_charge",
            [
              sym("+"),
              2n,
              [
                sym("shr"),
                [
                  sym("+"),
                  [sym("if"), [sym(">"), sym("p0"), 64n], sym("p0"), 0n],
                  [sym("*"), [sym("shr"), [sym("+"), sym("olen"), 31n], 5n], [sym("+"), sym("i0"), 64n]]
                ],
                6n
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("olen")]],
          [
            sym("$x2"),
            sym("pk"),
            [sym("-"), [sym("val->i64"), sym("prk")], 2n],
            sym("ik"),
            [sym("-"), [sym("val->i64"), sym("info")], 2n]
          ]
        ],
        [
          sym("$x11"),
          [
            sym("<"),
            [
              sym("call"),
              "rt_zc_hkdf_sha256_expand_raw",
              [sym("+"), sym("pk"), 16n],
              [sym("$x6"), sym("pk"), 8n],
              [sym("+"), sym("ik"), 16n],
              [sym("$x6"), sym("ik"), 8n],
              [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n],
              sym("olen")
            ],
            0n
          ],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
          [sym("ret"), [null]]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_hkdf_sha256_expand",
      [[sym("prk"), sym("val")], [sym("info"), sym("val")], [sym("olenv"), sym("val")]],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("wp"),
          [sym("val->i64"), sym("prk")],
          sym("wi"),
          [sym("val->i64"), sym("info")],
          sym("wo"),
          [sym("val->i64"), sym("olenv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wi"), 7n], 2n]
          ],
          "rt_w1d_err_not_str_val"
        ],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
          [sym("call-void"), "rt_err_not_num"],
          [sym("ret"), [null]]
        ],
        [
          sym("$x9"),
          [sym("olen"), [sym("sar"), sym("wo"), 3n]],
          [
            sym("$x11"),
            [sym("or"), [sym("<"), sym("olen"), 0n], [sym(">"), sym("olen"), 8160n]],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
            [sym("ret"), [null]]
          ],
          [
            sym("$x8"),
            [
              sym("total"),
              [sym("and"), [sym("+"), sym("olen"), 24n], -8n],
              sym("hp0"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("hp0"), sym("total")]
            ],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym(">"), sym("olen"), 256n],
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), [sym("hl-get")]]
              ],
              "rt_w1d_hkdf_expand_slow",
              sym("prk"),
              sym("info"),
              sym("olen")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [
                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                [sym("$x2"), sym("pk"), [sym("-"), sym("wp"), 2n], sym("ik"), [sym("-"), sym("wi"), 2n]]
              ],
              [
                sym("$x3"),
                sym("op"),
                0n,
                [sym("or"), [sym("shl"), sym("total"), 8n], 16n],
                8n,
                sym("olen"),
                [sym("-"), sym("total"), 8n],
                0n
              ],
              [
                sym("$x11"),
                [
                  sym("<"),
                  [
                    sym("call"),
                    "rt_zc_hkdf_sha256_expand_raw",
                    [sym("+"), sym("pk"), 16n],
                    [sym("$x6"), sym("pk"), 8n],
                    [sym("+"), sym("ik"), 16n],
                    [sym("$x6"), sym("ik"), 8n],
                    [sym("+"), sym("hp0"), 16n],
                    sym("olen")
                  ],
                  0n
                ],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                [sym("ret"), [null]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_hkdf_expand_label_slow",
      [
        [sym("sec"), sym("val")],
        [sym("lbl"), sym("val")],
        [sym("ctx"), sym("val")],
        [sym("olen"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noinline")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("$x8"),
          [
            sym("s0"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("sec")], 2n], 8n],
            sym("l0"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("lbl")], 2n], 8n],
            sym("c0"),
            [sym("$x6"), [sym("-"), [sym("val->i64"), sym("ctx")], 2n], 8n]
          ],
          [
            sym("call-void"),
            "rt_w1d_sb_charge",
            [
              sym("+"),
              3n,
              [
                sym("shr"),
                [
                  sym("+"),
                  [sym("if"), [sym(">"), sym("s0"), 64n], sym("s0"), 0n],
                  [
                    sym("*"),
                    [sym("shr"), [sym("+"), sym("olen"), 31n], 5n],
                    [sym("+"), [sym("+"), sym("l0"), sym("c0")], 74n]
                  ]
                ],
                6n
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("olen")]],
          [sym("args"), sym("ptr"), [sym("alloca"), 64n]],
          [
            sym("$x2"),
            sym("sk"),
            [sym("-"), [sym("val->i64"), sym("sec")], 2n],
            sym("lk"),
            [sym("-"), [sym("val->i64"), sym("lbl")], 2n],
            sym("ck"),
            [sym("-"), [sym("val->i64"), sym("ctx")], 2n]
          ]
        ],
        [
          sym("$x3"),
          sym("args"),
          0n,
          [sym("+"), sym("sk"), 16n],
          8n,
          [sym("$x6"), sym("sk"), 8n],
          16n,
          [sym("+"), sym("lk"), 16n],
          24n,
          [sym("$x6"), sym("lk"), 8n],
          32n,
          [sym("+"), sym("ck"), 16n],
          40n,
          [sym("$x6"), sym("ck"), 8n],
          48n,
          [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n],
          56n,
          sym("olen")
        ],
        [
          sym("$x11"),
          [sym("<"), [sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", sym("args")], 0n],
          [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
          [sym("ret"), [null]]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_hkdf_sha256_expand_label",
      [
        [sym("sec"), sym("val")],
        [sym("lbl"), sym("val")],
        [sym("ctx"), sym("val")],
        [sym("olenv"), sym("val")]
      ],
      sym("val"),
      [
        sym("$x9"),
        [
          sym("ws"),
          [sym("val->i64"), sym("sec")],
          sym("wl"),
          [sym("val->i64"), sym("lbl")],
          sym("wc"),
          [sym("val->i64"), sym("ctx")],
          sym("wo"),
          [sym("val->i64"), sym("olenv")]
        ],
        [
          sym("$x16"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wl"), 7n], 2n],
              [sym("!="), [sym("and"), sym("wc"), 7n], 2n]
            ]
          ],
          "rt_w1d_err_not_str_val"
        ],
        [
          sym("$x11"),
          [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
          [sym("call-void"), "rt_err_not_num"],
          [sym("ret"), [null]]
        ],
        [
          sym("$x8"),
          [
            sym("olen"),
            [sym("sar"), sym("wo"), 3n],
            sym("sk"),
            [sym("-"), sym("ws"), 2n],
            sym("lk"),
            [sym("-"), sym("wl"), 2n],
            sym("ck"),
            [sym("-"), sym("wc"), 2n],
            sym("llen"),
            [sym("$x6"), sym("lk"), 8n],
            sym("clen"),
            [sym("$x6"), sym("ck"), 8n]
          ],
          [
            sym("$x11"),
            [
              sym("or"),
              [sym("<"), sym("olen"), 0n],
              [sym(">"), sym("olen"), 8160n],
              [sym("<"), sym("llen"), 1n],
              [sym(">"), sym("llen"), 249n],
              [sym(">"), sym("clen"), 255n]
            ],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
            [sym("ret"), [null]]
          ],
          [
            sym("$x8"),
            [
              sym("total"),
              [sym("and"), [sym("+"), sym("olen"), 24n], -8n],
              sym("hp0"),
              [sym("hp-get")],
              sym("nxt"),
              [sym("+"), sym("hp0"), sym("total")]
            ],
            [
              sym("$x16"),
              [
                sym("or"),
                [sym(">"), sym("olen"), 256n],
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), [sym("hl-get")]]
              ],
              "rt_w1d_hkdf_expand_label_slow",
              sym("sec"),
              sym("lbl"),
              sym("ctx"),
              sym("olen")
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [
                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                [sym("args"), sym("ptr"), [sym("alloca"), 64n]]
              ],
              [
                sym("$x3"),
                sym("op"),
                0n,
                [sym("or"), [sym("shl"), sym("total"), 8n], 16n],
                8n,
                sym("olen"),
                [sym("-"), sym("total"), 8n],
                0n
              ],
              [
                sym("$x3"),
                sym("args"),
                0n,
                [sym("+"), sym("sk"), 16n],
                8n,
                [sym("$x6"), sym("sk"), 8n],
                16n,
                [sym("+"), sym("lk"), 16n],
                24n,
                sym("llen"),
                32n,
                [sym("+"), sym("ck"), 16n],
                40n,
                sym("clen"),
                48n,
                [sym("+"), sym("hp0"), 16n],
                56n,
                sym("olen")
              ],
              [
                sym("$x11"),
                [sym("<"), [sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", sym("args")], 0n],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_hkdf_bad_arg"]],
                [sym("ret"), [null]]
              ],
              [sym("ret"), [sym("i64->val"), [sym("or"), sym("hp0"), 2n]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Eagerly parse a list of `(name params rets attrs src)` Alien-S v2 specs into AIR routine forms. */
export function xaAirRtW1dParseOneLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirRtW1dParseOneLoop(tail(xs), cons(head(xaStdParseLisp(nth(4n, head(xs)))), acc));
  }
}

/** Wrap `(name params rets attrs src)` Alien-S v2 specs as lazy `'parse-one` routine shells preserving ABI headers. */
export function xaAirRtW1dParseOneLazyLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const s = head(xs);
    const at = nth(3n, s);
    const sh = (
      (at === null)
        ? [
          sym("routine"),
          nth(0n, s),
          nth(1n, s),
          sym("->"),
          nth(2n, s),
          [sym("xa-lazy-rt"), sym("parse-one"), nth(4n, s)]
        ]
        : [
          sym("routine"),
          nth(0n, s),
          nth(1n, s),
          sym("->"),
          nth(2n, s),
          at,
          [sym("xa-lazy-rt"), sym("parse-one"), nth(4n, s)]
        ]
    );
    return xaAirRtW1dParseOneLazyLoop(tail(xs), cons(sh, acc));
  }
}

/**
 * Readable lazy Alien-S v2 specs for keyed HMAC-SHA384 midstate builtins (`bytes-hmac-sha384-init`,
 * `bytes-hmac-sha384-mac`). Dispatches short messages (< 112 B) to fused inner+outer AVX-512VL on x86-64
 * (writing the 48-byte big-endian tag into the private stack `mblk` buffer) and otherwise uses AVX-512VL /
 * BMI2 / ARMv8.2 SHA-512 leaves with constant-time SW fallback.
 */
// local
function xaAirRtW1dHmac384Specs(): unknown {
  return [
    [
      "rt_w1d_sha512_blks_fl",
      [
        [sym("st"), sym("ptr")],
        [sym("blk"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("fl"), sym("i64")],
        [sym("kp"), sym("i64")]
      ],
      null,
      [sym("attrs"), sym("noguard")],
      "(routine \"rt_w1d_sha512_blks_fl\" ((st ptr) (blk i64) (n i64) (fl i64) (kp i64)) -> () (attrs noguard)\n        (if (!= (and fl 4) 0) (if (== (call \"rt_sha512_blocks_avx512\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (if (!= (and fl 2) 0) (if (== (call \"rt_sha512_blocks_hw\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (call-void \"rt_w1d_sha512_blocks\" st blk n))"
    ],
    [
      "rt_w1d_hmac_sha384_bad_st",
      null,
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      "(routine \"rt_w1d_hmac_sha384_bad_st\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_hmac_sha384_bad_st\")) (ret (nil)))"
    ],
    [
      "rt_w1d_hmac_sha384_init_impl",
      [[sym("key"), sym("val")]],
      [sym("val")],
      null,
      "(routine \"rt_w1d_hmac_sha384_init_impl\" ((key val)) -> (val)\n        (let ((wk i64 (val->i64 key)))\n          (if (!= (and wk 7) 2) (tailcall \"rt_w1d_err_not_str_val\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 152)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (let* ((k0 i64 (load i64 (i64->ptr (- wk 2)) 8)))\n                      (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (select (> k0 128) k0 0) 7)))))\n                  (set! out (call \"rt_str_alloc\" 128)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 38928) (store i64 (i64->ptr hp0) 8 128) (store i64 (i64->ptr hp0) 144 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((scr ptr (alloca 256))\n                     (iv ptr (i64->ptr (val->i64 (data \"rt_d_sha384_iv\"))))\n                     (hcp ptr (i64->ptr (val->i64 (data \"rt_d_hmac_consts\"))))\n                     (ok i64 (- (val->i64 key) 2)) (kp i64 (+ ok 16)) (klen i64 (load i64 (i64->ptr ok) 8))\n                     (oo i64 (- (val->i64 out) 2)) (ip_c i64 (load i64 hcp 0)) (op_c i64 (load i64 hcp 16)) (j i64 0)\n                     (outp ptr (i64->ptr (+ oo 16))))\n                (memset scr (trunc i8 0) 128)\n                (if (> klen 128)\n                  (call-void \"rt_w1d_sha512_raw\" kp klen (ptr->i64 scr) 48)\n                  (if (> klen 0) (memcpy scr (i64->ptr kp) klen)))\n                (while (< j 128)\n                  (let ((kw i64 (load i64 scr j)))\n                    (store i64 (ptr+ scr 128) j (xor kw op_c))\n                    (store i64 scr j (xor kw ip_c)))\n                  (set! j (+ j 8)))\n                (memcpy outp iv 64)\n                (memcpy (ptr+ outp 64) iv 64)\n                (call-void \"rt_w1d_sha512_blocks\" outp (ptr->i64 scr) 1)\n                (call-void \"rt_w1d_sha512_blocks\" (ptr+ outp 64) (+ (ptr->i64 scr) 128) 1)\n                (call-void \"rt_w1d_aead_zero_buf\" scr 256)\n                (ret out))))))"
    ],
    [
      "rt_w1d_hmac_sha384_mac_raw",
      [
        [sym("stp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("mlen"), sym("i64")],
        [sym("out_obj"), sym("i64")]
      ],
      [sym("val")],
      null,
      "(routine \"rt_w1d_hmac_sha384_mac_raw\" ((stp i64) (mp i64) (mlen i64) (out_obj i64)) -> (val)\n        (let* ((f0 i64 (load i64 (i64->ptr (val->i64 (data \"rt_d_sha512_hw_flags\"))) 0))\n               (fl i64 (if (!= f0 0) f0 (call \"rt_w1d_sha512_hw_flags\")))\n               (scr ptr (alloca 320)) (mblk ptr (ptr+ scr 64)) (sptr ptr (i64->ptr stp))\n               (kp i64 (val->i64 (data \"rt_d_sha512_k\"))) (pos i64 0) (wipe_n i64 192))\n          (impl\n            (x86-64\n              (if (and (< mlen 112) (!= (and fl 4) 0))\n                (let ((mptr ptr (i64->ptr mp)) (op ptr (i64->ptr (+ out_obj 16))))\n                  (if (== mlen 64)\n                    (progn\n                      (vstore (vec i8 16) mblk 0 (vload (vec i8 16) mptr 0))\n                      (vstore (vec i8 16) mblk 16 (vload (vec i8 16) mptr 16))\n                      (vstore (vec i8 16) mblk 32 (vload (vec i8 16) mptr 32))\n                      (vstore (vec i8 16) mblk 48 (vload (vec i8 16) mptr 48))\n                      (store i64 mblk 64 128) (store i64 mblk 72 0) (store i64 mblk 80 0) (store i64 mblk 88 0)\n                      (store i64 mblk 96 0) (store i64 mblk 104 0) (store i64 mblk 112 0) (store i64 mblk 120 (bswap64 1536)))\n                    (progn\n                      (if (> mlen 0) (memcpy mblk mptr mlen))\n                      (memset (ptr+ mblk mlen) (trunc i8 0) (- 112 mlen))\n                      (store i8 mblk mlen (trunc i8 128))\n                      (store i64 mblk 112 0)\n                      (store i64 mblk 120 (bswap64 (shl (+ mlen 128) 3)))))\n                  (call \"rt_sha512_blocks_avx512\" stp (ptr->i64 mblk) -1 kp)\n                  (store i64 op 0 (load i64 mblk 0)) (store i64 op 8 (load i64 mblk 8))\n                  (store i64 op 16 (load i64 mblk 16)) (store i64 op 24 (load i64 mblk 24))\n                  (store i64 op 32 (load i64 mblk 32)) (store i64 op 40 (load i64 mblk 40))\n                  (call-void \"rt_w1d_aead_zero_buf\" mblk 128)\n                  (ret (i64->val (or out_obj 2))))))\n            (portable (progn)))\n          (memcpy scr sptr 64)\n          (if (>= mlen 128)\n            (let ((nb i64 (shr mlen 7)))\n              (call-void \"rt_w1d_sha512_blks_fl\" scr mp nb fl kp)\n              (set! pos (shl nb 7))))\n          (let* ((rem i64 (- mlen pos)) (mptr ptr (i64->ptr (+ mp pos)))\n                 (tot i64 (+ mlen 128)) (hi_b i64 (bswap64 (shr tot 61))) (lo_b i64 (bswap64 (shl tot 3)))\n                 (nb i64 (if (< rem 112) 1 2)) (bo i64 (if (< rem 112) 112 240)))\n            (if (== nb 2) (set! wipe_n 320))\n            (memset mblk (trunc i8 0) (shl nb 7))\n            (if (> rem 0) (memcpy mblk mptr rem))\n            (store i8 mblk rem (trunc i8 128))\n            (store i64 mblk bo hi_b)\n            (store i64 mblk (+ bo 8) lo_b)\n            (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) nb fl kp))\n          (memset mblk (trunc i8 0) 128)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 mblk i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (store i8 mblk 48 (trunc i8 128))\n          (store i64 mblk 120 (bswap64 1408))\n          (memcpy scr (ptr+ sptr 64) 64)\n          (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) 1 fl kp)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 (i64->ptr (+ out_obj 16)) i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (call-void \"rt_w1d_aead_zero_buf\" scr wipe_n)\n          (ret (i64->val (or out_obj 2)))))"
    ],
    [
      "rt_w1d_hmac_sha384_mac_impl",
      [[sym("state128"), sym("val")], [sym("msg"), sym("val")]],
      [sym("val")],
      null,
      "(routine \"rt_w1d_hmac_sha384_mac_impl\" ((state128 val) (msg val)) -> (val)\n        (let ((ws i64 (val->i64 state128)) (wm i64 (val->i64 msg)))\n          (if (or (!= (and ws 7) 2) (!= (and wm 7) 2)) (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (load i64 (i64->ptr (- ws 2)) 8) 128) (tailcall \"rt_w1d_hmac_sha384_bad_st\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 72)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (load i64 (i64->ptr (- wm 2)) 8) 7))))\n                  (set! out (call \"rt_str_alloc\" 48)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 18448) (store i64 (i64->ptr hp0) 8 48) (store i64 (i64->ptr hp0) 64 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((os i64 (- (val->i64 state128) 2)) (om i64 (- (val->i64 msg) 2)) (oo i64 (- (val->i64 out) 2)))\n                (tailcall \"rt_w1d_hmac_sha384_mac_raw\" (+ os 16) (+ om 16) (load i64 (i64->ptr om) 8) oo))))))"
    ]
  ];
}

/** Thin builtin entry wrappers for `bytes-hmac-sha384-{init,mac}` forwarding to lazy `'parse-one` implementations. */
// local
function xaAirRtW1dHmac384Entries(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_bytes_hmac_sha384_init",
      [[sym("key"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1d_hmac_sha384_init_impl", sym("key")]
    ],
    [
      sym("routine"),
      "rt_b_bytes_hmac_sha384_mac",
      [[sym("state128"), sym("val")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1d_hmac_sha384_mac_impl", sym("state128"), sym("msg")]
    ]
  ];
}

/** Unexpanded compact keyed HMAC-SHA256, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list. */
// local
function xaAirRtW1dHmacRaw(): unknown {
  return xaAirRtW1dConcat(
    [
      xaAirRtW1dHmacInitRawRoutine(),
      xaAirRtW1dHmacInitBuiltin(),
      xaAirRtW1dHmacMacRawRoutine(),
      xaAirRtW1dHmacMacBuiltin(),
      xaAirRtW1dHmac384Entries(),
      xaAirRtW1dSha256MidstateRoutines(),
      xaAirRtW1dSha256FromMidRawRoutine(),
      xaAirRtW1dSha256FromMidBuiltin(),
      xaAirRtW1dSha256SliceBuiltin(),
      xaAirRtW1dSslotQuicCache(),
      xaAirRtW1dSslotQuicOps(),
      xaAirRtW1dSslotQuicSealExec(),
      xaAirRtW1dSslotQuicSealInto(),
      xaAirRtW1dSslotQuicOpenExec(),
      xaAirRtW1dSslotQuicOpenInto(),
      xaAirRtW1dSslotEcbRoutines(),
      xaAirRtW1dSslotEcbIntoRoutines(),
      xaAirRtW1dHkdfBuiltins()
    ]
  );
}

/** Complete keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (eagerly expanded). */
export function xaAirRtW1dHmacRoutines(): unknown {
  return xaAppendFast(
    xaAirRtW1nExpandList(xaAirRtW1dHmacRaw(), null, xaAirRtW1nStmpl(), null),
    xaAirRtW1dParseOneLoop(xaAirRtW1dHmac384Specs(), null)
  );
}

/** Lazy keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (expanded on demand). */
export function xaAirRtW1dHmacRoutinesLazy(): unknown {
  return xaAppendFast(
    xaAirRtW1nLazyList(xaAirRtW1dHmacRaw(), sym("w2p"), null, null),
    xaAirRtW1dParseOneLazyLoop(xaAirRtW1dHmac384Specs(), null)
  );
}

