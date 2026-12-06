// [Alien pure view (ts) | 10 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Data definitions for AEAD: lazy CPUID flag word, public AES Rcon, and error strings. */
export function xaAirRtW1dAeadData(): unknown {
  return [
    [sym("data"), "rt_d_aead_hw_flags", "raw", [0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]],
    [sym("data"), "rt_d_aead_bad_key", "string", "AEAD: invalid key length\n"],
    [sym("data"), "rt_d_aead_bad_nonce", "string", "AEAD: invalid nonce length\n"],
    [sym("data"), "rt_d_aead_bad_blk", "string", "AES-128-ECB: block must be 16 bytes\n"],
    [
      sym("data"),
      "rt_d_aead_too_long",
      "string",
      "AEAD: plaintext exceeds the per-nonce length limit\n"
    ],
    [
      sym("data"),
      "rt_d_aes_rcon",
      "raw",
      [1n, 2n, 4n, 8n, 16n, 32n, 64n, 128n, 27n, 54n, 0n, 0n, 0n, 0n, 0n, 0n]
    ]
  ];
}

/** Portable AES-128/256 key expansion (16 B -> 176 B, 32 B -> 240 B) and single-block encryption with `nr` rounds. */
// local
function xaAirRtW1dAeadAesSw(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_aes_gf8_mul",
      [[sym("x"), sym("i64")], [sym("y"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("a"), sym("i64"), sym("x")],
          [sym("b"), sym("i64"), sym("y")],
          [sym("p"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 8n],
          [
            sym("let"),
            [
              [sym("lo"), sym("i64"), [sym("and"), sym("b"), 72340172838076673n]],
              [sym("hi"), sym("i64"), [sym("and"), [sym("shr"), sym("a"), 7n], 72340172838076673n]]
            ],
            [sym("set!"), sym("p"), [sym("xor"), sym("p"), [sym("and"), sym("a"), [sym("*"), sym("lo"), 255n]]]],
            [
              sym("set!"),
              sym("a"),
              [
                sym("xor"),
                [sym("and"), [sym("shl"), sym("a"), 1n], -72340172838076674n],
                [sym("*"), sym("hi"), 27n]
              ]
            ],
            [sym("set!"), sym("b"), [sym("shr"), sym("b"), 1n]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret"), sym("p")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_byte_rot",
      [[sym("x"), sym("i64")], [sym("n"), sym("i64")], [sym("mask"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("ret"),
        [
          sym("or"),
          [sym("and"), [sym("shl"), sym("x"), sym("n")], sym("mask")],
          [sym("and"), [sym("shr"), sym("x"), [sym("-"), 8n, sym("n")]], [sym("xor"), sym("mask"), -1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_sub_bytes",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("a2"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("x"), sym("x")]],
          [sym("a3"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a2"), sym("x")]],
          [sym("a6"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a3"), sym("a3")]],
          [sym("a12"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a6"), sym("a6")]],
          [sym("a15"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a12"), sym("a3")]],
          [sym("a30"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a15"), sym("a15")]],
          [sym("a60"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a30"), sym("a30")]],
          [sym("a120"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a60"), sym("a60")]],
          [sym("a240"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a120"), sym("a120")]],
          [sym("a252"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a240"), sym("a12")]],
          [sym("a"), sym("i64"), [sym("call"), "rt_w1d_aes_gf8_mul", sym("a252"), sym("a2")]],
          [sym("r1"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 1n, -72340172838076674n]],
          [sym("r2"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 2n, -217020518514230020n]],
          [sym("r3"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 3n, -506381209866536712n]],
          [sym("r4"), sym("i64"), [sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 4n, -1085102592571150096n]]
        ],
        [
          sym("ret"),
          [
            sym("xor"),
            [sym("xor"), [sym("xor"), sym("a"), sym("r1")], [sym("xor"), sym("r2"), sym("r3")]],
            [sym("xor"), sym("r4"), 7161677110969590627n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes128_expand_sw",
      [[sym("kp"), sym("i64")], [sym("rk"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("rc"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aes_rcon"]]]]],
        [sym("memcpy"), sym("rk"), [sym("i64->ptr"), sym("kp")], 16n],
        [
          sym("let"),
          [[sym("r"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("r"), 10n],
            [
              sym("let*"),
              [
                [sym("po"), sym("i64"), [sym("*"), sym("r"), 16n]],
                [sym("no"), sym("i64"), [sym("+"), sym("po"), 16n]],
                [
                  sym("word"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("rk"), [sym("+"), sym("po"), 12n]]]
                ],
                [sym("rot"), sym("i64"), [sym("or"), [sym("shr"), sym("word"), 8n], [sym("shl"), sym("word"), 24n]]],
                [sym("sb"), sym("i64"), [sym("call"), "rt_w1d_aes_sub_bytes", sym("rot")]],
                [
                  sym("first"),
                  sym("i32"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("xor"), sym("sb"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rc"), sym("r")]]]
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("rk"),
                sym("no"),
                [
                  sym("trunc"),
                  sym("i32"),
                  [
                    sym("xor"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("rk"), sym("po")]],
                    [sym("zext"), sym("i64"), sym("first")]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("j"), sym("i64"), 4n]],
                [
                  sym("while"),
                  [sym("<"), sym("j"), 16n],
                  [
                    sym("store"),
                    sym("i8"),
                    sym("rk"),
                    [sym("+"), sym("no"), sym("j")],
                    [
                      sym("trunc"),
                      sym("i8"),
                      [
                        sym("xor"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("po"), sym("j")]]],
                        [
                          sym("zext"),
                          sym("i64"),
                          [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("no"), [sym("-"), sym("j"), 4n]]]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                ]
              ]
            ],
            [sym("set!"), sym("r"), [sym("+"), sym("r"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes256_expand_sw",
      [[sym("kp"), sym("i64")], [sym("rk"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("rc"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aes_rcon"]]]]],
        [sym("memcpy"), sym("rk"), [sym("i64->ptr"), sym("kp")], 32n],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 8n]],
          [
            sym("while"),
            [sym("<"), sym("i"), 60n],
            [
              sym("let*"),
              [
                [
                  sym("prev"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [sym("load"), sym("i32"), sym("rk"), [sym("*"), [sym("-"), sym("i"), 1n], 4n]]
                  ]
                ],
                [sym("m"), sym("i64"), [sym("and"), sym("i"), 7n]],
                [sym("rot"), sym("i64"), [sym("or"), [sym("shr"), sym("prev"), 8n], [sym("shl"), sym("prev"), 24n]]],
                [
                  sym("tw"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), sym("m"), 0n],
                    [
                      sym("xor"),
                      [sym("call"), "rt_w1d_aes_sub_bytes", sym("rot")],
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i8"), sym("rc"), [sym("-"), [sym("shr"), sym("i"), 3n], 1n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("m"), 4n],
                      [sym("call"), "rt_w1d_aes_sub_bytes", sym("prev")],
                      sym("prev")
                    ]
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("rk"),
                [sym("*"), sym("i"), 4n],
                [
                  sym("trunc"),
                  sym("i32"),
                  [
                    sym("xor"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i32"), sym("rk"), [sym("*"), [sym("-"), sym("i"), 8n], 4n]]
                    ],
                    sym("tw")
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_xtime",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("hi"), sym("i64"), [sym("and"), [sym("shr"), sym("x"), 7n], 1n]],
          [sym("m"), sym("i64"), [sym("-"), 0n, sym("hi")]]
        ],
        [
          sym("ret"),
          [sym("and"), [sym("xor"), [sym("shl"), sym("x"), 1n], [sym("and"), sym("m"), 27n]], 255n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_enc_sw",
      [
        [sym("rk"), sym("ptr")],
        [sym("nr"), sym("i64")],
        [sym("inp"), sym("i64")],
        [sym("outp"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("st"), sym("ptr"), [sym("alloca"), 32n]],
          [sym("ip"), sym("ptr"), [sym("i64->ptr"), sym("inp")]],
          [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("outp")]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 16n],
          [
            sym("store"),
            sym("i8"),
            sym("st"),
            sym("i"),
            [
              sym("trunc"),
              sym("i8"),
              [
                sym("xor"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ip"), sym("i")]],
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), sym("i")]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("let"),
          [[sym("r"), sym("i64"), 1n]],
          [
            sym("while"),
            [sym("<="), sym("r"), sym("nr")],
            [
              sym("let"),
              [[sym("ro"), sym("i64"), [sym("*"), sym("r"), 16n]]],
              [
                sym("store"),
                sym("i64"),
                sym("st"),
                0n,
                [sym("call"), "rt_w1d_aes_sub_bytes", [sym("load"), sym("i64"), sym("st"), 0n]]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("st"),
                8n,
                [sym("call"), "rt_w1d_aes_sub_bytes", [sym("load"), sym("i64"), sym("st"), 8n]]
              ],
              [sym("store"), sym("i8"), sym("st"), 16n, [sym("load"), sym("i8"), sym("st"), 0n]],
              [sym("store"), sym("i8"), sym("st"), 17n, [sym("load"), sym("i8"), sym("st"), 5n]],
              [sym("store"), sym("i8"), sym("st"), 18n, [sym("load"), sym("i8"), sym("st"), 10n]],
              [sym("store"), sym("i8"), sym("st"), 19n, [sym("load"), sym("i8"), sym("st"), 15n]],
              [sym("store"), sym("i8"), sym("st"), 20n, [sym("load"), sym("i8"), sym("st"), 4n]],
              [sym("store"), sym("i8"), sym("st"), 21n, [sym("load"), sym("i8"), sym("st"), 9n]],
              [sym("store"), sym("i8"), sym("st"), 22n, [sym("load"), sym("i8"), sym("st"), 14n]],
              [sym("store"), sym("i8"), sym("st"), 23n, [sym("load"), sym("i8"), sym("st"), 3n]],
              [sym("store"), sym("i8"), sym("st"), 24n, [sym("load"), sym("i8"), sym("st"), 8n]],
              [sym("store"), sym("i8"), sym("st"), 25n, [sym("load"), sym("i8"), sym("st"), 13n]],
              [sym("store"), sym("i8"), sym("st"), 26n, [sym("load"), sym("i8"), sym("st"), 2n]],
              [sym("store"), sym("i8"), sym("st"), 27n, [sym("load"), sym("i8"), sym("st"), 7n]],
              [sym("store"), sym("i8"), sym("st"), 28n, [sym("load"), sym("i8"), sym("st"), 12n]],
              [sym("store"), sym("i8"), sym("st"), 29n, [sym("load"), sym("i8"), sym("st"), 1n]],
              [sym("store"), sym("i8"), sym("st"), 30n, [sym("load"), sym("i8"), sym("st"), 6n]],
              [sym("store"), sym("i8"), sym("st"), 31n, [sym("load"), sym("i8"), sym("st"), 11n]],
              [
                sym("if"),
                [sym("<"), sym("r"), sym("nr")],
                [
                  sym("let"),
                  [[sym("c"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("c"), 16n],
                    [
                      sym("let*"),
                      [
                        [
                          sym("a0"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 16n, sym("c")]]]
                        ],
                        [
                          sym("a1"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 17n, sym("c")]]]
                        ],
                        [
                          sym("a2"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 18n, sym("c")]]]
                        ],
                        [
                          sym("a3"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 19n, sym("c")]]]
                        ],
                        [
                          sym("t0"),
                          sym("i64"),
                          [sym("xor"), [sym("xor"), sym("a0"), sym("a1")], [sym("xor"), sym("a2"), sym("a3")]]
                        ],
                        [sym("x0"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a0"), sym("a1")]]],
                        [sym("x1"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a1"), sym("a2")]]],
                        [sym("x2"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a2"), sym("a3")]]],
                        [sym("x3"), sym("i64"), [sym("call"), "rt_w1d_aes_xtime", [sym("xor"), sym("a3"), sym("a0")]]]
                      ],
                      [
                        sym("store"),
                        sym("i8"),
                        sym("st"),
                        sym("c"),
                        [
                          sym("trunc"),
                          sym("i8"),
                          [
                            sym("xor"),
                            [sym("xor"), sym("a0"), [sym("xor"), sym("t0"), sym("x0")]],
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), sym("c")]]]
                          ]
                        ]
                      ],
                      [
                        sym("store"),
                        sym("i8"),
                        sym("st"),
                        [sym("+"), sym("c"), 1n],
                        [
                          sym("trunc"),
                          sym("i8"),
                          [
                            sym("xor"),
                            [sym("xor"), sym("a1"), [sym("xor"), sym("t0"), sym("x1")]],
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), [sym("+"), sym("c"), 1n]]]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("store"),
                        sym("i8"),
                        sym("st"),
                        [sym("+"), sym("c"), 2n],
                        [
                          sym("trunc"),
                          sym("i8"),
                          [
                            sym("xor"),
                            [sym("xor"), sym("a2"), [sym("xor"), sym("t0"), sym("x2")]],
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), [sym("+"), sym("c"), 2n]]]
                            ]
                          ]
                        ]
                      ],
                      [
                        sym("store"),
                        sym("i8"),
                        sym("st"),
                        [sym("+"), sym("c"), 3n],
                        [
                          sym("trunc"),
                          sym("i8"),
                          [
                            sym("xor"),
                            [sym("xor"), sym("a3"), [sym("xor"), sym("t0"), sym("x3")]],
                            [
                              sym("zext"),
                              sym("i64"),
                              [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), [sym("+"), sym("c"), 3n]]]
                            ]
                          ]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("c"), [sym("+"), sym("c"), 4n]]
                  ]
                ],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), 16n],
                    [
                      sym("store"),
                      sym("i8"),
                      sym("op"),
                      sym("k"),
                      [
                        sym("trunc"),
                        sym("i8"),
                        [
                          sym("xor"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("st"), [sym("+"), 16n, sym("k")]]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("rk"), [sym("+"), sym("ro"), sym("k")]]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("r"), [sym("+"), sym("r"), 1n]]
          ]
        ]
      ]
    ]
  ];
}

/** Portable GHASH + AES-128/256-GCM fallback (`rt_w1d_ghash_mul_sw`, `rt_w1d_ghash_update_sw`, `rt_w1d_aes_gcm_sw`). */
// local
function xaAirRtW1dAeadGcmSw(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_ghash_mul_sw",
      [[sym("x"), sym("ptr")], [sym("h"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("xh"), sym("i64"), [sym("load"), sym("i64"), sym("x"), 0n]],
          [sym("xl"), sym("i64"), [sym("load"), sym("i64"), sym("x"), 8n]],
          [sym("vh"), sym("i64"), [sym("load"), sym("i64"), sym("h"), 0n]],
          [sym("vl"), sym("i64"), [sym("load"), sym("i64"), sym("h"), 8n]],
          [sym("zh"), sym("i64"), 0n],
          [sym("zl"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 128n],
          [
            sym("let*"),
            [
              [
                sym("bit"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("<"), sym("i"), 64n],
                  [sym("and"), [sym("shr"), sym("xh"), [sym("-"), 63n, sym("i")]], 1n],
                  [sym("and"), [sym("shr"), sym("xl"), [sym("-"), 127n, sym("i")]], 1n]
                ]
              ],
              [sym("mask"), sym("i64"), [sym("-"), 0n, sym("bit")]]
            ],
            [sym("set!"), sym("zh"), [sym("xor"), sym("zh"), [sym("and"), sym("vh"), sym("mask")]]],
            [sym("set!"), sym("zl"), [sym("xor"), sym("zl"), [sym("and"), sym("vl"), sym("mask")]]],
            [
              sym("let*"),
              [
                [sym("lsb"), sym("i64"), [sym("and"), sym("vl"), 1n]],
                [sym("rm"), sym("i64"), [sym("-"), 0n, sym("lsb")]]
              ],
              [sym("set!"), sym("vl"), [sym("or"), [sym("shr"), sym("vl"), 1n], [sym("shl"), sym("vh"), 63n]]],
              [
                sym("set!"),
                sym("vh"),
                [sym("xor"), [sym("shr"), sym("vh"), 1n], [sym("and"), sym("rm"), -2233785415175766016n]]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("store"), sym("i64"), sym("x"), 0n, sym("zh")],
        [sym("store"), sym("i64"), sym("x"), 8n, sym("zl")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_ghash_update_sw",
      [[sym("x"), sym("ptr")], [sym("h"), sym("ptr")], [sym("bp"), sym("i64")], [sym("blen"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("pos"), sym("i64"), 0n], [sym("tmp"), sym("ptr"), [sym("alloca"), 16n]]],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("pos"), 16n], sym("blen")],
          [
            sym("let*"),
            [
              [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), sym("pos")]]],
              [sym("bh"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("p"), 0n]]],
              [sym("bl"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("p"), 8n]]]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("x"),
              0n,
              [sym("xor"), [sym("load"), sym("i64"), sym("x"), 0n], sym("bh")]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("x"),
              8n,
              [sym("xor"), [sym("load"), sym("i64"), sym("x"), 8n], sym("bl")]
            ],
            [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")]
          ],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
        ],
        [
          sym("if"),
          [sym("<"), sym("pos"), sym("blen")],
          [
            sym("let"),
            [[sym("rem"), sym("i64"), [sym("-"), sym("blen"), sym("pos")]]],
            [sym("store"), sym("i64"), sym("tmp"), 0n, 0n],
            [sym("store"), sym("i64"), sym("tmp"), 8n, 0n],
            [sym("memcpy"), sym("tmp"), [sym("i64->ptr"), [sym("+"), sym("bp"), sym("pos")]], sym("rem")],
            [
              sym("store"),
              sym("i64"),
              sym("x"),
              0n,
              [
                sym("xor"),
                [sym("load"), sym("i64"), sym("x"), 0n],
                [sym("bswap64"), [sym("load"), sym("i64"), sym("tmp"), 0n]]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("x"),
              8n,
              [
                sym("xor"),
                [sym("load"), sym("i64"), sym("x"), 8n],
                [sym("bswap64"), [sym("load"), sym("i64"), sym("tmp"), 8n]]
              ]
            ],
            [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_gcm_tag_sw",
      [
        [sym("x"), sym("ptr")],
        [sym("h"), sym("ptr")],
        [sym("ej0"), sym("ptr")],
        [sym("alen"), sym("i64")],
        [sym("ilen"), sym("i64")],
        [sym("tp"), sym("ptr")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("store"),
        sym("i64"),
        sym("x"),
        0n,
        [sym("xor"), [sym("load"), sym("i64"), sym("x"), 0n], [sym("shl"), sym("alen"), 3n]]
      ],
      [
        sym("store"),
        sym("i64"),
        sym("x"),
        8n,
        [sym("xor"), [sym("load"), sym("i64"), sym("x"), 8n], [sym("shl"), sym("ilen"), 3n]]
      ],
      [sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")],
      [
        sym("store"),
        sym("i64"),
        sym("tp"),
        0n,
        [
          sym("xor"),
          [sym("bswap64"), [sym("load"), sym("i64"), sym("x"), 0n]],
          [sym("load"), sym("i64"), sym("ej0"), 0n]
        ]
      ],
      [
        sym("store"),
        sym("i64"),
        sym("tp"),
        8n,
        [
          sym("xor"),
          [sym("bswap64"), [sym("load"), sym("i64"), sym("x"), 8n]],
          [sym("load"), sym("i64"), sym("ej0"), 8n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_gcm_sw",
      [[sym("ctx"), sym("ptr")], [sym("nr"), sym("i64")]],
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
          [sym("inp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 32n]],
          [sym("ilen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40n]],
          [sym("outp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48n]],
          [sym("tagp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 56n]],
          [sym("isdec"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 64n]],
          [sym("rk"), sym("ptr"), [sym("alloca"), 240n]],
          [sym("hraw"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("h"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("x"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("j0"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("ej0"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("ks"), sym("ptr"), [sym("alloca"), 16n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("nr"), 14n],
          [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")],
          [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")]
        ],
        [sym("store"), sym("i64"), sym("hraw"), 0n, 0n],
        [sym("store"), sym("i64"), sym("hraw"), 8n, 0n],
        [
          sym("call-void"),
          "rt_w1d_aes_enc_sw",
          sym("rk"),
          sym("nr"),
          [sym("ptr->i64"), sym("hraw")],
          [sym("ptr->i64"), sym("hraw")]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("h"),
          0n,
          [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 0n]]
        ],
        [
          sym("store"),
          sym("i64"),
          sym("h"),
          8n,
          [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 8n]]
        ],
        [sym("memcpy"), sym("j0"), [sym("i64->ptr"), sym("np")], 12n],
        [sym("store"), sym("i32"), sym("j0"), 12n, [sym("bswap32"), [sym("trunc"), sym("i32"), 1n]]],
        [
          sym("call-void"),
          "rt_w1d_aes_enc_sw",
          sym("rk"),
          sym("nr"),
          [sym("ptr->i64"), sym("j0")],
          [sym("ptr->i64"), sym("ej0")]
        ],
        [sym("store"), sym("i64"), sym("x"), 0n, 0n],
        [sym("store"), sym("i64"), sym("x"), 8n, 0n],
        [sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("ap"), sym("alen")],
        [
          sym("if"),
          [sym("!="), sym("isdec"), 0n],
          [
            sym("let"),
            [[sym("tag"), sym("ptr"), [sym("alloca"), 16n]]],
            [sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("inp"), sym("ilen")],
            [
              sym("call-void"),
              "rt_w1d_gcm_tag_sw",
              sym("x"),
              sym("h"),
              sym("ej0"),
              sym("alen"),
              sym("ilen"),
              sym("tag")
            ],
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_aead_tag_eq", [sym("ptr->i64"), sym("tag")], sym("tagp")], 1n],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("ctr"), sym("i64"), 2n], [sym("pos"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("ilen")],
            [sym("store"), sym("i32"), sym("j0"), 12n, [sym("bswap32"), [sym("trunc"), sym("i32"), sym("ctr")]]],
            [sym("set!"), sym("ctr"), [sym("and"), [sym("+"), sym("ctr"), 1n], 4294967295n]],
            [
              sym("call-void"),
              "rt_w1d_aes_enc_sw",
              sym("rk"),
              sym("nr"),
              [sym("ptr->i64"), sym("j0")],
              [sym("ptr->i64"), sym("ks")]
            ],
            [
              sym("let"),
              [[sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]]],
              [
                sym("if"),
                [sym(">="), sym("rem"), 16n],
                [
                  sym("let"),
                  [
                    [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("inp"), sym("pos")]]],
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("outp"), sym("pos")]]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("op"),
                    0n,
                    [sym("xor"), [sym("load"), sym("i64"), sym("ip"), 0n], [sym("load"), sym("i64"), sym("ks"), 0n]]
                  ],
                  [
                    sym("store"),
                    sym("i64"),
                    sym("op"),
                    8n,
                    [sym("xor"), [sym("load"), sym("i64"), sym("ip"), 8n], [sym("load"), sym("i64"), sym("ks"), 8n]]
                  ],
                  [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
                ],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), 0n]],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("rem")],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), [sym("+"), sym("outp"), [sym("+"), sym("pos"), sym("k")]]],
                      0n,
                      [
                        sym("trunc"),
                        sym("i8"),
                        [
                          sym("xor"),
                          [
                            sym("zext"),
                            sym("i64"),
                            [
                              sym("load"),
                              sym("i8"),
                              [sym("i64->ptr"), [sym("+"), sym("inp"), [sym("+"), sym("pos"), sym("k")]]],
                              0n
                            ]
                          ],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ks"), sym("k")]]
                        ]
                      ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ],
                  [sym("set!"), sym("pos"), sym("ilen")]
                ]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("isdec"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("outp"), sym("ilen")],
            [
              sym("call-void"),
              "rt_w1d_gcm_tag_sw",
              sym("x"),
              sym("h"),
              sym("ej0"),
              sym("alen"),
              sym("ilen"),
              [sym("i64->ptr"), sym("tagp")]
            ]
          ]
        ],
        [sym("ret"), 1n]
      ]
    ]
  ];
}

/** Portable RFC 8439 ChaCha20 1-block and XOR stream routines (`rt_w1d_chacha20_block_sw`, `rt_w1d_chacha20_xor_sw`). */
// local
function xaAirRtW1dAeadChachaSw(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_chacha20_block_sw",
      [
        [sym("kp"), sym("i64")],
        [sym("np"), sym("i64")],
        [sym("ctr"), sym("i64")],
        [sym("out64"), sym("ptr")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("k"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
          [sym("n"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
          [sym("s0"), sym("i64"), 1634760805n],
          [sym("s1"), sym("i64"), 857760878n],
          [sym("s2"), sym("i64"), 2036477234n],
          [sym("s3"), sym("i64"), 1797285236n],
          [sym("s4"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 0n]]],
          [sym("s5"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 4n]]],
          [sym("s6"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 8n]]],
          [sym("s7"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 12n]]],
          [sym("s8"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 16n]]],
          [sym("s9"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 20n]]],
          [sym("s10"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 24n]]],
          [sym("s11"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("k"), 28n]]],
          [sym("s12"), sym("i64"), sym("ctr")],
          [sym("s13"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("n"), 0n]]],
          [sym("s14"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("n"), 4n]]],
          [sym("s15"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("n"), 8n]]],
          [sym("x0"), sym("i64"), sym("s0")],
          [sym("x1"), sym("i64"), sym("s1")],
          [sym("x2"), sym("i64"), sym("s2")],
          [sym("x3"), sym("i64"), sym("s3")],
          [sym("x4"), sym("i64"), sym("s4")],
          [sym("x5"), sym("i64"), sym("s5")],
          [sym("x6"), sym("i64"), sym("s6")],
          [sym("x7"), sym("i64"), sym("s7")],
          [sym("x8"), sym("i64"), sym("s8")],
          [sym("x9"), sym("i64"), sym("s9")],
          [sym("x10"), sym("i64"), sym("s10")],
          [sym("x11"), sym("i64"), sym("s11")],
          [sym("x12"), sym("i64"), sym("s12")],
          [sym("x13"), sym("i64"), sym("s13")],
          [sym("x14"), sym("i64"), sym("s14")],
          [sym("x15"), sym("i64"), sym("s15")],
          [sym("r"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("r"), 10n],
          [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x4")]],
          [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x0")], 16n]],
          [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x12")]],
          [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x8")], 20n]],
          [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x4")]],
          [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x0")], 24n]],
          [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x12")]],
          [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x8")], 25n]],
          [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x5")]],
          [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x1")], 16n]],
          [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x13")]],
          [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x9")], 20n]],
          [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x5")]],
          [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x1")], 24n]],
          [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x13")]],
          [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x9")], 25n]],
          [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x6")]],
          [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x2")], 16n]],
          [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x14")]],
          [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x10")], 20n]],
          [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x6")]],
          [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x2")], 24n]],
          [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x14")]],
          [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x10")], 25n]],
          [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x7")]],
          [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x3")], 16n]],
          [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x15")]],
          [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x11")], 20n]],
          [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x7")]],
          [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x3")], 24n]],
          [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x15")]],
          [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x11")], 25n]],
          [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x5")]],
          [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x0")], 16n]],
          [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x15")]],
          [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x10")], 20n]],
          [sym("set!"), sym("x0"), [sym("+"), sym("x0"), sym("x5")]],
          [sym("set!"), sym("x15"), [sym("rotr32"), [sym("xor"), sym("x15"), sym("x0")], 24n]],
          [sym("set!"), sym("x10"), [sym("+"), sym("x10"), sym("x15")]],
          [sym("set!"), sym("x5"), [sym("rotr32"), [sym("xor"), sym("x5"), sym("x10")], 25n]],
          [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x6")]],
          [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x1")], 16n]],
          [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x12")]],
          [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x11")], 20n]],
          [sym("set!"), sym("x1"), [sym("+"), sym("x1"), sym("x6")]],
          [sym("set!"), sym("x12"), [sym("rotr32"), [sym("xor"), sym("x12"), sym("x1")], 24n]],
          [sym("set!"), sym("x11"), [sym("+"), sym("x11"), sym("x12")]],
          [sym("set!"), sym("x6"), [sym("rotr32"), [sym("xor"), sym("x6"), sym("x11")], 25n]],
          [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x7")]],
          [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x2")], 16n]],
          [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x13")]],
          [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x8")], 20n]],
          [sym("set!"), sym("x2"), [sym("+"), sym("x2"), sym("x7")]],
          [sym("set!"), sym("x13"), [sym("rotr32"), [sym("xor"), sym("x13"), sym("x2")], 24n]],
          [sym("set!"), sym("x8"), [sym("+"), sym("x8"), sym("x13")]],
          [sym("set!"), sym("x7"), [sym("rotr32"), [sym("xor"), sym("x7"), sym("x8")], 25n]],
          [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x4")]],
          [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x3")], 16n]],
          [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x14")]],
          [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x9")], 20n]],
          [sym("set!"), sym("x3"), [sym("+"), sym("x3"), sym("x4")]],
          [sym("set!"), sym("x14"), [sym("rotr32"), [sym("xor"), sym("x14"), sym("x3")], 24n]],
          [sym("set!"), sym("x9"), [sym("+"), sym("x9"), sym("x14")]],
          [sym("set!"), sym("x4"), [sym("rotr32"), [sym("xor"), sym("x4"), sym("x9")], 25n]],
          [sym("set!"), sym("r"), [sym("+"), sym("r"), 1n]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          0n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x0"), sym("s0")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          4n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x1"), sym("s1")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          8n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x2"), sym("s2")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          12n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x3"), sym("s3")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          16n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x4"), sym("s4")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          20n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x5"), sym("s5")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          24n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x6"), sym("s6")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          28n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x7"), sym("s7")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          32n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x8"), sym("s8")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          36n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x9"), sym("s9")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          40n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x10"), sym("s10")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          44n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x11"), sym("s11")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          48n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x12"), sym("s12")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          52n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x13"), sym("s13")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          56n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x14"), sym("s14")]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("out64"),
          60n,
          [sym("trunc"), sym("i32"), [sym("+"), sym("x15"), sym("s15")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_chacha20_xor_sw",
      [
        [sym("kp"), sym("i64")],
        [sym("np"), sym("i64")],
        [sym("ctr"), sym("i64")],
        [sym("inp"), sym("i64")],
        [sym("ilen"), sym("i64")],
        [sym("outp"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ks"), sym("ptr"), [sym("alloca"), 64n]], [sym("pos"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("pos"), sym("ilen")],
          [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), sym("ctr"), sym("ks")],
          [sym("set!"), sym("ctr"), [sym("and"), [sym("+"), sym("ctr"), 1n], 4294967295n]],
          [
            sym("let"),
            [[sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]]],
            [
              sym("if"),
              [sym(">="), sym("rem"), 64n],
              [
                sym("let"),
                [[sym("j"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("j"), 64n],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("outp"), [sym("+"), sym("pos"), sym("j")]]],
                    0n,
                    [
                      sym("xor"),
                      [
                        sym("load"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("inp"), [sym("+"), sym("pos"), sym("j")]]],
                        0n
                      ],
                      [sym("load"), sym("i64"), sym("ks"), sym("j")]
                    ]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64n]]
              ],
              [
                sym("let"),
                [[sym("k"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), sym("rem")],
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("+"), sym("outp"), [sym("+"), sym("pos"), sym("k")]]],
                    0n,
                    [
                      sym("trunc"),
                      sym("i8"),
                      [
                        sym("xor"),
                        [
                          sym("zext"),
                          sym("i64"),
                          [
                            sym("load"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("inp"), [sym("+"), sym("pos"), sym("k")]]],
                            0n
                          ]
                        ],
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ks"), sym("k")]]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ],
                [sym("set!"), sym("pos"), sym("ilen")]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Fast constant-time 5x26-bit Poly1305 (Donna layout) for RFC 8439 AEAD MAC. */
// local
function xaAirRtW1dAeadPoly1305(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_poly1305_blk",
      [[sym("st"), sym("ptr")], [sym("bp"), sym("i64")], [sym("hibit"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("bp")]],
          [sym("t0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 0n]]],
          [sym("t1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 4n]]],
          [sym("t2"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 8n]]],
          [sym("t3"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 12n]]],
          [
            sym("h0"),
            sym("i64"),
            [sym("+"), [sym("load"), sym("i64"), sym("st"), 0n], [sym("and"), sym("t0"), 67108863n]]
          ],
          [
            sym("h1"),
            sym("i64"),
            [
              sym("+"),
              [sym("load"), sym("i64"), sym("st"), 8n],
              [sym("and"), [sym("or"), [sym("shr"), sym("t0"), 26n], [sym("shl"), sym("t1"), 6n]], 67108863n]
            ]
          ],
          [
            sym("h2"),
            sym("i64"),
            [
              sym("+"),
              [sym("load"), sym("i64"), sym("st"), 16n],
              [sym("and"), [sym("or"), [sym("shr"), sym("t1"), 20n], [sym("shl"), sym("t2"), 12n]], 67108863n]
            ]
          ],
          [
            sym("h3"),
            sym("i64"),
            [
              sym("+"),
              [sym("load"), sym("i64"), sym("st"), 24n],
              [sym("and"), [sym("or"), [sym("shr"), sym("t2"), 14n], [sym("shl"), sym("t3"), 18n]], 67108863n]
            ]
          ],
          [
            sym("h4"),
            sym("i64"),
            [
              sym("+"),
              [sym("load"), sym("i64"), sym("st"), 32n],
              [sym("or"), [sym("shr"), sym("t3"), 8n], sym("hibit")]
            ]
          ],
          [sym("r0"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 40n]],
          [sym("r1"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 48n]],
          [sym("r2"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 56n]],
          [sym("r3"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 64n]],
          [sym("r4"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 72n]],
          [sym("s1"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 80n]],
          [sym("s2"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 88n]],
          [sym("s3"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 96n]],
          [sym("s4"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 104n]],
          [
            sym("d0"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), [sym("*"), sym("h0"), sym("r0")], [sym("*"), sym("h1"), sym("s4")]],
              [
                sym("+"),
                [sym("+"), [sym("*"), sym("h2"), sym("s3")], [sym("*"), sym("h3"), sym("s2")]],
                [sym("*"), sym("h4"), sym("s1")]
              ]
            ]
          ],
          [
            sym("d1"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), [sym("*"), sym("h0"), sym("r1")], [sym("*"), sym("h1"), sym("r0")]],
              [
                sym("+"),
                [sym("+"), [sym("*"), sym("h2"), sym("s4")], [sym("*"), sym("h3"), sym("s3")]],
                [sym("*"), sym("h4"), sym("s2")]
              ]
            ]
          ],
          [
            sym("d2"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), [sym("*"), sym("h0"), sym("r2")], [sym("*"), sym("h1"), sym("r1")]],
              [
                sym("+"),
                [sym("+"), [sym("*"), sym("h2"), sym("r0")], [sym("*"), sym("h3"), sym("s4")]],
                [sym("*"), sym("h4"), sym("s3")]
              ]
            ]
          ],
          [
            sym("d3"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), [sym("*"), sym("h0"), sym("r3")], [sym("*"), sym("h1"), sym("r2")]],
              [
                sym("+"),
                [sym("+"), [sym("*"), sym("h2"), sym("r1")], [sym("*"), sym("h3"), sym("r0")]],
                [sym("*"), sym("h4"), sym("s4")]
              ]
            ]
          ],
          [
            sym("d4"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), [sym("*"), sym("h0"), sym("r4")], [sym("*"), sym("h1"), sym("r3")]],
              [
                sym("+"),
                [sym("+"), [sym("*"), sym("h2"), sym("r2")], [sym("*"), sym("h3"), sym("r1")]],
                [sym("*"), sym("h4"), sym("r0")]
              ]
            ]
          ],
          [sym("c"), sym("i64"), [sym("shr"), sym("d0"), 26n]]
        ],
        [sym("set!"), sym("h0"), [sym("and"), sym("d0"), 67108863n]],
        [sym("set!"), sym("d1"), [sym("+"), sym("d1"), sym("c")]],
        [sym("set!"), sym("c"), [sym("shr"), sym("d1"), 26n]],
        [sym("set!"), sym("h1"), [sym("and"), sym("d1"), 67108863n]],
        [sym("set!"), sym("d2"), [sym("+"), sym("d2"), sym("c")]],
        [sym("set!"), sym("c"), [sym("shr"), sym("d2"), 26n]],
        [sym("set!"), sym("h2"), [sym("and"), sym("d2"), 67108863n]],
        [sym("set!"), sym("d3"), [sym("+"), sym("d3"), sym("c")]],
        [sym("set!"), sym("c"), [sym("shr"), sym("d3"), 26n]],
        [sym("set!"), sym("h3"), [sym("and"), sym("d3"), 67108863n]],
        [sym("set!"), sym("d4"), [sym("+"), sym("d4"), sym("c")]],
        [sym("set!"), sym("c"), [sym("shr"), sym("d4"), 26n]],
        [sym("set!"), sym("h4"), [sym("and"), sym("d4"), 67108863n]],
        [sym("set!"), sym("h0"), [sym("+"), sym("h0"), [sym("*"), sym("c"), 5n]]],
        [sym("set!"), sym("c"), [sym("shr"), sym("h0"), 26n]],
        [sym("set!"), sym("h0"), [sym("and"), sym("h0"), 67108863n]],
        [sym("set!"), sym("h1"), [sym("+"), sym("h1"), sym("c")]],
        [sym("store"), sym("i64"), sym("st"), 0n, sym("h0")],
        [sym("store"), sym("i64"), sym("st"), 8n, sym("h1")],
        [sym("store"), sym("i64"), sym("st"), 16n, sym("h2")],
        [sym("store"), sym("i64"), sym("st"), 24n, sym("h3")],
        [sym("store"), sym("i64"), sym("st"), 32n, sym("h4")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_poly1305_padded",
      [[sym("st"), sym("ptr")], [sym("bp"), sym("i64")], [sym("blen"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("pos"), sym("i64"), 0n], [sym("tmp"), sym("ptr"), [sym("alloca"), 16n]]],
        [
          sym("while"),
          [sym("<="), [sym("+"), sym("pos"), 16n], sym("blen")],
          [sym("call-void"), "rt_w1d_poly1305_blk", sym("st"), [sym("+"), sym("bp"), sym("pos")], 16777216n],
          [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
        ],
        [
          sym("if"),
          [sym("<"), sym("pos"), sym("blen")],
          [
            sym("let"),
            [[sym("rem"), sym("i64"), [sym("-"), sym("blen"), sym("pos")]]],
            [sym("store"), sym("i64"), sym("tmp"), 0n, 0n],
            [sym("store"), sym("i64"), sym("tmp"), 8n, 0n],
            [sym("memcpy"), sym("tmp"), [sym("i64->ptr"), [sym("+"), sym("bp"), sym("pos")]], sym("rem")],
            [sym("call-void"), "rt_w1d_poly1305_blk", sym("st"), [sym("ptr->i64"), sym("tmp")], 16777216n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_poly1305_aead",
      [
        [sym("otk"), sym("ptr")],
        [sym("ap"), sym("i64")],
        [sym("alen"), sym("i64")],
        [sym("cp"), sym("i64")],
        [sym("clen"), sym("i64")],
        [sym("tagp"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("st"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("lb"), sym("ptr"), [sym("alloca"), 16n]],
          [
            sym("t0"),
            sym("i64"),
            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 0n]], 268435455n]
          ],
          [
            sym("t1"),
            sym("i64"),
            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 4n]], 268435452n]
          ],
          [
            sym("t2"),
            sym("i64"),
            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 8n]], 268435452n]
          ],
          [
            sym("t3"),
            sym("i64"),
            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 12n]], 268435452n]
          ],
          [sym("r0"), sym("i64"), [sym("and"), sym("t0"), 67108863n]],
          [
            sym("r1"),
            sym("i64"),
            [sym("and"), [sym("or"), [sym("shr"), sym("t0"), 26n], [sym("shl"), sym("t1"), 6n]], 67108863n]
          ],
          [
            sym("r2"),
            sym("i64"),
            [sym("and"), [sym("or"), [sym("shr"), sym("t1"), 20n], [sym("shl"), sym("t2"), 12n]], 67108863n]
          ],
          [
            sym("r3"),
            sym("i64"),
            [sym("and"), [sym("or"), [sym("shr"), sym("t2"), 14n], [sym("shl"), sym("t3"), 18n]], 67108863n]
          ],
          [sym("r4"), sym("i64"), [sym("shr"), sym("t3"), 8n]]
        ],
        [sym("store"), sym("i64"), sym("st"), 0n, 0n],
        [sym("store"), sym("i64"), sym("st"), 8n, 0n],
        [sym("store"), sym("i64"), sym("st"), 16n, 0n],
        [sym("store"), sym("i64"), sym("st"), 24n, 0n],
        [sym("store"), sym("i64"), sym("st"), 32n, 0n],
        [sym("store"), sym("i64"), sym("st"), 40n, sym("r0")],
        [sym("store"), sym("i64"), sym("st"), 48n, sym("r1")],
        [sym("store"), sym("i64"), sym("st"), 56n, sym("r2")],
        [sym("store"), sym("i64"), sym("st"), 64n, sym("r3")],
        [sym("store"), sym("i64"), sym("st"), 72n, sym("r4")],
        [sym("store"), sym("i64"), sym("st"), 80n, [sym("*"), sym("r1"), 5n]],
        [sym("store"), sym("i64"), sym("st"), 88n, [sym("*"), sym("r2"), 5n]],
        [sym("store"), sym("i64"), sym("st"), 96n, [sym("*"), sym("r3"), 5n]],
        [sym("store"), sym("i64"), sym("st"), 104n, [sym("*"), sym("r4"), 5n]],
        [sym("call-void"), "rt_w1d_poly1305_padded", sym("st"), sym("ap"), sym("alen")],
        [sym("call-void"), "rt_w1d_poly1305_padded", sym("st"), sym("cp"), sym("clen")],
        [sym("store"), sym("i64"), sym("lb"), 0n, sym("alen")],
        [sym("store"), sym("i64"), sym("lb"), 8n, sym("clen")],
        [sym("call-void"), "rt_w1d_poly1305_blk", sym("st"), [sym("ptr->i64"), sym("lb")], 16777216n],
        [
          sym("let*"),
          [
            [sym("h0"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
            [sym("h1"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8n]],
            [sym("h2"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16n]],
            [sym("h3"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24n]],
            [sym("h4"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]],
            [sym("c"), sym("i64"), [sym("shr"), sym("h1"), 26n]]
          ],
          [sym("set!"), sym("h1"), [sym("and"), sym("h1"), 67108863n]],
          [sym("set!"), sym("h2"), [sym("+"), sym("h2"), sym("c")]],
          [sym("set!"), sym("c"), [sym("shr"), sym("h2"), 26n]],
          [sym("set!"), sym("h2"), [sym("and"), sym("h2"), 67108863n]],
          [sym("set!"), sym("h3"), [sym("+"), sym("h3"), sym("c")]],
          [sym("set!"), sym("c"), [sym("shr"), sym("h3"), 26n]],
          [sym("set!"), sym("h3"), [sym("and"), sym("h3"), 67108863n]],
          [sym("set!"), sym("h4"), [sym("+"), sym("h4"), sym("c")]],
          [sym("set!"), sym("c"), [sym("shr"), sym("h4"), 26n]],
          [sym("set!"), sym("h4"), [sym("and"), sym("h4"), 67108863n]],
          [sym("set!"), sym("h0"), [sym("+"), sym("h0"), [sym("*"), sym("c"), 5n]]],
          [sym("set!"), sym("c"), [sym("shr"), sym("h0"), 26n]],
          [sym("set!"), sym("h0"), [sym("and"), sym("h0"), 67108863n]],
          [sym("set!"), sym("h1"), [sym("+"), sym("h1"), sym("c")]],
          [
            sym("let*"),
            [
              [sym("g0"), sym("i64"), [sym("+"), sym("h0"), 5n]],
              [sym("gc"), sym("i64"), [sym("shr"), sym("g0"), 26n]],
              [sym("g1"), sym("i64"), [sym("+"), sym("h1"), sym("gc")]],
              [sym("gc1"), sym("i64"), [sym("shr"), sym("g1"), 26n]],
              [sym("g2"), sym("i64"), [sym("+"), sym("h2"), sym("gc1")]],
              [sym("gc2"), sym("i64"), [sym("shr"), sym("g2"), 26n]],
              [sym("g3"), sym("i64"), [sym("+"), sym("h3"), sym("gc2")]],
              [sym("gc3"), sym("i64"), [sym("shr"), sym("g3"), 26n]],
              [sym("g4"), sym("i64"), [sym("-"), [sym("+"), sym("h4"), sym("gc3")], 67108864n]],
              [sym("mask"), sym("i64"), [sym("-"), [sym("shr"), sym("g4"), 63n], 1n]],
              [sym("nmask"), sym("i64"), [sym("xor"), sym("mask"), -1n]]
            ],
            [
              sym("set!"),
              sym("h0"),
              [
                sym("or"),
                [sym("and"), sym("h0"), sym("nmask")],
                [sym("and"), sym("g0"), [sym("and"), sym("mask"), 67108863n]]
              ]
            ],
            [
              sym("set!"),
              sym("h1"),
              [
                sym("or"),
                [sym("and"), sym("h1"), sym("nmask")],
                [sym("and"), sym("g1"), [sym("and"), sym("mask"), 67108863n]]
              ]
            ],
            [
              sym("set!"),
              sym("h2"),
              [
                sym("or"),
                [sym("and"), sym("h2"), sym("nmask")],
                [sym("and"), sym("g2"), [sym("and"), sym("mask"), 67108863n]]
              ]
            ],
            [
              sym("set!"),
              sym("h3"),
              [
                sym("or"),
                [sym("and"), sym("h3"), sym("nmask")],
                [sym("and"), sym("g3"), [sym("and"), sym("mask"), 67108863n]]
              ]
            ],
            [
              sym("set!"),
              sym("h4"),
              [sym("or"), [sym("and"), sym("h4"), sym("nmask")], [sym("and"), sym("g4"), sym("mask")]]
            ],
            [
              sym("let*"),
              [
                [
                  sym("f0"),
                  sym("i64"),
                  [
                    sym("+"),
                    [sym("and"), [sym("or"), sym("h0"), [sym("shl"), sym("h1"), 26n]], 4294967295n],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 16n]]
                  ]
                ],
                [
                  sym("f1"),
                  sym("i64"),
                  [
                    sym("+"),
                    [
                      sym("+"),
                      [sym("and"), [sym("or"), [sym("shr"), sym("h1"), 6n], [sym("shl"), sym("h2"), 20n]], 4294967295n],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 20n]]
                    ],
                    [sym("shr"), sym("f0"), 32n]
                  ]
                ],
                [
                  sym("f2"),
                  sym("i64"),
                  [
                    sym("+"),
                    [
                      sym("+"),
                      [sym("and"), [sym("or"), [sym("shr"), sym("h2"), 12n], [sym("shl"), sym("h3"), 14n]], 4294967295n],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 24n]]
                    ],
                    [sym("shr"), sym("f1"), 32n]
                  ]
                ],
                [
                  sym("f3"),
                  sym("i64"),
                  [
                    sym("+"),
                    [
                      sym("+"),
                      [sym("and"), [sym("or"), [sym("shr"), sym("h3"), 18n], [sym("shl"), sym("h4"), 8n]], 4294967295n],
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("otk"), 28n]]
                    ],
                    [sym("shr"), sym("f2"), 32n]
                  ]
                ],
                [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tagp")]]
              ],
              [sym("store"), sym("i32"), sym("tp"), 0n, [sym("trunc"), sym("i32"), sym("f0")]],
              [sym("store"), sym("i32"), sym("tp"), 4n, [sym("trunc"), sym("i32"), sym("f1")]],
              [sym("store"), sym("i32"), sym("tp"), 8n, [sym("trunc"), sym("i32"), sym("f2")]],
              [sym("store"), sym("i32"), sym("tp"), 12n, [sym("trunc"), sym("i32"), sym("f3")]]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Lazy HW capability fetch, CT tag compare, and AES-128 ECB plus AES-128/256 GCM builtin entrypoints. */
// local
function xaAirRtW1dAeadAesBuiltins(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_aead_hw_flags",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]]],
          [sym("f"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0n]]
        ],
        [sym("if"), [sym("!="), sym("f"), 0n], [sym("ret"), sym("f")]],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("call"), "rt_aead_hw_probe", 0n]]],
          [sym("store"), sym("i64"), sym("p"), 0n, sym("v")],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aead_tag_eq",
      [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("pa"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
          [sym("pb"), sym("ptr"), [sym("i64->ptr"), sym("b")]],
          [
            sym("d"),
            sym("i64"),
            [
              sym("or"),
              [sym("xor"), [sym("load"), sym("i64"), sym("pa"), 0n], [sym("load"), sym("i64"), sym("pb"), 0n]],
              [sym("xor"), [sym("load"), sym("i64"), sym("pa"), 8n], [sym("load"), sym("i64"), sym("pb"), 8n]]
            ]
          ]
        ],
        [sym("ret"), [sym("if"), [sym("=="), sym("d"), 0n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_gcm_dispatch",
      [[sym("ctx"), sym("ptr")], [sym("nr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 2n], 0n],
        [
          sym("if"),
          [sym("=="), sym("nr"), 14n],
          [sym("ret"), [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]]],
          [sym("ret"), [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]]
        ]
      ],
      [sym("ret"), [sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), sym("nr")]]
    ],
    [
      sym("routine"),
      "rt_b_bytes_aes128_ecb_block",
      [[sym("key"), sym("val")], [sym("blk"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("blk")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wb"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n], 16n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_key"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2n]], 8n], 16n],
          [
            sym("progn"),
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_aead_bad_blk"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [sym("call-void"), "rt_w1d_sb_charge", 1n]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 16n]],
            [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n]],
            [sym("bp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("blk")], 2n], 16n]],
            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
            [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
          ],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("fl"), 2n], 0n],
            [
              sym("let"),
              [[sym("ctx"), sym("ptr"), [sym("alloca"), 24n]]],
              [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
              [sym("store"), sym("i64"), sym("ctx"), 8n, sym("bp")],
              [sym("store"), sym("i64"), sym("ctx"), 16n, sym("op")],
              [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ctx")]]]],
                [sym("set!"), sym("rc"), sym("rc")]
              ]
            ],
            [
              sym("let"),
              [[sym("rk"), sym("ptr"), [sym("alloca"), 176n]]],
              [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
              [sym("call-void"), "rt_w1d_aes_enc_sw", sym("rk"), 10n, sym("bp"), sym("op")]
            ]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_gcm_seal_k",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("pt"), sym("val")],
        [sym("klen"), sym("i64")]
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
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n],
            sym("klen")
          ],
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
            [sym(">"), sym("plen"), 68719476704n],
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
              [sym("ctx"), sym("ptr"), [sym("alloca"), 72n]]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("ctx"),
              0n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("ctx"),
              8n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("ctx"),
              16n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n]
            ],
            [sym("store"), sym("i64"), sym("ctx"), 24n, sym("alen")],
            [
              sym("store"),
              sym("i64"),
              sym("ctx"),
              32n,
              [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2n], 16n]
            ],
            [sym("store"), sym("i64"), sym("ctx"), 40n, sym("plen")],
            [sym("store"), sym("i64"), sym("ctx"), 48n, sym("op")],
            [sym("store"), sym("i64"), sym("ctx"), 56n, [sym("+"), sym("op"), sym("plen")]],
            [sym("store"), sym("i64"), sym("ctx"), 64n, 0n],
            [
              sym("if"),
              [
                sym("=="),
                [
                  sym("call"),
                  "rt_w1d_aes_gcm_dispatch",
                  sym("ctx"),
                  [sym("if"), [sym("=="), sym("klen"), 32n], 14n, 10n]
                ],
                1n
              ],
              [sym("ret"), sym("out")],
              [sym("ret"), [null]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_aes_gcm_open_k",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("ct"), sym("val")],
        [sym("klen"), sym("i64")]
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
          [
            sym("!="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n],
            sym("klen")
          ],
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
          [sym("if"), [sym(">"), sym("clen0"), 68719476720n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16n]]],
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
                [sym("ctx"), sym("ptr"), [sym("alloca"), 72n]]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("ctx"),
                0n,
                [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("ctx"),
                8n,
                [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("ctx"),
                16n,
                [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n]
              ],
              [sym("store"), sym("i64"), sym("ctx"), 24n, sym("alen")],
              [sym("store"), sym("i64"), sym("ctx"), 32n, sym("cp")],
              [sym("store"), sym("i64"), sym("ctx"), 40n, sym("clen")],
              [
                sym("store"),
                sym("i64"),
                sym("ctx"),
                48n,
                [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]
              ],
              [sym("store"), sym("i64"), sym("ctx"), 56n, [sym("+"), sym("cp"), sym("clen")]],
              [sym("store"), sym("i64"), sym("ctx"), 64n, 1n],
              [
                sym("if"),
                [
                  sym("=="),
                  [
                    sym("call"),
                    "rt_w1d_aes_gcm_dispatch",
                    sym("ctx"),
                    [sym("if"), [sym("=="), sym("klen"), 32n], 14n, 10n]
                  ],
                  1n
                ],
                [sym("ret"), sym("out")],
                [sym("ret"), [null]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_aes128_gcm_seal",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("pt"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1d_aes_gcm_seal_k", sym("key"), sym("nonce"), sym("aad"), sym("pt"), 16n]
    ],
    [
      sym("routine"),
      "rt_b_bytes_aes128_gcm_open",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("ct"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1d_aes_gcm_open_k", sym("key"), sym("nonce"), sym("aad"), sym("ct"), 16n]
    ],
    [
      sym("routine"),
      "rt_b_bytes_aes256_gcm_seal",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("pt"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1d_aes_gcm_seal_k", sym("key"), sym("nonce"), sym("aad"), sym("pt"), 32n]
    ],
    [
      sym("routine"),
      "rt_b_bytes_aes256_gcm_open",
      [
        [sym("key"), sym("val")],
        [sym("nonce"), sym("val")],
        [sym("aad"), sym("val")],
        [sym("ct"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_w1d_aes_gcm_open_k", sym("key"), sym("nonce"), sym("aad"), sym("ct"), 32n]
    ]
  ];
}

/** ChaCha20-Poly1305 XOR dispatcher and seal/open builtin entrypoints. */
// local
function xaAirRtW1dAeadCcBuiltins(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_chacha20_xor_dispatch",
      [
        [sym("kp"), sym("i64")],
        [sym("np"), sym("i64")],
        [sym("inp"), sym("i64")],
        [sym("ilen"), sym("i64")],
        [sym("outp"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("done"), sym("i64"), 0n], [sym("ctr"), sym("i64"), 1n]],
        [
          sym("if"),
          [
            sym("and"),
            [sym(">="), sym("ilen"), 256n],
            [sym("!="), [sym("and"), [sym("call"), "rt_w1d_aead_hw_flags"], 4n], 0n]
          ],
          [
            sym("let"),
            [[sym("ctx"), sym("ptr"), [sym("alloca"), 48n]]],
            [sym("store"), sym("i64"), sym("ctx"), 0n, sym("kp")],
            [sym("store"), sym("i64"), sym("ctx"), 8n, sym("np")],
            [sym("store"), sym("i64"), sym("ctx"), 16n, 1n],
            [sym("store"), sym("i64"), sym("ctx"), 24n, sym("inp")],
            [sym("store"), sym("i64"), sym("ctx"), 32n, sym("ilen")],
            [sym("store"), sym("i64"), sym("ctx"), 40n, sym("outp")],
            [sym("set!"), sym("done"), [sym("call"), "rt_aead_chacha20_avx2", [sym("ptr->i64"), sym("ctx")]]],
            [sym("set!"), sym("ctr"), [sym("+"), 1n, [sym("shr"), sym("done"), 6n]]]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("done"), sym("ilen")],
          [
            sym("call-void"),
            "rt_w1d_chacha20_xor_sw",
            sym("kp"),
            sym("np"),
            sym("ctr"),
            [sym("+"), sym("inp"), sym("done")],
            [sym("-"), sym("ilen"), sym("done")],
            [sym("+"), sym("outp"), sym("done")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_chacha20_poly1305_seal",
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
            [sym(">"), sym("plen"), 274877906880n],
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
              [sym("+"), 1n, [sym("shr"), [sym("+"), sym("alen"), sym("plen")], 5n]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", [sym("+"), sym("plen"), 16n]]],
              [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n]],
              [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n]],
              [sym("ap"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n]],
              [sym("pp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("pt")], 2n], 16n]],
              [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
              [sym("otk"), sym("ptr"), [sym("alloca"), 64n]]
            ],
            [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0n, sym("otk")],
            [
              sym("if"),
              [sym(">"), sym("plen"), 0n],
              [
                sym("call-void"),
                "rt_w1d_chacha20_xor_dispatch",
                sym("kp"),
                sym("np"),
                sym("pp"),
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
              [sym("+"), sym("op"), sym("plen")]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_chacha20_poly1305_open",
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
          [sym("if"), [sym(">"), sym("clen0"), 274877906896n], [sym("ret"), [null]]],
          [
            sym("let"),
            [[sym("clen"), sym("i64"), [sym("-"), sym("clen0"), 16n]]],
            [
              sym("if"),
              [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [sym("+"), 1n, [sym("shr"), [sym("+"), sym("alen"), sym("clen")], 5n]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("clen")]],
                [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2n], 16n]],
                [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2n], 16n]],
                [sym("ap"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("aad")], 2n], 16n]],
                [sym("cp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("ct")], 2n], 16n]],
                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
                [sym("otk"), sym("ptr"), [sym("alloca"), 64n]],
                [sym("tag"), sym("ptr"), [sym("alloca"), 16n]]
              ],
              [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0n, sym("otk")],
              [
                sym("call-void"),
                "rt_w1d_poly1305_aead",
                sym("otk"),
                sym("ap"),
                sym("alen"),
                sym("cp"),
                sym("clen"),
                [sym("ptr->i64"), sym("tag")]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [
                    sym("call"),
                    "rt_w1d_aead_tag_eq",
                    [sym("ptr->i64"), sym("tag")],
                    [sym("+"), sym("cp"), sym("clen")]
                  ],
                  1n
                ],
                [sym("ret"), [null]]
              ],
              [
                sym("if"),
                [sym(">"), sym("clen"), 0n],
                [
                  sym("call-void"),
                  "rt_w1d_chacha20_xor_dispatch",
                  sym("kp"),
                  sym("np"),
                  sym("cp"),
                  sym("clen"),
                  sym("op")
                ]
              ],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Portable stubs for the 5 x86-64 HW leaf labels on targets without hand-written leaves (Apple, WASM, Windows). */
export function xaAirRtW1dAeadNonx64Stubs(): unknown {
  return [
    [
      sym("routine"),
      "rt_aead_hw_probe",
      [[sym("dummy"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 1n]
    ],
    [
      sym("routine"),
      "rt_aead_aes128_ecb_hw",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_aead_aes128_gcm_hw",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_aead_aes256_gcm_hw",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_aead_chacha20_avx2",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ]
  ];
}

/**
 * Linux AArch64 HW leaf stubs: the `a64-aead-hw` attribute makes the AArch64 backend replace each body with the
 * hand-written AESE/AESMC + PMULL/PMULL2 leaf from `xa_comp_aead_a64.aln` (tree-shaken with the AEAD builtins).
 */
export function xaAirRtW1dAeadA64Stubs(): unknown {
  return [
    [
      sym("routine"),
      "rt_aead_hw_probe",
      [[sym("dummy"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
      [sym("ret"), 1n]
    ],
    [
      sym("routine"),
      "rt_aead_aes128_ecb_hw",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_aead_aes128_gcm_hw",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_aead_aes256_gcm_hw",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_aead_chacha20_avx2",
      [[sym("ctx"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ]
  ];
}

/** Complete AEAD routine list merged into `xa-air-rt-w1d-routines`. */
export function xaAirRtW1dAeadRoutines(): unknown {
  return xaAppendFast(
    xaAirRtW1dAeadAesSw(),
    xaAppendFast(
      xaAirRtW1dAeadGcmSw(),
      xaAppendFast(
        xaAirRtW1dAeadChachaSw(),
        xaAppendFast(
          xaAirRtW1dAeadPoly1305(),
          xaAppendFast(xaAirRtW1dAeadAesBuiltins(), xaAirRtW1dAeadCcBuiltins())
        )
      )
    )
  );
}

