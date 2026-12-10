// [Alien pure view (ts) | 12 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Static data for AES-256-GCM-SIV and the lazily mapped non-moving SecretSlot table. */
export function xaAirRtW1dSivData(): unknown {
  return [
    [
      sym("data"),
      "rt_d_sslot_hdr",
      "raw",
      [
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n,
        0n
      ]
    ],
    [
      sym("data"),
      "rt_d_sslot_bad",
      "string",
      "secret-slot: invalid handle, length, algorithm, or table full\n"
    ]
  ];
}

// local
function xaAirRtW1dSivCore(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_siv_rev16",
      [[sym("src"), sym("i64")], [sym("dst"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]], [sym("i"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("i"), 16n],
          [
            sym("store"),
            sym("i8"),
            sym("dst"),
            sym("i"),
            [sym("load"), sym("i8"), sym("sp"), [sym("-"), 15n, sym("i")]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_siv_mulx_ghash",
      [[sym("h"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("lsb"),
            sym("i64"),
            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), 15n]], 1n]
          ],
          [sym("mask"), sym("i64"), [sym("-"), 0n, sym("lsb")]],
          [sym("i"), sym("i64"), 15n]
        ],
        [
          sym("while"),
          [sym(">"), sym("i"), 0n],
          [
            sym("let"),
            [
              [sym("cur"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), sym("i")]]],
              [
                sym("prev"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), [sym("-"), sym("i"), 1n]]]
              ]
            ],
            [
              sym("store"),
              sym("i8"),
              sym("h"),
              sym("i"),
              [
                sym("trunc"),
                sym("i8"),
                [sym("or"), [sym("shr"), sym("cur"), 1n], [sym("shl"), [sym("and"), sym("prev"), 1n], 7n]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("-"), sym("i"), 1n]]
        ],
        [
          sym("let"),
          [
            [
              sym("b0"),
              sym("i64"),
              [sym("shr"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("h"), 0n]], 1n]
            ]
          ],
          [
            sym("store"),
            sym("i8"),
            sym("h"),
            0n,
            [sym("trunc"), sym("i8"), [sym("xor"), sym("b0"), [sym("and"), 225n, sym("mask")]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_siv_pv_buf",
      [[sym("acc"), sym("ptr")], [sym("h"), sym("ptr")], [sym("p"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("blk"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("rev"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("off"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("off"), 16n], sym("n")],
          [sym("call-void"), "rt_w1d_siv_rev16", [sym("+"), sym("p"), sym("off")], sym("rev")],
          [
            sym("store"),
            sym("i64"),
            sym("acc"),
            0n,
            [
              sym("xor"),
              [sym("load"), sym("i64"), sym("acc"), 0n],
              [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 0n]]
            ]
          ],
          [
            sym("store"),
            sym("i64"),
            sym("acc"),
            8n,
            [
              sym("xor"),
              [sym("load"), sym("i64"), sym("acc"), 8n],
              [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 8n]]
            ]
          ],
          [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("acc"), sym("h")],
          [sym("set!"), sym("off"), [sym("+"), sym("off"), 16n]]
        ],
        [
          sym("if"),
          [sym("<"), sym("off"), sym("n")],
          [
            sym("let"),
            [[sym("rem"), sym("i64"), [sym("-"), sym("n"), sym("off")]]],
            [sym("store"), sym("i64"), sym("blk"), 0n, 0n],
            [sym("store"), sym("i64"), sym("blk"), 8n, 0n],
            [sym("memcpy"), sym("blk"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("off")]], sym("rem")],
            [sym("call-void"), "rt_w1d_siv_rev16", [sym("ptr->i64"), sym("blk")], sym("rev")],
            [
              sym("store"),
              sym("i64"),
              sym("acc"),
              0n,
              [
                sym("xor"),
                [sym("load"), sym("i64"), sym("acc"), 0n],
                [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 0n]]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("acc"),
              8n,
              [
                sym("xor"),
                [sym("load"), sym("i64"), sym("acc"), 8n],
                [sym("bswap64"), [sym("load"), sym("i64"), sym("rev"), 8n]]
              ]
            ],
            [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("acc"), sym("h")]
          ]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rev"), 16n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_siv_ctr_sw",
      [
        [sym("rk"), sym("ptr")],
        [sym("ctr"), sym("ptr")],
        [sym("ip"), sym("i64")],
        [sym("ilen"), sym("i64")],
        [sym("op"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ks"), sym("ptr"), [sym("alloca"), 16n]], [sym("off"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("off"), sym("ilen")],
          [
            sym("call-void"),
            "rt_w1d_aes_enc_sw",
            sym("rk"),
            14n,
            [sym("ptr->i64"), sym("ctr")],
            [sym("ptr->i64"), sym("ks")]
          ],
          [
            sym("let"),
            [
              [
                sym("c32"),
                sym("i64"),
                [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("ctr"), 0n]], 1n]
              ]
            ],
            [sym("store"), sym("i32"), sym("ctr"), 0n, [sym("trunc"), sym("i32"), sym("c32")]]
          ],
          [
            sym("let"),
            [[sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("off")]], [sym("k"), sym("i64"), 0n]],
            [sym("if"), [sym(">"), sym("rem"), 16n], [sym("set!"), sym("rem"), 16n]],
            [
              sym("while"),
              [sym("<"), sym("k"), sym("rem")],
              [
                sym("let"),
                [
                  [
                    sym("b"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i8"),
                          [sym("i64->ptr"), [sym("+"), sym("ip"), [sym("+"), sym("off"), sym("k")]]],
                          0n
                        ]
                      ],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ks"), sym("k")]]
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), [sym("+"), sym("op"), [sym("+"), sym("off"), sym("k")]]],
                  0n,
                  [sym("trunc"), sym("i8"), sym("b")]
                ]
              ],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
            ]
          ],
          [sym("set!"), sym("off"), [sym("+"), sym("off"), 16n]]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ks"), 16n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_siv_tag_sw",
      [
        [sym("h"), sym("ptr")],
        [sym("rk"), sym("ptr")],
        [sym("np"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("alen"), sym("i64")],
        [sym("pp"), sym("i64")],
        [sym("plen"), sym("i64")],
        [sym("out_tag"), sym("ptr")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("acc"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("accb"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("lblk"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("s"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [sym("store"), sym("i64"), sym("acc"), 0n, 0n],
        [sym("store"), sym("i64"), sym("acc"), 8n, 0n],
        [sym("call-void"), "rt_w1d_siv_pv_buf", sym("acc"), sym("h"), sym("ap"), sym("alen")],
        [sym("call-void"), "rt_w1d_siv_pv_buf", sym("acc"), sym("h"), sym("pp"), sym("plen")],
        [sym("store"), sym("i64"), sym("lblk"), 0n, [sym("shl"), sym("alen"), 3n]],
        [sym("store"), sym("i64"), sym("lblk"), 8n, [sym("shl"), sym("plen"), 3n]],
        [sym("call-void"), "rt_w1d_siv_pv_buf", sym("acc"), sym("h"), [sym("ptr->i64"), sym("lblk")], 16n],
        [
          sym("store"),
          sym("i64"),
          sym("accb"),
          0n,
          [sym("bswap64"), [sym("load"), sym("i64"), sym("acc"), 0n]]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("accb"),
          8n,
          [sym("bswap64"), [sym("load"), sym("i64"), sym("acc"), 8n]]
        ],
        [sym("call-void"), "rt_w1d_siv_rev16", [sym("ptr->i64"), sym("accb")], sym("s")],
        [
          sym("store"),
          sym("i64"),
          sym("s"),
          0n,
          [
            sym("xor"),
            [sym("load"), sym("i64"), sym("s"), 0n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("np")], 0n]
          ]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("s"),
          8n,
          [
            sym("trunc"),
            sym("i32"),
            [
              sym("xor"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("s"), 8n]],
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("np")], 8n]]
            ]
          ]
        ],
        [
          sym("store"),
          sym("i8"),
          sym("s"),
          15n,
          [
            sym("trunc"),
            sym("i8"),
            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("s"), 15n]], 127n]
          ]
        ],
        [
          sym("call-void"),
          "rt_w1d_aes_enc_sw",
          sym("rk"),
          14n,
          [sym("ptr->i64"), sym("s")],
          [sym("ptr->i64"), sym("out_tag")]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("acc"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("accb"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("lblk"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("s"), 16n]
      ]
    ]
  ];
}

// local
function xaAirRtW1dSivDrivers(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_aes256_gcm_siv_sw",
      [[sym("ctx"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 0n]],
          [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 8n]],
          [sym("ap"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 16n]],
          [sym("alen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 24n]],
          [sym("ip"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 32n]],
          [sym("ilen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40n]],
          [sym("op"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48n]],
          [sym("tagp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 56n]],
          [sym("isdec"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 64n]],
          [sym("rk"), sym("ptr"), [sym("alloca"), 240n]],
          [sym("blk"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("tmp"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("akey"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("ekey"), sym("ptr"), [sym("alloca"), 32n]],
          [sym("h"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("ctr"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("etag"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("bi"), sym("i64"), 0n],
          [sym("ok"), sym("i64"), 1n]
        ],
        [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")],
        [sym("memcpy"), [sym("ptr+"), sym("blk"), 4n], [sym("i64->ptr"), sym("np")], 12n],
        [
          sym("while"),
          [sym("<"), sym("bi"), 6n],
          [sym("store"), sym("i32"), sym("blk"), 0n, [sym("trunc"), sym("i32"), sym("bi")]],
          [
            sym("call-void"),
            "rt_w1d_aes_enc_sw",
            sym("rk"),
            14n,
            [sym("ptr->i64"), sym("blk")],
            [sym("ptr->i64"), sym("tmp")]
          ],
          [
            sym("if"),
            [sym("<"), sym("bi"), 2n],
            [
              sym("store"),
              sym("i64"),
              sym("akey"),
              [sym("shl"), sym("bi"), 3n],
              [sym("load"), sym("i64"), sym("tmp"), 0n]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("ekey"),
              [sym("shl"), [sym("-"), sym("bi"), 2n], 3n],
              [sym("load"), sym("i64"), sym("tmp"), 0n]
            ]
          ],
          [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1n]]
        ],
        [sym("call-void"), "rt_w1d_aes256_expand_sw", [sym("ptr->i64"), sym("ekey")], sym("rk")],
        [sym("call-void"), "rt_w1d_siv_rev16", [sym("ptr->i64"), sym("akey")], sym("h")],
        [sym("call-void"), "rt_w1d_siv_mulx_ghash", sym("h")],
        [sym("store"), sym("i64"), sym("h"), 0n, [sym("bswap64"), [sym("load"), sym("i64"), sym("h"), 0n]]],
        [sym("store"), sym("i64"), sym("h"), 8n, [sym("bswap64"), [sym("load"), sym("i64"), sym("h"), 8n]]],
        [
          sym("if"),
          [sym("=="), sym("isdec"), 0n],
          [
            sym("progn"),
            [
              sym("call-void"),
              "rt_w1d_siv_tag_sw",
              sym("h"),
              sym("rk"),
              sym("np"),
              sym("ap"),
              sym("alen"),
              sym("ip"),
              sym("ilen"),
              sym("etag")
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("tagp")], sym("etag"), 16n],
            [sym("memcpy"), sym("ctr"), sym("etag"), 16n],
            [
              sym("store"),
              sym("i8"),
              sym("ctr"),
              15n,
              [
                sym("trunc"),
                sym("i8"),
                [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ctr"), 15n]], 128n]
              ]
            ],
            [sym("call-void"), "rt_w1d_siv_ctr_sw", sym("rk"), sym("ctr"), sym("ip"), sym("ilen"), sym("op")]
          ],
          [
            sym("progn"),
            [sym("memcpy"), sym("ctr"), [sym("i64->ptr"), sym("tagp")], 16n],
            [
              sym("store"),
              sym("i8"),
              sym("ctr"),
              15n,
              [
                sym("trunc"),
                sym("i8"),
                [sym("or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ctr"), 15n]], 128n]
              ]
            ],
            [sym("call-void"), "rt_w1d_siv_ctr_sw", sym("rk"), sym("ctr"), sym("ip"), sym("ilen"), sym("op")],
            [
              sym("call-void"),
              "rt_w1d_siv_tag_sw",
              sym("h"),
              sym("rk"),
              sym("np"),
              sym("ap"),
              sym("alen"),
              sym("op"),
              sym("ilen"),
              sym("etag")
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_aead_tag_eq", [sym("ptr->i64"), sym("etag")], sym("tagp")], 1n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [sym(">"), sym("ilen"), 0n],
                  [sym("memset"), [sym("i64->ptr"), sym("op")], [sym("trunc"), sym("i8"), 0n], sym("ilen")]
                ],
                [sym("set!"), sym("ok"), 0n]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 240n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("akey"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ekey"), 32n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("h"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ctr"), 16n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("etag"), 16n],
        [sym("ret"), sym("ok")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes256_gcm_siv_run",
      [
        [sym("kp"), sym("i64")],
        [sym("np"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("alen"), sym("i64")],
        [sym("ip"), sym("i64")],
        [sym("ilen"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("tagp"), sym("i64")],
        [sym("isdec"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("flags"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
          [sym("ctx"), sym("ptr"), [sym("alloca"), 80n]]
        ],
        [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
        [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
        [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ap")],
        [sym("store"), sym("i64"), sym("ctx"), 24n, sym("alen")],
        [sym("store"), sym("i64"), sym("ctx"), 32n, sym("ip")],
        [sym("store"), sym("i64"), sym("ctx"), 40n, sym("ilen")],
        [sym("store"), sym("i64"), sym("ctx"), 48n, sym("op")],
        [sym("store"), sym("i64"), sym("ctx"), 56n, sym("tagp")],
        [sym("store"), sym("i64"), sym("ctx"), 64n, sym("isdec")],
        [sym("store"), sym("i64"), sym("ctx"), 72n, sym("flags")],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("flags"), 2n], 0n],
          [
            sym("let"),
            [[sym("r"), sym("i64"), [sym("call"), "rt_aead_aes256_gcm_siv_hw", [sym("ptr->i64"), sym("ctx")]]]],
            [sym("if"), [sym(">="), sym("r"), 0n], [sym("ret"), sym("r")]]
          ]
        ],
        [sym("ret"), [sym("call"), "rt_w1d_aes256_gcm_siv_sw", sym("ctx")]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_aes256_gcm_siv_seal",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("pt"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pt")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wn"), 7n], 2n],
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("wa"), 7n], 2n],
                [sym("!="), [sym("and"), sym("wp"), 7n], 2n]
              ]
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n], 32n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2n]], 8n], 12n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("alen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n]
            ],
            [
              sym("plen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym(">"), sym("plen"), 68719476736n], [sym(">"), sym("alen"), 68719476736n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 1n, [sym("shr"), [sym("+"), sym("alen"), sym("plen")], 4n]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("plen"), 16n]]],
              [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]]
            ],
            [
              sym("call"),
              "rt_w1d_aes256_gcm_siv_run",
              [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n],
              [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n],
              [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n],
              sym("alen"),
              [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2n], 16n],
              sym("plen"),
              sym("op"),
              [sym("+"), sym("op"), sym("plen")],
              0n
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_aes256_gcm_siv_open",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("ct"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
          [sym("wc"), sym("i64"), [sym("val->i64"), sym("ct")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wn"), 7n], 2n],
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("wa"), 7n], 2n],
                [sym("!="), [sym("and"), sym("wc"), 7n], 2n]
              ]
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n], 32n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2n]], 8n], 12n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("alen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n]
            ],
            [
              sym("clen0"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wc"), 2n]], 8n]
            ]
          ],
          [sym("if"), [sym("<"), sym("clen0"), 16n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16n]]],
            [
              sym("if"),
              [sym("or"), [sym(">"), sym("clen"), 68719476736n], [sym(">"), sym("alen"), 68719476736n]],
              [sym("ret"), [null]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [sym("+"), 1n, [sym("shr"), [sym("+"), sym("alen"), sym("clen")], 4n]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("clen")]],
                [sym("cp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ct")], 2n], 16n]],
                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
                [
                  sym("ok"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1d_aes256_gcm_siv_run",
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n],
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n],
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n],
                    sym("alen"),
                    sym("cp"),
                    sym("clen"),
                    sym("op"),
                    [sym("+"), sym("cp"), sym("clen")],
                    1n
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("ok"), 1n], [sym("ret"), sym("out")], [sym("ret"), [null]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

// local
function xaAirRtW1dSslotCore(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sslot_hdr",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noinline")],
      [sym("ret"), [sym("val->i64"), [sym("data"), "rt_d_sslot_hdr"]]]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_lock",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("wasm32"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]]],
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
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_unlock",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("wasm32"), [sym("ret")]],
        [
          sym("portable"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]], 0n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_table",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
          [sym("tbl"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 8n]]
        ],
        [sym("if"), [sym("!="), sym("tbl"), 0n], [sym("ret"), sym("tbl")]],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", 524288n]]],
          [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
          [sym("call"), "rt_pal_madvise", sym("m"), 524288n, 16n],
          [sym("call"), "rt_pal_madvise", sym("m"), 524288n, 18n],
          [sym("store"), sym("i64"), sym("hdr"), 8n, sym("m")],
          [sym("store"), sym("i64"), sym("hdr"), 16n, 1n],
          [sym("store"), sym("i64"), sym("hdr"), 24n, 0n],
          [sym("ret"), sym("m")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_alloc_copy",
      [[sym("src"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("call-void"), "rt_w1d_sslot_lock"],
      [
        sym("let*"),
        [
          [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
          [sym("tbl"), sym("i64"), [sym("call"), "rt_w1d_sslot_table"]],
          [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 24n]],
          [sym("k"), sym("i64"), 0n],
          [sym("h"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("!="), sym("tbl"), 0n],
          [
            sym("while"),
            [sym("<"), sym("k"), 4096n],
            [
              sym("let*"),
              [
                [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("cur"), sym("k")], 4095n]],
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7n]]]]
              ],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], 0n],
                [
                  sym("let"),
                  [[sym("g"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 16n]]],
                  [sym("store"), sym("i64"), sym("hdr"), 16n, [sym("+"), sym("g"), 1n]],
                  [sym("store"), sym("i64"), sym("hdr"), 24n, [sym("and"), [sym("+"), sym("idx"), 1n], 4095n]],
                  [sym("store"), sym("i64"), sym("sp"), 0n, sym("g")],
                  [sym("store"), sym("i64"), sym("sp"), 8n, sym("n")],
                  [sym("memcpy"), [sym("ptr+"), sym("sp"), 16n], [sym("i64->ptr"), sym("src")], sym("n")],
                  [sym("set!"), sym("h"), [sym("or"), [sym("shl"), sym("g"), 12n], sym("idx")]],
                  [sym("set!"), sym("k"), 4096n]
                ],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_w1d_sslot_unlock"],
        [sym("ret"), sym("h")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_read",
      [[sym("h"), sym("i64")], [sym("dst"), sym("ptr")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("h"), 0n], [sym("ret"), -1n]],
      [
        sym("let"),
        [
          [sym("idx"), sym("i64"), [sym("and"), sym("h"), 4095n]],
          [sym("gen"), sym("i64"), [sym("shr"), sym("h"), 12n]],
          [sym("n"), sym("i64"), -1n]
        ],
        [
          sym("if"),
          [sym("or"), [sym(">="), sym("idx"), 4096n], [sym("<="), sym("gen"), 0n]],
          [sym("ret"), -1n]
        ],
        [sym("call-void"), "rt_w1d_sslot_lock"],
        [
          sym("let"),
          [
            [
              sym("tbl"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("tbl"), 0n],
            [
              sym("let"),
              [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7n]]]]],
              [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("gen")],
                [
                  sym("progn"),
                  [sym("set!"), sym("n"), [sym("load"), sym("i64"), sym("sp"), 8n]],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("n"), 1n], [sym("<="), sym("n"), 96n]],
                    [sym("memcpy"), sym("dst"), [sym("ptr+"), sym("sp"), 16n], sym("n")],
                    [sym("set!"), sym("n"), -1n]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_w1d_sslot_unlock"],
        [sym("ret"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_hmac_raw",
      [
        [sym("alg"), sym("i64")],
        [sym("kp"), sym("i64")],
        [sym("klen"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("mlen"), sym("i64")],
        [sym("op"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("alg"), 1n],
        [
          sym("progn"),
          [sym("call-void"), "rt_hmac_sha256_raw", sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")],
          [sym("ret"), 32n]
        ]
      ],
      [
        sym("let"),
        [
          [sym("olen"), sym("i64"), [sym("if"), [sym("=="), sym("alg"), 2n], 48n, 64n]],
          [sym("kblk"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("ipad"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("opad"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("inner"), sym("ptr"), [sym("alloca"), 64n]],
          [sym("obuf"), sym("ptr"), [sym("alloca"), 192n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [sym("memset"), sym("kblk"), [sym("trunc"), sym("i8"), 0n], 128n],
        [
          sym("if"),
          [sym(">"), sym("klen"), 128n],
          [
            sym("call-void"),
            "rt_w1d_sha512_raw",
            sym("kp"),
            sym("klen"),
            [sym("ptr->i64"), sym("kblk")],
            sym("olen")
          ],
          [sym("memcpy"), sym("kblk"), [sym("i64->ptr"), sym("kp")], sym("klen")]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 128n],
          [
            sym("let"),
            [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("kblk"), sym("i")]]]],
            [
              sym("store"),
              sym("i8"),
              sym("ipad"),
              sym("i"),
              [sym("trunc"), sym("i8"), [sym("xor"), sym("b"), 54n]]
            ],
            [
              sym("store"),
              sym("i8"),
              sym("opad"),
              sym("i"),
              [sym("trunc"), sym("i8"), [sym("xor"), sym("b"), 92n]]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("let*"),
          [
            [sym("ilen"), sym("i64"), [sym("+"), 128n, sym("mlen")]],
            [
              sym("ibuf"),
              sym("i64"),
              [
                sym("if"),
                [sym("<="), sym("ilen"), 512n],
                [sym("ptr->i64"), [sym("alloca"), 512n]],
                [sym("call"), "rt_pal_mmap_anon", [sym("and"), [sym("+"), sym("ilen"), 4095n], -4096n]]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("ibuf"), 0n], [sym("u>"), sym("ibuf"), -4096n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kblk"), 128n],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ipad"), 128n],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("opad"), 128n],
              [sym("ret"), 0n]
            ]
          ],
          [sym("memcpy"), [sym("i64->ptr"), sym("ibuf")], sym("ipad"), 128n],
          [
            sym("if"),
            [sym(">"), sym("mlen"), 0n],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("ibuf"), 128n]],
              [sym("i64->ptr"), sym("mp")],
              sym("mlen")
            ]
          ],
          [
            sym("call-void"),
            "rt_w1d_sha512_raw",
            sym("ibuf"),
            sym("ilen"),
            [sym("ptr->i64"), sym("inner")],
            sym("olen")
          ],
          [
            sym("call-void"),
            "rt_w1d_aead_zero_buf",
            [sym("i64->ptr"), sym("ibuf")],
            [sym("and"), [sym("+"), sym("ilen"), 7n], -8n]
          ],
          [
            sym("if"),
            [sym(">"), sym("ilen"), 512n],
            [sym("call"), "rt_pal_munmap", sym("ibuf"), [sym("and"), [sym("+"), sym("ilen"), 4095n], -4096n]]
          ]
        ],
        [sym("memcpy"), sym("obuf"), sym("opad"), 128n],
        [sym("memcpy"), [sym("ptr+"), sym("obuf"), 128n], sym("inner"), sym("olen")],
        [
          sym("call-void"),
          "rt_w1d_sha512_raw",
          [sym("ptr->i64"), sym("obuf")],
          [sym("+"), 128n, sym("olen")],
          sym("op"),
          sym("olen")
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kblk"), 128n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ipad"), 128n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("opad"), 128n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("inner"), 64n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("obuf"), 192n],
        [sym("ret"), sym("olen")]
      ]
    ]
  ];
}

// local
function xaAirRtW1dSslotBuiltins(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_secret_slot_from_bytes",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("ws"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("n"), 1n], [sym(">"), sym("n"), 96n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("h"),
                sym("i64"),
                [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("+"), [sym("-"), sym("ws"), 2n], 16n], sym("n")]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("h"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3n]]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_random",
      [[sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("call-void"), "rt_w1s_chk_cap", 2n],
      [
        sym("let"),
        [[sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wn"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [[sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("n"), 1n], [sym(">"), sym("n"), 96n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [[sym("buf"), sym("ptr"), [sym("alloca"), 96n]], [sym("off"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("off"), sym("n")],
              [
                sym("let"),
                [
                  [
                    sym("got"),
                    sym("i64"),
                    [
                      sym("sys"),
                      sym("getrandom"),
                      [sym("+"), [sym("ptr->i64"), sym("buf")], sym("off")],
                      [sym("-"), sym("n"), sym("off")],
                      0n
                    ]
                  ]
                ],
                [sym("if"), [sym("=="), sym("got"), -4n], [sym("continue")]],
                [
                  sym("if"),
                  [sym("<="), sym("got"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("buf"), 96n],
                    [sym("call-void"), "rt_w1s_io_err"],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("got")]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("h"),
                  sym("i64"),
                  [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("ptr->i64"), sym("buf")], sym("n")]
                ]
              ],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("buf"), 96n],
              [
                sym("if"),
                [sym("=="), sym("h"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("h"), 3n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_len",
      [[sym("hv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wh"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("tmp"), sym("ptr"), [sym("alloca"), 96n]],
            [sym("n"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("wh"), 3n], sym("tmp")]]
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 96n],
          [
            sym("if"),
            [sym("<"), sym("n"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_wipe",
      [[sym("hv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wh"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3n]],
            [sym("idx"), sym("i64"), [sym("and"), sym("h"), 4095n]],
            [sym("gen"), sym("i64"), [sym("shr"), sym("h"), 12n]],
            [sym("wiped"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("and"), [sym(">"), sym("h"), 0n], [sym("<"), sym("idx"), 4096n], [sym(">"), sym("gen"), 0n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_sslot_lock"],
              [
                sym("let*"),
                [
                  [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
                  [sym("tbl"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("tbl"), 0n],
                  [
                    sym("let"),
                    [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7n]]]]],
                    [
                      sym("if"),
                      [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("gen")],
                      [
                        sym("progn"),
                        [sym("call-void"), "rt_w1d_aead_zero_buf", [sym("ptr+"), sym("sp"), 16n], 96n],
                        [sym("store-rel"), sym("i64"), sym("sp"), 8n, 0n],
                        [sym("store-rel"), sym("i64"), sym("sp"), 0n, 0n],
                        [sym("fence")],
                        [sym("set!"), sym("wiped"), 1n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("ctbl"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 32n]]],
                  [
                    sym("if"),
                    [sym("!="), sym("ctbl"), 0n],
                    [
                      sym("let"),
                      [[sym("k"), sym("i64"), 0n]],
                      [
                        sym("while"),
                        [sym("<"), sym("k"), 4n],
                        [
                          sym("let"),
                          [
                            [
                              sym("ep"),
                              sym("ptr"),
                              [
                                sym("i64->ptr"),
                                [sym("+"), sym("ctbl"), [sym("shl"), [sym("and"), [sym("+"), sym("h"), sym("k")], 31n], 11n]]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), sym("ep"), 0n], sym("h")],
                            [
                              sym("progn"),
                              [sym("store-rel"), sym("i64"), sym("ep"), 0n, 0n],
                              [sym("store-rel"), sym("i64"), sym("ep"), 16n, 0n],
                              [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), sym("ep"), 32n], 0n],
                                [sym("progn"), [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ep"), 2048n], [sym("fence")]]
                              ]
                            ]
                          ]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-void"), "rt_w1d_sslot_unlock"]
            ]
          ],
          [sym("if"), [sym("=="), sym("wiped"), 1n], [sym("ret"), [sym("true")]], [sym("ret"), [null]]]
        ]
      ]
    ]
  ];
}

/** Pre-expanded MADV_DONTDUMP | MADV_WIPEONFORK AES-GCM cache (32 x 2048 B = 64 KiB) + exact byte-length DSE-immune wipe. */
// local
function xaAirRtW1dSslotGcmCache(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sslot_gcm_has_cache",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("impl"), [sym("x86-64-linux"), [sym("ret"), 1n]], [sym("portable"), [sym("ret"), 0n]]]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_zero_bytes",
      [[sym("p"), sym("ptr")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("n8"), sym("i64"), [sym("and"), sym("n"), -8n]],
          [sym("base"), sym("i64"), [sym("ptr->i64"), sym("p")]]
        ],
        [
          sym("if"),
          [sym(">"), sym("n8"), 0n],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("p"), sym("n8")]
        ],
        [
          sym("let"),
          [[sym("i"), sym("i64"), sym("n8")]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("store-rel"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("base"), sym("i")]],
              0n,
              [sym("trunc"), sym("i8"), 0n]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("fence")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_gcm_table",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
          [sym("ctbl"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 32n]]
        ],
        [sym("if"), [sym("!="), sym("ctbl"), 0n], [sym("ret"), sym("ctbl")]],
        [
          sym("let"),
          [[sym("m"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", 65536n]]],
          [sym("if"), [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]], [sym("ret"), 0n]],
          [sym("call"), "rt_pal_madvise", sym("m"), 65536n, 16n],
          [sym("call"), "rt_pal_madvise", sym("m"), 65536n, 18n],
          [sym("store"), sym("i64"), sym("hdr"), 32n, sym("m")],
          [sym("ret"), sym("m")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_gcm_acquire",
      [
        [sym("h"), sym("i64")],
        [sym("alg"), sym("i64")],
        [sym("fl"), sym("i64")],
        [sym("kbuf"), sym("ptr")],
        [sym("info"), sym("ptr")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("store"), sym("i64"), sym("info"), 0n, 0n],
      [sym("store"), sym("i64"), sym("info"), 8n, 0n],
      [sym("if"), [sym("<="), sym("h"), 0n], [sym("ret"), -1n]],
      [
        sym("let"),
        [
          [sym("idx"), sym("i64"), [sym("and"), sym("h"), 4095n]],
          [sym("gen"), sym("i64"), [sym("shr"), sym("h"), 12n]],
          [sym("wantk"), sym("i64"), [sym("if"), [sym("=="), sym("alg"), 1n], 16n, 32n]],
          [sym("ok"), sym("i64"), -1n]
        ],
        [
          sym("if"),
          [sym("or"), [sym(">="), sym("idx"), 4096n], [sym("<="), sym("gen"), 0n]],
          [sym("ret"), -1n]
        ],
        [sym("call-void"), "rt_w1d_sslot_lock"],
        [
          sym("let*"),
          [
            [sym("hdr"), sym("ptr"), [sym("i64->ptr"), [sym("call"), "rt_w1d_sslot_hdr"]]],
            [sym("tbl"), sym("i64"), [sym("load"), sym("i64"), sym("hdr"), 8n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("tbl"), 0n],
            [
              sym("let"),
              [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 7n]]]]],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0n], sym("gen")],
                  [sym("=="), [sym("load"), sym("i64"), sym("sp"), 8n], sym("wantk")]
                ],
                [
                  sym("progn"),
                  [sym("set!"), sym("ok"), sym("wantk")],
                  [
                    sym("let"),
                    [[sym("handled"), sym("i64"), 0n]],
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), [sym("call"), "rt_w1d_sslot_gcm_has_cache"], 0n],
                        [sym("!="), [sym("and"), sym("fl"), 2n], 0n]
                      ],
                      [
                        sym("let"),
                        [[sym("ctbl"), sym("i64"), [sym("call"), "rt_w1d_sslot_gcm_table"]]],
                        [
                          sym("if"),
                          [sym("!="), sym("ctbl"), 0n],
                          [
                            sym("let"),
                            [[sym("k"), sym("i64"), 0n], [sym("free_ep"), sym("i64"), 0n], [sym("evict_ep"), sym("i64"), 0n]],
                            [
                              sym("while"),
                              [sym("<"), sym("k"), 4n],
                              [
                                sym("let*"),
                                [
                                  [
                                    sym("ep"),
                                    sym("i64"),
                                    [sym("+"), sym("ctbl"), [sym("shl"), [sym("and"), [sym("+"), sym("h"), sym("k")], 31n], 11n]]
                                  ],
                                  [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]],
                                  [sym("eh"), sym("i64"), [sym("load"), sym("i64"), sym("e"), 0n]]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("=="), sym("eh"), sym("h")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("e"), 8n], sym("alg")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("e"), 24n], sym("fl")]
                                  ],
                                  [
                                    sym("let"),
                                    [[sym("st"), sym("i64"), [sym("load"), sym("i64"), sym("e"), 16n]]],
                                    [
                                      sym("if"),
                                      [sym("=="), sym("st"), 2n],
                                      [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), sym("e"), 32n, [sym("+"), [sym("load"), sym("i64"), sym("e"), 32n], 1n]],
                                        [sym("store"), sym("i64"), sym("info"), 0n, sym("ep")],
                                        [sym("store"), sym("i64"), sym("info"), 8n, 2n],
                                        [sym("set!"), sym("handled"), 1n],
                                        [sym("set!"), sym("k"), 4n]
                                      ],
                                      [
                                        sym("if"),
                                        [sym("=="), sym("st"), 1n],
                                        [sym("progn"), [sym("set!"), sym("handled"), 2n], [sym("set!"), sym("k"), 4n]]
                                      ]
                                    ]
                                  ],
                                  [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("e"), 32n], 0n],
                                    [
                                      sym("if"),
                                      [sym("and"), [sym("=="), sym("eh"), 0n], [sym("=="), sym("free_ep"), 0n]],
                                      [sym("set!"), sym("free_ep"), sym("ep")],
                                      [sym("if"), [sym("=="), sym("evict_ep"), 0n], [sym("set!"), sym("evict_ep"), sym("ep")]]
                                    ]
                                  ]
                                ]
                              ],
                              [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("handled"), 0n],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("tgt"),
                                    sym("i64"),
                                    [sym("if"), [sym("!="), sym("free_ep"), 0n], sym("free_ep"), sym("evict_ep")]
                                  ]
                                ],
                                [
                                  sym("if"),
                                  [sym("!="), sym("tgt"), 0n],
                                  [
                                    sym("let"),
                                    [[sym("te"), sym("ptr"), [sym("i64->ptr"), sym("tgt")]]],
                                    [
                                      sym("if"),
                                      [sym("!="), [sym("load"), sym("i64"), sym("te"), 16n], 0n],
                                      [sym("call-void"), "rt_w1d_aead_zero_buf", [sym("ptr+"), sym("te"), 64n], 1984n]
                                    ],
                                    [sym("store"), sym("i64"), sym("te"), 0n, sym("h")],
                                    [sym("store"), sym("i64"), sym("te"), 8n, sym("alg")],
                                    [sym("store"), sym("i64"), sym("te"), 16n, 1n],
                                    [sym("store"), sym("i64"), sym("te"), 24n, sym("fl")],
                                    [sym("store"), sym("i64"), sym("te"), 32n, 1n],
                                    [sym("memcpy"), sym("kbuf"), [sym("ptr+"), sym("sp"), 16n], sym("wantk")],
                                    [sym("store"), sym("i64"), sym("info"), 0n, sym("tgt")],
                                    [sym("store"), sym("i64"), sym("info"), 8n, 1n],
                                    [sym("set!"), sym("handled"), 1n]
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
                      [sym("!="), sym("handled"), 1n],
                      [sym("memcpy"), sym("kbuf"), [sym("ptr+"), sym("sp"), 16n], sym("wantk")]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_w1d_sslot_unlock"],
        [sym("ret"), sym("ok")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_sslot_gcm_release",
      [[sym("ep"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("ep"), 0n], [sym("ret")]],
      [sym("call-void"), "rt_w1d_sslot_lock"],
      [
        sym("let*"),
        [
          [sym("e"), sym("ptr"), [sym("i64->ptr"), sym("ep")]],
          [sym("u"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("e"), 32n], 1n]]
        ],
        [sym("store"), sym("i64"), sym("e"), 32n, sym("u")],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), sym("e"), 0n], 0n],
          [
            sym("if"),
            [sym("=="), sym("u"), 0n],
            [sym("progn"), [sym("call-void"), "rt_w1d_aead_zero_buf", sym("e"), 2048n], [sym("fence")]]
          ],
          [sym("if"), [sym("=="), sym("mode"), 1n], [sym("store-rel"), sym("i64"), sym("e"), 16n, 2n]]
        ]
      ],
      [sym("call-void"), "rt_w1d_sslot_unlock"]
    ]
  ];
}

/** Shared zero-GC AEAD executor for SecretSlot (algs 1..4) and both str-returning and FBIP u8-vec-into entrypoints. */
// local
function xaAirRtW1dSslotAead(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sslot_aead_exec",
      [
        [sym("alg"), sym("i64")],
        [sym("h"), sym("i64")],
        [sym("np"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("alen"), sym("i64")],
        [sym("ip"), sym("i64")],
        [sym("plen"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("tagp"), sym("i64")],
        [sym("isdec"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noinline")],
      [
        sym("let"),
        [[sym("kbuf"), sym("ptr"), [sym("alloca"), 96n]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("alg"), 1n], [sym("=="), sym("alg"), 2n]],
          [
            sym("let*"),
            [
              [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
              [sym("info"), sym("ptr"), [sym("alloca"), 16n]],
              [
                sym("klen"),
                sym("i64"),
                [sym("call"), "rt_w1d_sslot_gcm_acquire", sym("h"), sym("alg"), sym("fl"), sym("kbuf"), sym("info")]
              ]
            ],
            [sym("if"), [sym("<"), sym("klen"), 0n], [sym("ret"), -1n]],
            [
              sym("let*"),
              [
                [sym("cep"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0n]],
                [sym("cmode"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 8n]],
                [sym("ctx"), sym("ptr"), [sym("alloca"), 104n]]
              ],
              [sym("store"), sym("i64"), sym("ctx"), 0n, [sym("ptr->i64"), sym("kbuf")]],
              [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
              [sym("store"), sym("i64"), sym("ctx"), 16n, sym("ap")],
              [sym("store"), sym("i64"), sym("ctx"), 24n, sym("alen")],
              [sym("store"), sym("i64"), sym("ctx"), 32n, sym("ip")],
              [sym("store"), sym("i64"), sym("ctx"), 40n, sym("plen")],
              [sym("store"), sym("i64"), sym("ctx"), 48n, sym("op")],
              [sym("store"), sym("i64"), sym("ctx"), 56n, sym("tagp")],
              [sym("store"), sym("i64"), sym("ctx"), 64n, sym("isdec")],
              [sym("store"), sym("i64"), sym("ctx"), 72n, sym("fl")],
              [sym("store"), sym("i64"), sym("ctx"), 80n, 12n],
              [sym("store"), sym("i64"), sym("ctx"), 88n, sym("cep")],
              [sym("store"), sym("i64"), sym("ctx"), 96n, sym("cmode")],
              [
                sym("let"),
                [
                  [
                    sym("ok"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w1d_aes_gcm_dispatch",
                      sym("ctx"),
                      [sym("if"), [sym("=="), sym("alg"), 1n], 10n, 14n]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("cep"), 0n],
                  [sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("cmode"), 2n],
                  [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32n]
                ],
                [sym("ret"), sym("ok")]
              ]
            ]
          ]
        ],
        [
          sym("let"),
          [
            [sym("klen"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("kbuf")]],
            [sym("kp"), sym("i64"), [sym("ptr->i64"), sym("kbuf")]],
            [sym("ok"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("!="), sym("klen"), 32n],
            [sym("progn"), [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n], [sym("ret"), -1n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("alg"), 3n],
            [
              sym("let"),
              [[sym("otk"), sym("ptr"), [sym("alloca"), 64n]], [sym("tried"), sym("i64"), 0n]],
              [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0n, sym("otk")],
              [
                sym("if"),
                [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 68n], 0n],
                [
                  sym("let"),
                  [[sym("ctx"), sym("ptr"), [sym("alloca"), 88n]]],
                  [sym("call-void"), "rt_w1d_cc_ctx_init", sym("ctx"), sym("kp"), sym("np"), sym("ap"), sym("alen")],
                  [
                    sym("set!"),
                    sym("ok"),
                    [
                      sym("call"),
                      "rt_w1d_cc_aead_hw",
                      sym("ctx"),
                      sym("ip"),
                      sym("plen"),
                      sym("op"),
                      sym("isdec"),
                      sym("otk")
                    ]
                  ],
                  [sym("set!"), sym("tried"), 1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("tried"), 0n],
                [
                  sym("if"),
                  [sym("=="), sym("isdec"), 0n],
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
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64n],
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
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64n],
                    [
                      sym("if"),
                      [sym("=="), [sym("call"), "rt_w1d_aead_tag_eq", [sym("ptr->i64"), sym("tag")], sym("tagp")], 1n],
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
                        [sym("set!"), sym("ok"), 1n]
                      ]
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tag"), 16n]
                  ]
                ]
              ]
            ],
            [
              sym("set!"),
              sym("ok"),
              [
                sym("call"),
                "rt_w1d_aes256_gcm_siv_run",
                sym("kp"),
                sym("np"),
                sym("ap"),
                sym("alen"),
                sym("ip"),
                sym("plen"),
                sym("op"),
                sym("tagp"),
                sym("isdec")
              ]
            ]
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32n],
          [sym("ret"), sym("ok")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aead_seal",
      [
        [sym("algv"), sym("val")],
        [sym("hv"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("pt"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pt")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa0"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wh"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 2n],
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 2n],
              [sym("!="), [sym("and"), sym("wp"), 7n], 2n]
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3n]],
            [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("alg"), 1n], [sym(">"), sym("alg"), 4n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2n]], 8n], 12n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("alen"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n]
              ],
              [
                sym("plen"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2n]], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym(">"), sym("plen"), 68719476704n], [sym(">"), sym("alen"), 68719476736n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [sym("+"), 1n, [sym("shr"), [sym("+"), sym("alen"), sym("plen")], 4n]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("plen"), 16n]]],
                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1d_sslot_aead_exec",
                    sym("alg"),
                    sym("h"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n],
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n],
                    sym("alen"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2n], 16n],
                    sym("plen"),
                    sym("op"),
                    [sym("+"), sym("op"), sym("plen")],
                    0n
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("<"), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aead_open",
      [
        [sym("algv"), sym("val")],
        [sym("hv"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("ct"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]],
          [sym("wc"), sym("i64"), [sym("val->i64"), sym("ct")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa0"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wh"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 2n],
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wa"), 7n], 2n],
              [sym("!="), [sym("and"), sym("wc"), 7n], 2n]
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3n]],
            [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3n]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("alg"), 1n], [sym(">"), sym("alg"), 4n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2n]], 8n], 12n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("alen"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n]
              ],
              [
                sym("clen0"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wc"), 2n]], 8n]
              ]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("clen0"), 16n],
                [sym(">"), sym("alen"), 68719476736n],
                [sym(">"), [sym("-"), sym("clen0"), 16n], 68719476704n]
              ],
              [sym("ret"), [null]]
            ],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [sym("+"), 1n, [sym("shr"), [sym("+"), sym("alen"), [sym("-"), sym("clen0"), 16n]], 4n]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16n]],
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("clen")]],
                [sym("cp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ct")], 2n], 16n]],
                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1d_sslot_aead_exec",
                    sym("alg"),
                    sym("h"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n],
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n],
                    sym("alen"),
                    sym("cp"),
                    sym("clen"),
                    sym("op"),
                    [sym("+"), sym("cp"), sym("clen")],
                    1n
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("<"), sym("rc"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("if"), [sym("=="), sym("rc"), 1n], [sym("ret"), sym("out")], [sym("ret"), [null]]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Pure FBIP `!u8-vec` in-place AEAD builtins (`secret-slot-aead-seal-into` and `secret-slot-aead-open-into`). */
// local
function xaAirRtW1dSslotAeadInto(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sslot_aead_into",
      [
        [sym("affine"), sym("i64")],
        [sym("isdec"), sym("i64")],
        [sym("dst"), sym("val")],
        [sym("algv"), sym("val")],
        [sym("hv"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("src"), sym("val")],
        [sym("slenv"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]],
          [sym("sw"), sym("i64"), [sym("val->i64"), sym("src")]],
          [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
          [sym("wsl"), sym("i64"), [sym("val->i64"), sym("slenv")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("aad")]]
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
          [sym("!="), [sym("and"), [sym("or"), [sym("or"), sym("wa0"), sym("wh")], sym("wsl")], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wn"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wa"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3n]],
            [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3n]],
            [sym("slen"), sym("i64"), [sym("sar"), sym("wsl"), 3n]],
            [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3n]],
            [sym("srclen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3n]],
            [
              sym("alen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("alg"), 1n], [sym(">"), sym("alg"), 4n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2n]], 8n], 12n],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_nonce"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("slen"), 0n], [sym(">"), sym("slen"), sym("srclen")]],
            [sym("tailcall"), "rt_prim_oob_val"]
          ],
          [
            sym("if"),
            [sym("and"), [sym("=="), sym("isdec"), 1n], [sym("<"), sym("slen"), 16n]],
            [sym("ret"), [null]]
          ],
          [
            sym("let"),
            [
              [
                sym("plen"),
                sym("i64"),
                [sym("if"), [sym("=="), sym("isdec"), 0n], sym("slen"), [sym("-"), sym("slen"), 16n]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym(">"), sym("plen"), 68719476704n], [sym(">"), sym("alen"), 68719476736n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_too_long"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("isdec"), 0n],
              [
                sym("if"),
                [sym(">"), [sym("+"), sym("plen"), 16n], sym("dlen")],
                [sym("tailcall"), "rt_prim_oob_val"]
              ],
              [sym("if"), [sym(">"), sym("plen"), sym("dlen")], [sym("tailcall"), "rt_prim_oob_val"]]
            ],
            [
              sym("let"),
              [
                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                [sym("reuse"), sym("i64"), 0n],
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
                [
                  sym("if"),
                  [
                    sym("not"),
                    [
                      sym("and"),
                      [sym("=="), sym("alg"), 3n],
                      [sym("=="), sym("isdec"), 1n],
                      [sym("=="), [sym("val->i64"), sym("src")], [sym("val->i64"), sym("dst")]]
                    ]
                  ],
                  [sym("set!"), sym("reuse"), 1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("sb"), 2n],
                [
                  sym("call-void"),
                  "rt_w1d_sb_charge",
                  [
                    sym("+"),
                    [sym("+"), 1n, [sym("shr"), [sym("+"), sym("alen"), sym("plen")], 4n]],
                    [
                      sym("if"),
                      [sym("=="), sym("reuse"), 0n],
                      [sym("shr"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n], 6n],
                      0n
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("reuse"), 1n],
                [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5n]],
                [
                  sym("let"),
                  [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 23n], -8n]]],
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
                sym("let*"),
                [
                  [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("obj"), 5n]]],
                  [sym("ip"), sym("i64"), [sym("+"), [sym("val->i64"), sym("src")], 11n]],
                  [sym("op"), sym("i64"), [sym("+"), [sym("val->i64"), sym("res")], 11n]],
                  [
                    sym("tagp"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("isdec"), 0n],
                      [sym("+"), sym("op"), sym("plen")],
                      [sym("+"), sym("ip"), sym("plen")]
                    ]
                  ],
                  [
                    sym("rc"),
                    sym("i64"),
                    [
                      sym("call"),
                      "rt_w1d_sslot_aead_exec",
                      sym("alg"),
                      sym("h"),
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n],
                      [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n],
                      sym("alen"),
                      sym("ip"),
                      sym("plen"),
                      sym("op"),
                      sym("tagp"),
                      sym("isdec")
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("rc"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("if"), [sym("=="), sym("isdec"), 0n], [sym("ret"), sym("res")]],
                [sym("if"), [sym("=="), sym("rc"), 1n], [sym("ret"), sym("res")]],
                [
                  sym("if"),
                  [sym(">"), sym("plen"), 0n],
                  [sym("call-void"), "rt_w1d_sslot_zero_bytes", [sym("i64->ptr"), sym("op")], sym("plen")]
                ],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aead_seal_into",
      [
        [sym("dst"), sym("val")],
        [sym("alg"), sym("val")],
        [sym("h"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("src"), sym("val")],
        [sym("slen"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_w1d_sslot_aead_into",
        0n,
        0n,
        sym("dst"),
        sym("alg"),
        sym("h"),
        sym("nonce"),
        sym("aad"),
        sym("src"),
        sym("slen")
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_secret_slot_aead_seal_into",
      [
        [sym("dst"), sym("val")],
        [sym("alg"), sym("val")],
        [sym("h"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("src"), sym("val")],
        [sym("slen"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_w1d_sslot_aead_into",
        1n,
        0n,
        sym("dst"),
        sym("alg"),
        sym("h"),
        sym("nonce"),
        sym("aad"),
        sym("src"),
        sym("slen")
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aead_open_into",
      [
        [sym("dst"), sym("val")],
        [sym("alg"), sym("val")],
        [sym("h"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("src"), sym("val")],
        [sym("slen"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_w1d_sslot_aead_into",
        0n,
        1n,
        sym("dst"),
        sym("alg"),
        sym("h"),
        sym("nonce"),
        sym("aad"),
        sym("src"),
        sym("slen")
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_secret_slot_aead_open_into",
      [
        [sym("dst"), sym("val")],
        [sym("alg"), sym("val")],
        [sym("h"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("src"), sym("val")],
        [sym("slen"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_w1d_sslot_aead_into",
        1n,
        1n,
        sym("dst"),
        sym("alg"),
        sym("h"),
        sym("nonce"),
        sym("aad"),
        sym("src"),
        sym("slen")
      ]
    ]
  ];
}

// local
function xaAirRtW1dSslotKdf(): unknown {
  return [
    [
      sym("routine"),
      "rt_b_secret_slot_hmac_into",
      [[sym("algv"), sym("val")], [sym("hv"), sym("val")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
          [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa0"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wh"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wm"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3n]],
            [
              sym("mlen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wm"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("alg"), 1n], [sym(">"), sym("alg"), 3n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1n, [sym("shr"), sym("mlen"), 6n]]]
          ],
          [
            sym("let*"),
            [
              [sym("kbuf"), sym("ptr"), [sym("alloca"), 96n]],
              [sym("obuf"), sym("ptr"), [sym("alloca"), 64n]],
              [
                sym("klen"),
                sym("i64"),
                [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("wh"), 3n], sym("kbuf")]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("klen"), 1n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("olen"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1d_sslot_hmac_raw",
                    sym("alg"),
                    [sym("ptr->i64"), sym("kbuf")],
                    sym("klen"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("msg")], 2n], 16n],
                    sym("mlen"),
                    [sym("ptr->i64"), sym("obuf")]
                  ]
                ],
                [
                  sym("nh"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym(">"), sym("olen"), 0n],
                    [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("ptr->i64"), sym("obuf")], sym("olen")],
                    0n
                  ]
                ]
              ],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("obuf"), 64n],
              [
                sym("if"),
                [sym("=="), sym("nh"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                  [sym("ret"), [null]]
                ]
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("nh"), 3n]]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_hkdf_expand",
      [
        [sym("algv"), sym("val")],
        [sym("hv"), sym("val")],
        [sym("info"), sym("val")],
        [sym("olenv"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("info")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("olenv")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa0"), 7n], 0n],
            [
              sym("or"),
              [sym("!="), [sym("and"), sym("wh"), 7n], 0n],
              [sym("!="), [sym("and"), sym("wo"), 7n], 0n]
            ]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3n]],
            [sym("olen"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [
              sym("ilen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wi"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("alg"), 1n],
              [sym(">"), sym("alg"), 3n],
              [sym("<"), sym("olen"), 1n],
              [sym(">"), sym("olen"), 96n],
              [sym(">"), sym("ilen"), 400n]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", 16n]
          ],
          [
            sym("let*"),
            [
              [sym("kbuf"), sym("ptr"), [sym("alloca"), 96n]],
              [
                sym("klen"),
                sym("i64"),
                [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("wh"), 3n], sym("kbuf")]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("klen"), 1n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("hlen"),
                  sym("i64"),
                  [sym("if"), [sym("=="), sym("alg"), 1n], 32n, [sym("if"), [sym("=="), sym("alg"), 2n], 48n, 64n]]
                ],
                [sym("tprev"), sym("ptr"), [sym("alloca"), 64n]],
                [sym("mbuf"), sym("ptr"), [sym("alloca"), 512n]],
                [sym("okm"), sym("ptr"), [sym("alloca"), 128n]],
                [sym("pos"), sym("i64"), 0n],
                [sym("ctr"), sym("i64"), 1n]
              ],
              [
                sym("while"),
                [sym("<"), sym("pos"), sym("olen")],
                [
                  sym("let"),
                  [[sym("ml"), sym("i64"), 0n]],
                  [
                    sym("if"),
                    [sym(">"), sym("ctr"), 1n],
                    [
                      sym("progn"),
                      [sym("memcpy"), sym("mbuf"), sym("tprev"), sym("hlen")],
                      [sym("set!"), sym("ml"), sym("hlen")]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("ilen"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("memcpy"),
                        [sym("ptr+"), sym("mbuf"), sym("ml")],
                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("info")], 2n], 16n]],
                        sym("ilen")
                      ],
                      [sym("set!"), sym("ml"), [sym("+"), sym("ml"), sym("ilen")]]
                    ]
                  ],
                  [sym("store"), sym("i8"), sym("mbuf"), sym("ml"), [sym("trunc"), sym("i8"), sym("ctr")]],
                  [sym("set!"), sym("ml"), [sym("+"), sym("ml"), 1n]],
                  [
                    sym("call"),
                    "rt_w1d_sslot_hmac_raw",
                    sym("alg"),
                    [sym("ptr->i64"), sym("kbuf")],
                    sym("klen"),
                    [sym("ptr->i64"), sym("mbuf")],
                    sym("ml"),
                    [sym("ptr->i64"), sym("tprev")]
                  ],
                  [
                    sym("let"),
                    [[sym("take"), sym("i64"), [sym("-"), sym("olen"), sym("pos")]]],
                    [sym("if"), [sym(">"), sym("take"), sym("hlen")], [sym("set!"), sym("take"), sym("hlen")]],
                    [sym("memcpy"), [sym("ptr+"), sym("okm"), sym("pos")], sym("tprev"), sym("take")],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("take")]]
                  ],
                  [sym("set!"), sym("ctr"), [sym("+"), sym("ctr"), 1n]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("nh"),
                    sym("i64"),
                    [sym("call"), "rt_w1d_sslot_alloc_copy", [sym("ptr->i64"), sym("okm")], sym("olen")]
                  ]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("tprev"), 64n],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("mbuf"), 512n],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("okm"), 128n],
                [
                  sym("if"),
                  [sym("=="), sym("nh"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("nh"), 3n]]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_hkdf_iv12",
      [[sym("algv"), sym("val")], [sym("hv"), sym("val")], [sym("info"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wa0"), sym("i64"), [sym("val->i64"), sym("algv")]],
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("info")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wa0"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wh"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [sym("alg"), sym("i64"), [sym("sar"), sym("wa0"), 3n]],
            [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3n]],
            [
              sym("ilen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wi"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("alg"), 1n], [sym(">"), sym("alg"), 3n], [sym(">"), sym("ilen"), 400n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", 8n]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 12n]],
              [sym("kbuf"), sym("ptr"), [sym("alloca"), 96n]],
              [sym("mbuf"), sym("ptr"), [sym("alloca"), 448n]],
              [sym("obuf"), sym("ptr"), [sym("alloca"), 64n]],
              [sym("klen"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("kbuf")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("klen"), 1n],
              [
                sym("progn"),
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("ilen"), 0n],
              [
                sym("memcpy"),
                sym("mbuf"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("info")], 2n], 16n]],
                sym("ilen")
              ]
            ],
            [sym("store"), sym("i8"), sym("mbuf"), sym("ilen"), [sym("trunc"), sym("i8"), 1n]],
            [
              sym("call"),
              "rt_w1d_sslot_hmac_raw",
              sym("alg"),
              [sym("ptr->i64"), sym("kbuf")],
              sym("klen"),
              [sym("ptr->i64"), sym("mbuf")],
              [sym("+"), sym("ilen"), 1n],
              [sym("ptr->i64"), sym("obuf")]
            ],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
              sym("obuf"),
              12n
            ],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("mbuf"), 448n],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("obuf"), 64n],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_aes128_ecb",
      [[sym("hv"), sym("val")], [sym("blk"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wh"), sym("i64"), [sym("val->i64"), sym("hv")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("blk")]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wh"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wb"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2n]], 8n], 16n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", 4n]
        ],
        [
          sym("let*"),
          [
            [sym("h"), sym("i64"), [sym("sar"), sym("wh"), 3n]],
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 16n]],
            [sym("kbuf"), sym("ptr"), [sym("alloca"), 96n]],
            [sym("klen"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", sym("h"), sym("kbuf")]],
            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
            [sym("bp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("blk")], 2n], 16n]],
            [sym("done"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("!="), sym("klen"), 16n],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 2n], 0n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 24n]]],
              [sym("store"), sym("i64"), sym("ctx"), 0n, [sym("ptr->i64"), sym("kbuf")]],
              [sym("store"), sym("i64"), sym("ctx"), 8n, sym("bp")],
              [sym("store"), sym("i64"), sym("ctx"), 16n, sym("op")],
              [
                sym("if"),
                [sym("=="), [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]], 1n],
                [sym("set!"), sym("done"), 1n]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("done"), 0n],
            [
              sym("let"),
              [[sym("rk"), sym("ptr"), [sym("alloca"), 176n]]],
              [sym("call-void"), "rt_w1d_aes128_expand_sw", [sym("ptr->i64"), sym("kbuf")], sym("rk")],
              [sym("call-void"), "rt_w1d_aes_enc_sw", sym("rk"), 10n, sym("bp"), sym("op")],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 176n]
            ]
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96n],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_secret_slot_ct_eq",
      [[sym("h1v"), sym("val")], [sym("h2v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("w1"), sym("i64"), [sym("val->i64"), sym("h1v")]],
          [sym("w2"), sym("i64"), [sym("val->i64"), sym("h2v")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w1"), 7n], 0n],
            [sym("!="), [sym("and"), sym("w2"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("b1"), sym("ptr"), [sym("alloca"), 96n]],
            [sym("b2"), sym("ptr"), [sym("alloca"), 96n]],
            [sym("n1"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("w1"), 3n], sym("b1")]],
            [sym("n2"), sym("i64"), [sym("call"), "rt_w1d_sslot_read", [sym("sar"), sym("w2"), 3n], sym("b2")]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("n1"), 0n], [sym("<"), sym("n2"), 0n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b1"), 96n],
              [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b2"), 96n],
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_sslot_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let"),
            [[sym("diff"), sym("i64"), [sym("xor"), sym("n1"), sym("n2")]], [sym("i"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("=="), sym("n1"), sym("n2")],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n1")],
                [
                  sym("set!"),
                  sym("diff"),
                  [
                    sym("or"),
                    sym("diff"),
                    [
                      sym("xor"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b1"), sym("i")]],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b2"), sym("i")]]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b1"), 96n],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("b2"), 96n],
            [sym("if"), [sym("=="), sym("diff"), 0n], [sym("ret"), [sym("true")]], [sym("ret"), [null]]]
          ]
        ]
      ]
    ]
  ];
}

/** AVX-512VL Keccak-f[1600] dispatch helpers (kept here to preserve the file-size cap on `xa_air_rt_w1_data_aead.aln`). */
// local
function xaAirRtW1dKeccakAvx512(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_keccak_p_hw",
      [[sym("stp"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_pqc_hw_flags"]],
          [sym("rcp"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_keccak_rc"]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("fl"), 8n], 0n],
          [
            sym("if"),
            [sym("=="), [sym("call"), "rt_keccak1x_avx512", sym("stp"), sym("rcp")], 1n],
            [sym("ret"), 1n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("fl"), 4n], 0n],
          [sym("ret"), [sym("call"), "rt_keccak1x_hw", sym("stp"), sym("rcp")]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_keccak_absorb_hw",
      [
        [sym("stp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("rate"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [
          sym("or"),
          [sym("<"), sym("n"), sym("rate")],
          [sym("=="), [sym("and"), [sym("call"), "rt_w1d_pqc_hw_flags"], 8n], 0n]
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [[sym("nblk"), sym("i64"), [sym("udiv"), sym("n"), sym("rate")]]],
        [
          sym("if"),
          [
            sym("=="),
            [
              sym("call"),
              "rt_keccak1x_absorb_avx512",
              sym("stp"),
              sym("mp"),
              sym("nblk"),
              sym("rate"),
              [sym("val->i64"), [sym("data"), "rt_d_keccak_rc"]]
            ],
            1n
          ],
          [sym("ret"), [sym("*"), sym("nblk"), sym("rate")]]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_ecc_p256_comb",
      [[sym("sb"), sym("i64")], [sym("tp"), sym("i64")], [sym("kp"), sym("i64")], [sym("hw"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("k"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
          [sym("k0"), sym("i64"), [sym("load"), sym("i64"), sym("k"), 0n]],
          [sym("k1"), sym("i64"), [sym("load"), sym("i64"), sym("k"), 8n]],
          [sym("k2"), sym("i64"), [sym("load"), sym("i64"), sym("k"), 16n]],
          [sym("k3"), sym("i64"), [sym("load"), sym("i64"), sym("k"), 24n]],
          [sym("k4"), sym("i64"), [sym("load"), sym("i64"), sym("k"), 32n]],
          [sym("w0"), sym("i64"), [sym("or"), sym("k0"), [sym("shl"), sym("k1"), 52n]]],
          [sym("w1"), sym("i64"), [sym("or"), [sym("shr"), sym("k1"), 12n], [sym("shl"), sym("k2"), 40n]]],
          [sym("w2"), sym("i64"), [sym("or"), [sym("shr"), sym("k2"), 24n], [sym("shl"), sym("k3"), 28n]]],
          [sym("w3"), sym("i64"), [sym("or"), [sym("shr"), sym("k3"), 36n], [sym("shl"), sym("k4"), 16n]]],
          [sym("u"), sym("ptr"), [sym("alloca"), 32n]],
          [sym("z0"), sym("ptr"), [sym("alloca"), 32n]],
          [sym("ny"), sym("ptr"), [sym("alloca"), 32n]],
          [sym("z0i"), sym("i64"), [sym("ptr->i64"), sym("z0")]],
          [sym("nyi"), sym("i64"), [sym("ptr->i64"), sym("ny")]]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("u"),
          0n,
          [sym("or"), [sym("shr"), sym("w0"), 1n], [sym("shl"), sym("w1"), 63n]]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("u"),
          8n,
          [sym("or"), [sym("shr"), sym("w1"), 1n], [sym("shl"), sym("w2"), 63n]]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("u"),
          16n,
          [sym("or"), [sym("shr"), sym("w2"), 1n], [sym("shl"), sym("w3"), 63n]]
        ],
        [sym("store"), sym("i64"), sym("u"), 24n, [sym("shr"), sym("w3"), 1n]],
        [sym("memset"), sym("z0"), 0n, 32n],
        [
          sym("let*"),
          [
            [sym("v0"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("u"), 0n], 15n]],
            [sym("neg0"), sym("i64"), [sym("xor"), [sym("shr"), sym("v0"), 3n], 1n]],
            [sym("idx0"), sym("i64"), [sym("and"), [sym("xor"), sym("v0"), [sym("-"), 0n, sym("neg0")]], 7n]]
          ],
          [
            sym("if"),
            [sym("!="), sym("hw"), 0n],
            [sym("call-void"), "rt_ecc_lookup_hw", sym("sb"), sym("tp"), 2n, 8n, sym("idx0")],
            [sym("call-void"), "rt_w1d_ecc_lookup", sym("sb"), sym("tp"), 8n, 8n, sym("idx0")]
          ],
          [
            sym("if"),
            [sym("!="), sym("hw"), 0n],
            [sym("call-void"), "rt_p256_sub_hw", sym("nyi"), sym("z0i"), [sym("+"), sym("sb"), 32n]],
            [sym("call-void"), "rt_w1d_ecc_sub", sym("nyi"), sym("z0i"), [sym("+"), sym("sb"), 32n], 1n]
          ],
          [
            sym("call-void"),
            "rt_w1d_ecc_cmov",
            [sym("+"), sym("sb"), 32n],
            sym("nyi"),
            4n,
            [sym("-"), 0n, sym("neg0")]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("sb"), 64n]],
            [sym("i64->ptr"), [sym("+"), sym("sb"), 672n]],
            32n
          ]
        ],
        [
          sym("let"),
          [[sym("j"), sym("i64"), 1n]],
          [
            sym("while"),
            [sym("<"), sym("j"), 63n],
            [
              sym("let*"),
              [
                [
                  sym("wj"),
                  sym("i64"),
                  [sym("load"), sym("i64"), sym("u"), [sym("shl"), [sym("shr"), sym("j"), 4n], 3n]]
                ],
                [
                  sym("vj"),
                  sym("i64"),
                  [sym("and"), [sym("shr"), sym("wj"), [sym("shl"), [sym("and"), sym("j"), 15n], 2n]], 15n]
                ],
                [sym("neg"), sym("i64"), [sym("xor"), [sym("shr"), sym("vj"), 3n], 1n]],
                [sym("idx"), sym("i64"), [sym("and"), [sym("xor"), sym("vj"), [sym("-"), 0n, sym("neg")]], 7n]],
                [sym("tj"), sym("i64"), [sym("+"), sym("tp"), [sym("shl"), sym("j"), 9n]]]
              ],
              [
                sym("if"),
                [sym("!="), sym("hw"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_ecc_lookup_hw", [sym("+"), sym("sb"), 96n], sym("tj"), 2n, 8n, sym("idx")],
                  [
                    sym("call-void"),
                    "rt_p256_madd_hw",
                    sym("sb"),
                    [sym("+"), sym("sb"), 96n],
                    sym("neg"),
                    [sym("+"), sym("sb"), 320n]
                  ]
                ],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_w1d_ecc_lookup", [sym("+"), sym("sb"), 96n], sym("tj"), 8n, 8n, sym("idx")],
                  [
                    sym("call-void"),
                    "rt_w1d_ecc_p256_madd_sw",
                    sym("sb"),
                    [sym("+"), sym("sb"), 96n],
                    sym("neg"),
                    [sym("+"), sym("sb"), 320n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ]
        ],
        [
          sym("let"),
          [
            [
              sym("idx63"),
              sym("i64"),
              [sym("and"), [sym("shr"), [sym("load"), sym("i64"), sym("u"), 24n], 60n], 7n]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("hw"), 0n],
            [
              sym("call-void"),
              "rt_ecc_lookup_hw",
              [sym("+"), sym("sb"), 192n],
              [sym("+"), sym("tp"), 32256n],
              2n,
              8n,
              sym("idx63")
            ],
            [
              sym("call-void"),
              "rt_w1d_ecc_lookup",
              [sym("+"), sym("sb"), 192n],
              [sym("+"), sym("tp"), 32256n],
              8n,
              8n,
              sym("idx63")
            ]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), [sym("+"), sym("sb"), 256n]],
            [sym("i64->ptr"), [sym("+"), sym("sb"), 672n]],
            32n
          ]
        ],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("u"), 32n],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ny"), 32n]
      ]
    ]
  ];
}

/** Portable fallback stubs for the five x86-64 SIMD leaves (return -1 / 0 -> callers take AVX2/A64/SW paths). */
export function xaAirRtW1dSimdX64Stubs(): unknown {
  return [
    [
      sym("routine"),
      "rt_aead_chacha20_avx512",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_sha512_blocks_avx512",
      [[sym("st"), sym("i64")], [sym("blk"), sym("i64")], [sym("n"), sym("i64")], [sym("kp"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_aead_aes256_gcm_siv_hw",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_keccak1x_avx512",
      [[sym("stp"), sym("i64")], [sym("rcp"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_keccak1x_absorb_avx512",
      [
        [sym("stp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("nblk"), sym("i64")],
        [sym("rate"), sym("i64")],
        [sym("rcp"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ]
  ];
}

/** Complete routine list merged into `xa-air-rt-w1d-routines`. */
export function xaAirRtW1dSivRoutines(): unknown {
  return xaAppendFast(
    xaAirRtW1dSivCore(),
    xaAppendFast(
      xaAirRtW1dSivDrivers(),
      xaAppendFast(
        xaAirRtW1dSslotCore(),
        xaAppendFast(
          xaAirRtW1dSslotBuiltins(),
          xaAppendFast(
            xaAirRtW1dSslotGcmCache(),
            xaAppendFast(
              xaAirRtW1dSslotAead(),
              xaAppendFast(
                xaAirRtW1dSslotAeadInto(),
                xaAppendFast(xaAirRtW1dSslotKdf(), xaAirRtW1dKeccakAvx512())
              )
            )
          )
        )
      )
    )
  );
}

