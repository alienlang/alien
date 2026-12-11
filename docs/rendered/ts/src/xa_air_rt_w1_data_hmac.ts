// [Alien pure view (ts) | 10 fns, 0 structs | 0 effectful]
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
      [[sym("kp"), sym("i64")], [sym("klen"), sym("i64")], [sym("out_obj"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("scratch"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 64n]],
          [
            sym("shani"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("klen"), 32n],
          [
            sym("let*"),
            [
              [sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
              [sym("k0"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 0n]],
              [sym("k1"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 8n]],
              [sym("k2"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 16n]],
              [sym("k3"), sym("i64"), [sym("load"), sym("i64"), sym("kptr"), 24n]],
              [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
              [
                sym("ip16"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 0n]
              ],
              [
                sym("op16"),
                [sym("vec"), sym("i8"), 16n],
                [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 16n]
              ]
            ],
            [sym("store"), sym("i64"), sym("scratch"), 0n, [sym("xor"), sym("k0"), 3906369333256140342n]],
            [sym("store"), sym("i64"), sym("scratch"), 8n, [sym("xor"), sym("k1"), 3906369333256140342n]],
            [sym("store"), sym("i64"), sym("scratch"), 16n, [sym("xor"), sym("k2"), 3906369333256140342n]],
            [sym("store"), sym("i64"), sym("scratch"), 24n, [sym("xor"), sym("k3"), 3906369333256140342n]],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 32n, sym("ip16")],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 48n, sym("ip16")],
            [sym("store"), sym("i64"), sym("scratch"), 64n, [sym("xor"), sym("k0"), 6655295901103053916n]],
            [sym("store"), sym("i64"), sym("scratch"), 72n, [sym("xor"), sym("k1"), 6655295901103053916n]],
            [sym("store"), sym("i64"), sym("scratch"), 80n, [sym("xor"), sym("k2"), 6655295901103053916n]],
            [sym("store"), sym("i64"), sym("scratch"), 88n, [sym("xor"), sym("k3"), 6655295901103053916n]],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 96n, sym("op16")],
            [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 112n, sym("op16")]
          ],
          [
            sym("if"),
            [sym(">"), sym("klen"), 64n],
            [
              sym("progn"),
              [sym("call-void"), "rt_sha256_raw", sym("kp"), sym("klen"), [sym("ptr->i64"), sym("scratch")]],
              [
                sym("let*"),
                [
                  [sym("k0"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 0n]],
                  [sym("k1"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 8n]],
                  [sym("k2"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 16n]],
                  [sym("k3"), sym("i64"), [sym("load"), sym("i64"), sym("scratch"), 24n]],
                  [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
                  [
                    sym("ip16"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 0n]
                  ],
                  [
                    sym("op16"),
                    [sym("vec"), sym("i8"), 16n],
                    [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("hcp"), 16n]
                  ]
                ],
                [sym("store"), sym("i64"), sym("scratch"), 0n, [sym("xor"), sym("k0"), 3906369333256140342n]],
                [sym("store"), sym("i64"), sym("scratch"), 8n, [sym("xor"), sym("k1"), 3906369333256140342n]],
                [sym("store"), sym("i64"), sym("scratch"), 16n, [sym("xor"), sym("k2"), 3906369333256140342n]],
                [sym("store"), sym("i64"), sym("scratch"), 24n, [sym("xor"), sym("k3"), 3906369333256140342n]],
                [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 32n, sym("ip16")],
                [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 48n, sym("ip16")],
                [sym("store"), sym("i64"), sym("scratch"), 64n, [sym("xor"), sym("k0"), 6655295901103053916n]],
                [sym("store"), sym("i64"), sym("scratch"), 72n, [sym("xor"), sym("k1"), 6655295901103053916n]],
                [sym("store"), sym("i64"), sym("scratch"), 80n, [sym("xor"), sym("k2"), 6655295901103053916n]],
                [sym("store"), sym("i64"), sym("scratch"), 88n, [sym("xor"), sym("k3"), 6655295901103053916n]],
                [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 96n, sym("op16")],
                [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("scratch"), 112n, sym("op16")]
              ]
            ],
            [
              sym("let"),
              [[sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]], [sym("i"), sym("i64"), 0n]],
              [sym("store"), sym("i64"), sym("scratch"), 0n, 0n],
              [sym("store"), sym("i64"), sym("scratch"), 8n, 0n],
              [sym("store"), sym("i64"), sym("scratch"), 16n, 0n],
              [sym("store"), sym("i64"), sym("scratch"), 24n, 0n],
              [sym("store"), sym("i64"), sym("scratch"), 32n, 0n],
              [sym("store"), sym("i64"), sym("scratch"), 40n, 0n],
              [sym("store"), sym("i64"), sym("scratch"), 48n, 0n],
              [sym("store"), sym("i64"), sym("scratch"), 56n, 0n],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("i"), 8n], sym("klen")],
                [
                  sym("store"),
                  sym("i64"),
                  sym("scratch"),
                  sym("i"),
                  [sym("load"), sym("i64"), sym("kptr"), sym("i")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("klen")],
                [sym("store"), sym("i8"), sym("scratch"), sym("i"), [sym("load"), sym("i8"), sym("kptr"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [
                sym("let"),
                [[sym("j"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("j"), 8n],
                  [
                    sym("let"),
                    [[sym("kw"), sym("i64"), [sym("loadx"), sym("i64"), sym("scratch"), sym("j"), 8n, 0n]]],
                    [
                      sym("storex"),
                      sym("i64"),
                      sym("scratch"),
                      sym("j"),
                      8n,
                      0n,
                      [sym("xor"), sym("kw"), 3906369333256140342n]
                    ],
                    [
                      sym("storex"),
                      sym("i64"),
                      sym("opad"),
                      sym("j"),
                      8n,
                      0n,
                      [sym("xor"), sym("kw"), 6655295901103053916n]
                    ]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
            [
              sym("h0a"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 0n]
            ],
            [
              sym("h0b"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("h0p"), 16n]
            ],
            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16n]]]
          ],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("op"), 0n, sym("h0a")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("op"), 16n, sym("h0b")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("op"), 32n, sym("h0a")],
          [sym("vstore"), [sym("vec"), sym("i8"), 16n], sym("op"), 48n, sym("h0b")],
          [
            sym("if"),
            [sym("!="), sym("shani"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_sha256_blocks_shani", sym("op"), [sym("ptr->i64"), sym("scratch")], 1n],
              [
                sym("call-void"),
                "rt_sha256_blocks_shani",
                [sym("ptr+"), sym("op"), 32n],
                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64n],
                1n
              ]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("op"), [sym("ptr->i64"), sym("scratch")], 1n],
              [
                sym("call-void"),
                "rt_w1d_sha256_blocks_scalar",
                [sym("ptr+"), sym("op"), 32n],
                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64n],
                1n
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("base"), sym("i64"), [sym("ptr->i64"), sym("scratch")]], [sym("wi"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("wi"), 128n],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("wi")]], 0n, 0n],
            [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 8n]]
          ]
        ],
        [sym("fence")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2n]]]
      ]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("let*"),
          [
            [
              sym("klen0"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("key")], 2n]], 8n]
            ],
            [sym("kcost"), sym("i64"), [sym("select"), [sym(">"), sym("klen0"), 64n], sym("klen0"), 0n]]
          ],
          [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 2n, [sym("shr"), sym("kcost"), 6n]]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 64n]],
          [sym("ok"), sym("i64"), [sym("-"), [sym("val->i64"), sym("key")], 2n]],
          [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8n]],
          [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
        ],
        [sym("tailcall"), "rt_w1d_hmac_sha256_init_raw", [sym("+"), sym("ok"), 16n], sym("klen"), sym("oo")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_hmac_sha256_init",
      [[sym("key"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("let*"),
          [
            [sym("hp0"), sym("i64"), [sym("hp-get")]],
            [sym("lim"), sym("i64"), [sym("hl-get")]],
            [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 88n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
              [sym("u<"), sym("nxt"), sym("hp0")],
              [sym("u>"), sym("nxt"), sym("lim")]
            ],
            [sym("tailcall"), "rt_w1d_hmac_sha256_init_slow", sym("key")]
          ],
          [sym("hp-set"), sym("nxt")],
          [
            sym("let*"),
            [
              [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
              [sym("ok"), sym("i64"), [sym("-"), sym("wk"), 2n]],
              [sym("klen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8n]]
            ],
            [sym("store"), sym("i64"), sym("op"), 0n, 22544n],
            [sym("store"), sym("i64"), sym("op"), 8n, 64n],
            [sym("store"), sym("i64"), sym("op"), 80n, 0n],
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
  return [
    [
      sym("routine"),
      "rt_w1d_hmac_sha256_mac_raw",
      [
        [sym("stp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("mlen"), sym("i64")],
        [sym("out_obj"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("scratch"), sym("ptr"), [sym("alloca"), 160n]],
          [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
          [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("stp")]],
          [
            sym("shani"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ],
          [sym("pos"), sym("i64"), 0n]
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
            sym("let"),
            [[sym("nblks"), sym("i64"), [sym("shr"), sym("mlen"), 6n]]],
            [
              sym("if"),
              [sym("!="), sym("shani"), 0n],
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
              [sym("store"), sym("i64"), sym("mblk"), 0n, [sym("load"), sym("i64"), sym("mptr"), 0n]],
              [sym("store"), sym("i64"), sym("mblk"), 8n, [sym("load"), sym("i64"), sym("mptr"), 8n]],
              [sym("store"), sym("i64"), sym("mblk"), 16n, [sym("load"), sym("i64"), sym("mptr"), 16n]],
              [sym("store"), sym("i64"), sym("mblk"), 24n, [sym("load"), sym("i64"), sym("mptr"), 24n]],
              [sym("store"), sym("i64"), sym("mblk"), 32n, [sym("load"), sym("i64"), sym("mptr"), 32n]],
              [sym("store"), sym("i64"), sym("mblk"), 40n, [sym("load"), sym("i64"), sym("mptr"), 40n]],
              [sym("store"), sym("i64"), sym("mblk"), 48n, [sym("load"), sym("i64"), sym("mptr"), 48n]],
              [sym("store"), sym("i64"), sym("mblk"), 56n, 0n],
              [
                sym("let"),
                [[sym("i"), sym("i64"), 56n]],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("rem")],
                  [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ],
              [sym("store"), sym("i8"), sym("mblk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]],
              [sym("store"), sym("i64"), sym("mblk"), 64n, 0n],
              [sym("store"), sym("i64"), sym("mblk"), 72n, 0n],
              [sym("store"), sym("i64"), sym("mblk"), 80n, 0n],
              [sym("store"), sym("i64"), sym("mblk"), 88n, 0n],
              [sym("store"), sym("i64"), sym("mblk"), 96n, 0n],
              [sym("store"), sym("i64"), sym("mblk"), 104n, 0n],
              [sym("store"), sym("i64"), sym("mblk"), 112n, 0n],
              [
                sym("store"),
                sym("i64"),
                sym("mblk"),
                120n,
                [sym("bswap64"), [sym("shl"), [sym("+"), 64n, sym("mlen")], 3n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("shani"), 0n],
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
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("i"), 8n], sym("rem")],
                [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("mptr"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
              ],
              [
                sym("let"),
                [[sym("z"), sym("i64"), sym("i")]],
                [
                  sym("while"),
                  [sym("<"), sym("z"), 56n],
                  [sym("store"), sym("i64"), sym("mblk"), sym("z"), 0n],
                  [sym("set!"), sym("z"), [sym("+"), sym("z"), 8n]]
                ]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("rem")],
                [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("mptr"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store"), sym("i8"), sym("mblk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]],
              [
                sym("store"),
                sym("i64"),
                sym("mblk"),
                56n,
                [sym("bswap64"), [sym("shl"), [sym("+"), 64n, sym("mlen")], 3n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("shani"), 0n],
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
          sym("if"),
          [sym("!="), sym("shani"), 0n],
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
          sym("let"),
          [[sym("base"), sym("i64"), [sym("ptr->i64"), sym("scratch")]], [sym("wi"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("wi"), 160n],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("wi")]], 0n, 0n],
            [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 8n]]
          ]
        ],
        [sym("fence")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2n]]]
      ]
    ]
  ];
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("call-void"),
          "rt_w1d_sb_charge",
          [
            sym("+"),
            2n,
            [
              sym("shr"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("msg")], 2n]], 8n],
              6n
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32n]],
          [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("state64")], 2n]],
          [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2n]],
          [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8n]],
          [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("state64")]],
          [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wm"), 7n], 2n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("let"),
          [
            [sym("os0"), sym("i64"), [sym("-"), sym("ws"), 2n]],
            [sym("om0"), sym("i64"), [sym("-"), sym("wm"), 2n]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8n], 64n],
            [sym("tailcall"), "rt_w1d_hmac_sha256_bad_st"]
          ],
          [
            sym("let*"),
            [
              [sym("hp0"), sym("i64"), [sym("hp-get")]],
              [sym("lim"), sym("i64"), [sym("hl-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              [sym("tailcall"), "rt_w1d_hmac_sha256_mac_slow", sym("state64"), sym("msg")]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [
                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]],
                [sym("mlen0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om0")], 8n]]
              ],
              [sym("store"), sym("i64"), sym("op"), 0n, 14352n],
              [sym("store"), sym("i64"), sym("op"), 8n, 32n],
              [sym("store"), sym("i64"), sym("op"), 48n, 0n],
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
      [[sym("bp"), sym("i64")], [sym("nblks"), sym("i64")], [sym("out_obj"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
          [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("out_obj"), 16n]]],
          [
            sym("shani"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ]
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
          sym("if"),
          [sym("!="), sym("shani"), 0n],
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [
          sym("call-void"),
          "rt_w1d_sb_charge",
          [
            sym("shr"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("blk")], 2n]], 8n],
            6n
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 32n]],
          [sym("ob"), sym("i64"), [sym("-"), [sym("val->i64"), sym("blk")], 2n]],
          [
            sym("nblks"),
            sym("i64"),
            [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8n], 6n]
          ],
          [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
        ],
        [sym("tailcall"), "rt_w1d_sha256_midstate_raw", [sym("+"), sym("ob"), 16n], sym("nblks"), sym("oo")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_sha256_midstate",
      [[sym("blk"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wb"), sym("i64"), [sym("val->i64"), sym("blk")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wb"), 7n], 2n],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("let*"),
          [
            [sym("ob"), sym("i64"), [sym("-"), sym("wb"), 2n]],
            [sym("blen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("blen"), 0n], [sym("!="), [sym("and"), sym("blen"), 63n], 0n]],
            [sym("tailcall"), "rt_w1d_sha256_mid_bad_blk"]
          ],
          [
            sym("let*"),
            [
              [sym("hp0"), sym("i64"), [sym("hp-get")]],
              [sym("lim"), sym("i64"), [sym("hl-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              [sym("tailcall"), "rt_w1d_sha256_midstate_slow", sym("blk")]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
              [sym("store"), sym("i64"), sym("op"), 0n, 14352n],
              [sym("store"), sym("i64"), sym("op"), 8n, 32n],
              [sym("store"), sym("i64"), sym("op"), 48n, 0n],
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
  return [
    [
      sym("routine"),
      "rt_w1d_sha256_from_mid_raw",
      [
        [sym("st_p"), sym("i64")],
        [sym("hdr_obj"), sym("i64")],
        [sym("mp_i64"), sym("i64")],
        [sym("mlen"), sym("i64")],
        [sym("pfx"), sym("i64")],
        [sym("out_obj"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("scratch"), sym("ptr"), [sym("alloca"), 160n]],
          [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32n]],
          [sym("sptr"), sym("ptr"), [sym("i64->ptr"), sym("st_p")]],
          [sym("hp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("hdr_obj"), 16n]]],
          [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hdr_obj")], 8n]],
          [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("mp_i64")]],
          [sym("olen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("out_obj")], 8n]],
          [sym("tot_tail"), sym("i64"), [sym("+"), sym("hlen"), sym("mlen")]],
          [
            sym("tot_bits_be"),
            sym("i64"),
            [sym("bswap64"), [sym("shl"), [sym("+"), sym("pfx"), sym("tot_tail")], 3n]]
          ],
          [
            sym("shani"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ],
          [sym("wipe_n"), sym("i64"), 96n]
        ],
        [sym("store"), sym("i64"), sym("scratch"), 0n, [sym("load"), sym("i64"), sym("sptr"), 0n]],
        [sym("store"), sym("i64"), sym("scratch"), 8n, [sym("load"), sym("i64"), sym("sptr"), 8n]],
        [sym("store"), sym("i64"), sym("scratch"), 16n, [sym("load"), sym("i64"), sym("sptr"), 16n]],
        [sym("store"), sym("i64"), sym("scratch"), 24n, [sym("load"), sym("i64"), sym("sptr"), 24n]],
        [
          sym("if"),
          [sym("<"), sym("tot_tail"), 56n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("mblk"), 0n, 0n],
            [sym("store"), sym("i64"), sym("mblk"), 8n, 0n],
            [sym("store"), sym("i64"), sym("mblk"), 16n, 0n],
            [sym("store"), sym("i64"), sym("mblk"), 24n, 0n],
            [sym("store"), sym("i64"), sym("mblk"), 32n, 0n],
            [sym("store"), sym("i64"), sym("mblk"), 40n, 0n],
            [sym("store"), sym("i64"), sym("mblk"), 48n, 0n],
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("i"), 8n], sym("hlen")],
                [sym("store"), sym("i64"), sym("mblk"), sym("i"), [sym("load"), sym("i64"), sym("hp"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("hlen")],
                [sym("store"), sym("i8"), sym("mblk"), sym("i"), [sym("load"), sym("i8"), sym("hp"), sym("i")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [
              sym("let"),
              [[sym("j"), sym("i64"), 0n], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("hlen")]]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("j"), 8n], sym("mlen")],
                [sym("store"), sym("i64"), sym("dst"), sym("j"), [sym("load"), sym("i64"), sym("mp"), sym("j")]],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
              ],
              [
                sym("while"),
                [sym("<"), sym("j"), sym("mlen")],
                [sym("store"), sym("i8"), sym("dst"), sym("j"), [sym("load"), sym("i8"), sym("mp"), sym("j")]],
                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
              ]
            ],
            [sym("store"), sym("i8"), sym("mblk"), sym("tot_tail"), [sym("trunc"), sym("i8"), 128n]],
            [sym("store"), sym("i64"), sym("mblk"), 56n, sym("tot_bits_be")],
            [
              sym("if"),
              [sym("!="), sym("shani"), 0n],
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
            sym("let"),
            [[sym("fill"), sym("i64"), 0n], [sym("hpos"), sym("i64"), 0n], [sym("mpos"), sym("i64"), 0n]],
            [sym("set!"), sym("wipe_n"), 160n],
            [
              sym("if"),
              [sym(">="), sym("hlen"), 64n],
              [
                sym("let"),
                [[sym("nb"), sym("i64"), [sym("shr"), sym("hlen"), 6n]]],
                [
                  sym("if"),
                  [sym("!="), sym("shani"), 0n],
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
                [sym("set!"), sym("hi"), [sym("+"), sym("hi"), 1n]]
              ],
              [sym("set!"), sym("fill"), sym("hrem")]
            ],
            [
              sym("if"),
              [sym(">"), sym("fill"), 0n],
              [
                sym("let"),
                [[sym("need"), sym("i64"), [sym("-"), 64n, sym("fill")]]],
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
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), sym("shani"), 0n],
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
                    [sym("set!"), sym("fill"), 0n],
                    [sym("set!"), sym("mpos"), sym("need")]
                  ],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), 0n], [sym("dst"), sym("ptr"), [sym("ptr+"), sym("mblk"), sym("fill")]]],
                    [
                      sym("while"),
                      [sym("<"), sym("k"), sym("mlen")],
                      [sym("store"), sym("i8"), sym("dst"), sym("k"), [sym("load"), sym("i8"), sym("mp"), sym("k")]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                    ],
                    [sym("set!"), sym("fill"), [sym("+"), sym("fill"), sym("mlen")]],
                    [sym("set!"), sym("mpos"), sym("mlen")]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), [sym("-"), sym("mlen"), sym("mpos")], 64n],
              [
                sym("let"),
                [[sym("nb"), sym("i64"), [sym("shr"), [sym("-"), sym("mlen"), sym("mpos")], 6n]]],
                [
                  sym("if"),
                  [sym("!="), sym("shani"), 0n],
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
                [sym("set!"), sym("mpos"), [sym("+"), sym("mpos"), [sym("shl"), sym("nb"), 6n]]]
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
                [sym("set!"), sym("mi"), [sym("+"), sym("mi"), 1n]]
              ],
              [sym("set!"), sym("fill"), [sym("+"), sym("fill"), sym("mrem")]]
            ],
            [sym("store"), sym("i8"), sym("mblk"), sym("fill"), [sym("trunc"), sym("i8"), 128n]],
            [
              sym("let"),
              [[sym("zi"), sym("i64"), [sym("+"), sym("fill"), 1n]]],
              [
                sym("if"),
                [sym(">="), sym("fill"), 56n],
                [
                  sym("progn"),
                  [
                    sym("while"),
                    [sym("<"), sym("zi"), 120n],
                    [sym("store"), sym("i8"), sym("mblk"), sym("zi"), [sym("trunc"), sym("i8"), 0n]],
                    [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 1n]]
                  ],
                  [sym("store"), sym("i64"), sym("mblk"), 120n, sym("tot_bits_be")],
                  [
                    sym("if"),
                    [sym("!="), sym("shani"), 0n],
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
                    [sym("store"), sym("i8"), sym("mblk"), sym("zi"), [sym("trunc"), sym("i8"), 0n]],
                    [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 1n]]
                  ],
                  [sym("store"), sym("i64"), sym("mblk"), 56n, sym("tot_bits_be")],
                  [
                    sym("if"),
                    [sym("!="), sym("shani"), 0n],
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
            [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 4n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("wi"), sym("olen")],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i32"),
                sym("mblk"),
                0n,
                [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
              ],
              [
                sym("let"),
                [[sym("bi"), sym("i64"), 0n], [sym("rem"), sym("i64"), [sym("-"), sym("olen"), sym("wi")]]],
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
                  [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("base"), sym("i64"), [sym("ptr->i64"), sym("scratch")]], [sym("zi"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("zi"), sym("wipe_n")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("zi")]], 0n, 0n],
            [sym("set!"), sym("zi"), [sym("+"), sym("zi"), 8n]]
          ]
        ],
        [sym("fence")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("out_obj"), 2n]]]
      ]
    ]
  ];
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("pfx"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("pfx_v")], 3n]],
          [sym("olen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("olen_v")], 3n]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("let"),
            [
              [
                sym("hl"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hdr")], 2n]], 8n]
              ],
              [
                sym("ml"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("msg")], 2n]], 8n]
              ]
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
            [sym("os"), sym("i64"), [sym("-"), [sym("val->i64"), sym("st32")], 2n]],
            [sym("oh"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hdr")], 2n]],
            [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2n]],
            [sym("ml"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8n]],
            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("st32")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hdr")]],
          [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pfx_v")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("olen_v")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wm"), 7n], 2n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wp"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wo"), 7n], 0n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("let*"),
          [
            [sym("os0"), sym("i64"), [sym("-"), sym("ws"), 2n]],
            [sym("oh0"), sym("i64"), [sym("-"), sym("wh"), 2n]],
            [sym("om0"), sym("i64"), [sym("-"), sym("wm"), 2n]],
            [sym("pfx"), sym("i64"), [sym("sar"), sym("wp"), 3n]],
            [sym("olen"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oh0")], 8n]],
            [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om0")], 8n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("os0")], 8n], 32n],
              [sym("<"), sym("pfx"), 0n],
              [sym("!="), [sym("and"), sym("pfx"), 63n], 0n],
              [sym(">"), sym("pfx"), 72057594037927936n],
              [sym("<"), sym("olen"), 1n],
              [sym(">"), sym("olen"), 32n],
              [sym(">"), [sym("+"), sym("hlen"), sym("mlen")], 536870912n]
            ],
            [sym("tailcall"), "rt_w1d_sha256_mid_bad_arg"]
          ],
          [
            sym("let*"),
            [
              [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("olen"), 24n], -8n]],
              [sym("hp0"), sym("i64"), [sym("hp-get")]],
              [sym("lim"), sym("i64"), [sym("hl-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), sym("totb")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              [
                sym("tailcall"),
                "rt_w1d_sha256_from_mid_slow",
                sym("st32"),
                sym("hdr"),
                sym("msg"),
                sym("pfx_v"),
                sym("olen_v")
              ]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
              [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 16n]],
              [sym("store"), sym("i64"), sym("op"), 8n, sym("olen")],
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n]],
          [sym("slen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("slen_v")], 3n]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("let"),
            [
              [
                sym("hl"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hdr")], 2n]], 8n]
              ]
            ],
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
            [sym("oh"), sym("i64"), [sym("-"), [sym("val->i64"), sym("hdr")], 2n]],
            [sym("od"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data")], 2n]],
            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hdr")]],
          [sym("wd"), sym("i64"), [sym("val->i64"), sym("data")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("off_v")]],
          [sym("wl"), sym("i64"), [sym("val->i64"), sym("slen_v")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wh"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wd"), 7n], 2n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_str_val"]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wo"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wl"), 7n], 0n]
          ],
          [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
          sym("let*"),
          [
            [sym("oh0"), sym("i64"), [sym("-"), sym("wh"), 2n]],
            [sym("od0"), sym("i64"), [sym("-"), sym("wd"), 2n]],
            [sym("off"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("slen"), sym("i64"), [sym("sar"), sym("wl"), 3n]],
            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oh0")], 8n]],
            [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("od0")], 8n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("off"), 0n],
              [sym("<"), sym("slen"), 0n],
              [sym(">"), sym("off"), sym("dlen")],
              [sym(">"), sym("slen"), [sym("-"), sym("dlen"), sym("off")]],
              [sym(">"), [sym("+"), sym("hlen"), sym("slen")], 536870912n]
            ],
            [sym("tailcall"), "rt_w1d_sha256_slice_bad_arg"]
          ],
          [
            sym("let*"),
            [
              [sym("hp0"), sym("i64"), [sym("hp-get")]],
              [sym("lim"), sym("i64"), [sym("hl-get")]],
              [sym("nxt"), sym("i64"), [sym("+"), sym("hp0"), 56n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n],
                [sym("u<"), sym("nxt"), sym("hp0")],
                [sym("u>"), sym("nxt"), sym("lim")]
              ],
              [sym("tailcall"), "rt_w1d_sha256_slice_slow", sym("hdr"), sym("data"), sym("off_v"), sym("slen_v")]
            ],
            [sym("hp-set"), sym("nxt")],
            [
              sym("let"),
              [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("hp0")]]],
              [sym("store"), sym("i64"), sym("op"), 0n, 14352n],
              [sym("store"), sym("i64"), sym("op"), 8n, 32n],
              [sym("store"), sym("i64"), sym("op"), 48n, 0n],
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

/** Complete keyed HMAC-SHA256 & SHA-256 midstate routine list merged into `xa-air-rt-w1d-routines`. */
export function xaAirRtW1dHmacRoutines(): unknown {
  return xaAirRtW1dConcat(
    [
      xaAirRtW1dHmacInitRawRoutine(),
      xaAirRtW1dHmacInitBuiltin(),
      xaAirRtW1dHmacMacRawRoutine(),
      xaAirRtW1dHmacMacBuiltin(),
      xaAirRtW1dSha256MidstateRoutines(),
      xaAirRtW1dSha256FromMidRawRoutine(),
      xaAirRtW1dSha256FromMidBuiltin(),
      xaAirRtW1dSha256SliceBuiltin()
    ]
  );
}

