// [Alien pure view (ts) | 8 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Static modexp data: lazy CPUID flag word (8 B) and parameter validation error message. */
export function xaAirRtW1dModexpData(): unknown {
  return [
    [sym("data"), "rt_d_modexp_hw_flags", "raw", [0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]],
    [
      sym("data"),
      "rt_d_modexp_bad",
      "string",
      "bytes-modexp-ct: invalid modulus (odd >= 3, 1..512 bytes) or input length (> 512 bytes)\n"
    ]
  ];
}

/** Portable fallback stubs for targets without the x86-64 BMI2+ADX+AVX2 Montgomery leaves. */
export function xaAirRtW1dModexpNonx64Stubs(): unknown {
  return [
    [
      sym("routine"),
      "rt_modexp_hw_probe",
      [[sym("dummy"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 1n]
    ],
    [
      sym("routine"),
      "rt_mont_mul_hw",
      [
        [sym("dp"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("bp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("tp"), sym("i64")],
        [sym("nl"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_mont_sqr_hw",
      [
        [sym("dp"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("tp"), sym("i64")],
        [sym("nl"), sym("i64")],
        [sym("cnt"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_mont_gather_hw",
      [
        [sym("dp"), sym("i64")],
        [sym("tblp"), sym("i64")],
        [sym("idx"), sym("i64")],
        [sym("nl"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_mont_rmodn_hw",
      [[sym("dp"), sym("i64")], [sym("mp"), sym("i64")], [sym("tp"), sym("i64")], [sym("nl"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ]
  ];
}

/** Lazy HW dispatch probe, portable 64-bit CIOS Montgomery multiply, and mul/sqr dispatch wrappers. */
// local
function xaAirRtW1dModexpMulRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_modexp_hw_flags",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("fp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_modexp_hw_flags"]]]],
          [sym("f"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0n]]
        ],
        [sym("if"), [sym("!="), sym("f"), 0n], [sym("ret"), sym("f")]],
        [
          sym("let"),
          [[sym("v"), sym("i64"), [sym("call"), "rt_modexp_hw_probe", 0n]]],
          [sym("store"), sym("i64"), sym("fp"), 0n, sym("v")],
          [sym("ret"), sym("v")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_mont_mul_sw",
      [
        [sym("dp"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("bp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("tp"), sym("i64")],
        [sym("nl"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
          [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("ap")]],
          [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("bp")]],
          [sym("n"), sym("ptr"), [sym("i64->ptr"), sym("mp")]],
          [true, sym("ptr"), [sym("i64->ptr"), sym("tp")]],
          [sym("n0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tp")], 1040n]],
          [sym("nb"), sym("i64"), [sym("shl"), sym("nl"), 3n]],
          [sym("z"), sym("i64"), 0n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<="), sym("z"), sym("nb")],
          [sym("store"), sym("i64"), true, sym("z"), 0n],
          [sym("set!"), sym("z"), [sym("+"), sym("z"), 8n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("nb")],
          [
            sym("let"),
            [
              [sym("bi"), sym("i64"), [sym("load"), sym("i64"), sym("b"), sym("i")]],
              [sym("c"), sym("i64"), 0n],
              [sym("j"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("nb")],
              [
                sym("let*"),
                [
                  [sym("aj"), sym("i64"), [sym("load"), sym("i64"), sym("a"), sym("j")]],
                  [sym("lo"), sym("i64"), [sym("*"), sym("aj"), sym("bi")]],
                  [sym("hi"), sym("i64"), [sym("umulh"), sym("aj"), sym("bi")]],
                  [sym("tj"), sym("i64"), [sym("load"), sym("i64"), true, sym("j")]],
                  [sym("s1"), sym("i64"), [sym("+"), sym("tj"), sym("lo")]],
                  [sym("c1"), sym("i64"), [sym("select"), [sym("u<"), sym("s1"), sym("tj")], 1n, 0n]],
                  [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("c")]],
                  [sym("c2"), sym("i64"), [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1n, 0n]]
                ],
                [sym("store"), sym("i64"), true, sym("j"), sym("s2")],
                [sym("set!"), sym("c"), [sym("+"), sym("hi"), [sym("+"), sym("c1"), sym("c2")]]]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
            ],
            [
              sym("let*"),
              [
                [sym("tn"), sym("i64"), [sym("load"), sym("i64"), true, sym("nb")]],
                [sym("s3"), sym("i64"), [sym("+"), sym("tn"), sym("c")]]
              ],
              [sym("store"), sym("i64"), true, sym("nb"), sym("s3")],
              [
                sym("store"),
                sym("i64"),
                true,
                [sym("+"), sym("nb"), 8n],
                [sym("select"), [sym("u<"), sym("s3"), sym("tn")], 1n, 0n]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("m"), sym("i64"), [sym("*"), [sym("load"), sym("i64"), true, 0n], sym("n0")]],
              [sym("n0w"), sym("i64"), [sym("load"), sym("i64"), sym("n"), 0n]],
              [sym("lo0"), sym("i64"), [sym("*"), sym("m"), sym("n0w")]],
              [sym("hi0"), sym("i64"), [sym("umulh"), sym("m"), sym("n0w")]],
              [sym("s0"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), true, 0n], sym("lo0")]],
              [
                sym("c"),
                sym("i64"),
                [sym("+"), sym("hi0"), [sym("select"), [sym("u<"), sym("s0"), sym("lo0")], 1n, 0n]]
              ],
              [sym("j"), sym("i64"), 8n]
            ],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("nb")],
              [
                sym("let*"),
                [
                  [sym("nj"), sym("i64"), [sym("load"), sym("i64"), sym("n"), sym("j")]],
                  [sym("lo"), sym("i64"), [sym("*"), sym("m"), sym("nj")]],
                  [sym("hi"), sym("i64"), [sym("umulh"), sym("m"), sym("nj")]],
                  [sym("tj"), sym("i64"), [sym("load"), sym("i64"), true, sym("j")]],
                  [sym("s1"), sym("i64"), [sym("+"), sym("tj"), sym("lo")]],
                  [sym("c1"), sym("i64"), [sym("select"), [sym("u<"), sym("s1"), sym("tj")], 1n, 0n]],
                  [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("c")]],
                  [sym("c2"), sym("i64"), [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1n, 0n]]
                ],
                [sym("store"), sym("i64"), true, [sym("-"), sym("j"), 8n], sym("s2")],
                [sym("set!"), sym("c"), [sym("+"), sym("hi"), [sym("+"), sym("c1"), sym("c2")]]]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
            ],
            [
              sym("let*"),
              [
                [sym("tn"), sym("i64"), [sym("load"), sym("i64"), true, sym("nb")]],
                [sym("s3"), sym("i64"), [sym("+"), sym("tn"), sym("c")]],
                [sym("c3"), sym("i64"), [sym("select"), [sym("u<"), sym("s3"), sym("tn")], 1n, 0n]]
              ],
              [sym("store"), sym("i64"), true, [sym("-"), sym("nb"), 8n], sym("s3")],
              [
                sym("store"),
                sym("i64"),
                true,
                sym("nb"),
                [sym("+"), [sym("load"), sym("i64"), true, [sym("+"), sym("nb"), 8n]], sym("c3")]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
        ],
        [
          sym("let"),
          [[sym("bor"), sym("i64"), 0n], [sym("j"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("nb")],
            [
              sym("let*"),
              [
                [sym("tj"), sym("i64"), [sym("load"), sym("i64"), true, sym("j")]],
                [sym("nj"), sym("i64"), [sym("load"), sym("i64"), sym("n"), sym("j")]],
                [sym("d1"), sym("i64"), [sym("-"), sym("tj"), sym("nj")]],
                [sym("b1"), sym("i64"), [sym("select"), [sym("u<"), sym("tj"), sym("nj")], 1n, 0n]],
                [sym("d2"), sym("i64"), [sym("-"), sym("d1"), sym("bor")]],
                [sym("b2"), sym("i64"), [sym("select"), [sym("u<"), sym("d1"), sym("bor")], 1n, 0n]]
              ],
              [sym("store"), sym("i64"), sym("d"), sym("j"), sym("d2")],
              [sym("set!"), sym("bor"), [sym("or"), sym("b1"), sym("b2")]]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
          ],
          [
            sym("let"),
            [
              [
                sym("keep"),
                sym("i64"),
                [
                  sym("-"),
                  0n,
                  [sym("select"), [sym("u<"), [sym("load"), sym("i64"), true, sym("nb")], sym("bor")], 1n, 0n]
                ]
              ],
              [sym("k"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("k"), sym("nb")],
              [
                sym("let"),
                [
                  [sym("tv"), sym("i64"), [sym("load"), sym("i64"), true, sym("k")]],
                  [sym("dv"), sym("i64"), [sym("load"), sym("i64"), sym("d"), sym("k")]]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("d"),
                  sym("k"),
                  [sym("xor"), sym("dv"), [sym("and"), sym("keep"), [sym("xor"), sym("tv"), sym("dv")]]]
                ]
              ],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_mont_mul",
      [
        [sym("dp"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("bp"), sym("i64")],
        [sym("sb"), sym("i64")],
        [sym("nl"), sym("i64")],
        [sym("hw"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("hw"), 2n], 0n],
        [
          sym("call-void"),
          "rt_mont_mul_hw",
          sym("dp"),
          sym("ap"),
          sym("bp"),
          sym("sb"),
          [sym("+"), sym("sb"), 3072n],
          sym("nl")
        ],
        [
          sym("call-void"),
          "rt_w1d_modexp_mont_mul_sw",
          sym("dp"),
          sym("ap"),
          sym("bp"),
          sym("sb"),
          [sym("+"), sym("sb"), 3072n],
          sym("nl")
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_mont_sqr_n",
      [
        [sym("dp"), sym("i64")],
        [sym("sb"), sym("i64")],
        [sym("nl"), sym("i64")],
        [sym("cnt"), sym("i64")],
        [sym("hw"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("hw"), 2n], 0n],
        [
          sym("call-void"),
          "rt_mont_sqr_hw",
          sym("dp"),
          sym("dp"),
          sym("sb"),
          [sym("+"), sym("sb"), 3072n],
          sym("nl"),
          sym("cnt")
        ],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("cnt")],
            [
              sym("call-void"),
              "rt_w1d_modexp_mont_mul_sw",
              sym("dp"),
              sym("dp"),
              sym("dp"),
              sym("sb"),
              [sym("+"), sym("sb"), 3072n],
              sym("nl")
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ]
    ]
  ];
}

/** Constant-time limb arithmetic helpers: fused 2-pass modular doubling and modular addition. */
// local
function xaAirRtW1dModexpArithRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_modexp_dbl_mod",
      [
        [sym("dp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("tmp_p"), sym("i64")],
        [sym("nl"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
          [sym("n"), sym("ptr"), [sym("i64->ptr"), sym("mp")]],
          [sym("u"), sym("ptr"), [sym("i64->ptr"), sym("tmp_p")]],
          [sym("nb"), sym("i64"), [sym("shl"), sym("nl"), 3n]],
          [sym("carry"), sym("i64"), 0n],
          [sym("bor"), sym("i64"), 0n],
          [sym("j"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("nb")],
          [
            sym("let*"),
            [
              [sym("x"), sym("i64"), [sym("load"), sym("i64"), sym("d"), sym("j")]],
              [sym("y"), sym("i64"), [sym("or"), [sym("shl"), sym("x"), 1n], sym("carry")]],
              [sym("nj"), sym("i64"), [sym("load"), sym("i64"), sym("n"), sym("j")]],
              [sym("d1"), sym("i64"), [sym("-"), sym("y"), sym("nj")]],
              [sym("b1"), sym("i64"), [sym("select"), [sym("u<"), sym("y"), sym("nj")], 1n, 0n]],
              [sym("d2"), sym("i64"), [sym("-"), sym("d1"), sym("bor")]],
              [sym("b2"), sym("i64"), [sym("select"), [sym("u<"), sym("d1"), sym("bor")], 1n, 0n]]
            ],
            [sym("set!"), sym("carry"), [sym("shr"), sym("x"), 63n]],
            [sym("store"), sym("i64"), sym("d"), sym("j"), sym("y")],
            [sym("store"), sym("i64"), sym("u"), sym("j"), sym("d2")],
            [sym("set!"), sym("bor"), [sym("or"), sym("b1"), sym("b2")]]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
        ],
        [
          sym("let"),
          [
            [
              sym("keep"),
              sym("i64"),
              [sym("-"), 0n, [sym("select"), [sym("u<"), sym("carry"), sym("bor")], 1n, 0n]]
            ],
            [sym("k"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("nb")],
            [
              sym("let"),
              [
                [sym("xv"), sym("i64"), [sym("load"), sym("i64"), sym("d"), sym("k")]],
                [sym("uv"), sym("i64"), [sym("load"), sym("i64"), sym("u"), sym("k")]]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("d"),
                sym("k"),
                [sym("xor"), sym("uv"), [sym("and"), sym("keep"), [sym("xor"), sym("xv"), sym("uv")]]]
              ]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_add_mod",
      [
        [sym("dp"), sym("i64")],
        [sym("ap"), sym("i64")],
        [sym("bp"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("tmp_p"), sym("i64")],
        [sym("nl"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
          [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("ap")]],
          [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("bp")]],
          [sym("n"), sym("ptr"), [sym("i64->ptr"), sym("mp")]],
          [sym("u"), sym("ptr"), [sym("i64->ptr"), sym("tmp_p")]],
          [sym("nb"), sym("i64"), [sym("shl"), sym("nl"), 3n]],
          [sym("carry"), sym("i64"), 0n],
          [sym("bor"), sym("i64"), 0n],
          [sym("j"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("nb")],
          [
            sym("let*"),
            [
              [sym("aj"), sym("i64"), [sym("load"), sym("i64"), sym("a"), sym("j")]],
              [sym("bj"), sym("i64"), [sym("load"), sym("i64"), sym("b"), sym("j")]],
              [sym("s1"), sym("i64"), [sym("+"), sym("aj"), sym("bj")]],
              [sym("c1"), sym("i64"), [sym("select"), [sym("u<"), sym("s1"), sym("aj")], 1n, 0n]],
              [sym("s2"), sym("i64"), [sym("+"), sym("s1"), sym("carry")]],
              [sym("c2"), sym("i64"), [sym("select"), [sym("u<"), sym("s2"), sym("s1")], 1n, 0n]],
              [sym("nj"), sym("i64"), [sym("load"), sym("i64"), sym("n"), sym("j")]],
              [sym("d1"), sym("i64"), [sym("-"), sym("s2"), sym("nj")]],
              [sym("b1"), sym("i64"), [sym("select"), [sym("u<"), sym("s2"), sym("nj")], 1n, 0n]],
              [sym("d2"), sym("i64"), [sym("-"), sym("d1"), sym("bor")]],
              [sym("b2"), sym("i64"), [sym("select"), [sym("u<"), sym("d1"), sym("bor")], 1n, 0n]]
            ],
            [sym("store"), sym("i64"), sym("d"), sym("j"), sym("s2")],
            [sym("store"), sym("i64"), sym("u"), sym("j"), sym("d2")],
            [sym("set!"), sym("carry"), [sym("or"), sym("c1"), sym("c2")]],
            [sym("set!"), sym("bor"), [sym("or"), sym("b1"), sym("b2")]]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
        ],
        [
          sym("let"),
          [
            [
              sym("keep"),
              sym("i64"),
              [sym("-"), 0n, [sym("select"), [sym("u<"), sym("carry"), sym("bor")], 1n, 0n]]
            ],
            [sym("k"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("nb")],
            [
              sym("let"),
              [
                [sym("sv"), sym("i64"), [sym("load"), sym("i64"), sym("d"), sym("k")]],
                [sym("uv"), sym("i64"), [sym("load"), sym("i64"), sym("u"), sym("k")]]
              ],
              [
                sym("store"),
                sym("i64"),
                sym("d"),
                sym("k"),
                [sym("xor"), sym("uv"), [sym("and"), sym("keep"), [sym("xor"), sym("sv"), sym("uv")]]]
              ]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
          ]
        ]
      ]
    ]
  ];
}

/** Big-endian byte pack/unpack and constant-time masked 16-entry table gather (AVX2 + portable). */
// local
function xaAirRtW1dModexpIoRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_modexp_unpack_be",
      [
        [sym("dp"), sym("i64")],
        [sym("sp"), sym("i64")],
        [sym("blen"), sym("i64")],
        [sym("nl"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
          [sym("s"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
          [sym("nb"), sym("i64"), [sym("shl"), sym("nl"), 3n]],
          [sym("j"), sym("i64"), 0n],
          [sym("k"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("nb")],
          [sym("store"), sym("i64"), sym("d"), sym("j"), 0n],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("blen")],
          [
            sym("let*"),
            [
              [
                sym("bv"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i8"), sym("s"), [sym("-"), [sym("-"), sym("blen"), 1n], sym("k")]]
                ]
              ],
              [sym("off"), sym("i64"), [sym("shl"), [sym("shr"), sym("k"), 3n], 3n]],
              [sym("sh"), sym("i64"), [sym("shl"), [sym("and"), sym("k"), 7n], 3n]]
            ],
            [
              sym("store"),
              sym("i64"),
              sym("d"),
              sym("off"),
              [sym("or"), [sym("load"), sym("i64"), sym("d"), sym("off")], [sym("shl"), sym("bv"), sym("sh")]]
            ]
          ],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_pack_be",
      [[sym("op"), sym("i64")], [sym("sp"), sym("i64")], [sym("mlen"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("o"), sym("ptr"), [sym("i64->ptr"), sym("op")]],
          [sym("s"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
          [sym("k"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("mlen")],
          [
            sym("let*"),
            [
              [
                sym("w"),
                sym("i64"),
                [sym("load"), sym("i64"), sym("s"), [sym("shl"), [sym("shr"), sym("k"), 3n], 3n]]
              ],
              [
                sym("bv"),
                sym("i64"),
                [sym("and"), [sym("shr"), sym("w"), [sym("shl"), [sym("and"), sym("k"), 7n], 3n]], 255n]
              ]
            ],
            [
              sym("store"),
              sym("i8"),
              sym("o"),
              [sym("-"), [sym("-"), sym("mlen"), 1n], sym("k")],
              [sym("trunc"), sym("i8"), sym("bv")]
            ]
          ],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_ct_gather",
      [
        [sym("dp"), sym("i64")],
        [sym("tblp"), sym("i64")],
        [sym("idx"), sym("i64")],
        [sym("nl"), sym("i64")],
        [sym("hw"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("hw"), 2n], 0n],
        [sym("call-void"), "rt_mont_gather_hw", sym("dp"), sym("tblp"), sym("idx"), sym("nl")],
        [
          sym("let"),
          [
            [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
            [sym("nb"), sym("i64"), [sym("shl"), sym("nl"), 3n]],
            [sym("j"), sym("i64"), 0n],
            [sym("k"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("nb")],
            [sym("store"), sym("i64"), sym("d"), sym("j"), 0n],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), 16n],
            [
              sym("let*"),
              [
                [sym("diff"), sym("i64"), [sym("xor"), sym("k"), sym("idx")]],
                [sym("nz"), sym("i64"), [sym("shr"), [sym("or"), sym("diff"), [sym("-"), 0n, sym("diff")]], 63n]],
                [sym("mask"), sym("i64"), [sym("-"), sym("nz"), 1n]],
                [sym("ep"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tblp"), [sym("*"), sym("k"), sym("nb")]]]],
                [sym("o"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("<"), sym("o"), sym("nb")],
                [
                  sym("store"),
                  sym("i64"),
                  sym("d"),
                  sym("o"),
                  [
                    sym("or"),
                    [sym("load"), sym("i64"), sym("d"), sym("o")],
                    [sym("and"), [sym("load"), sym("i64"), sym("ep"), sym("o")], sym("mask")]
                  ]
                ],
                [sym("set!"), sym("o"), [sym("+"), sym("o"), 8n]]
              ]
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ]
        ]
      ]
    ]
  ];
}

/** Montgomery setup (`R mod N`, `R^2 mod N`), Horner base reduction, and 4-bit window step. */
// local
function xaAirRtW1dModexpPrepRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_modexp_setup_r2",
      [[sym("sb"), sym("i64")], [sym("nl"), sym("i64")], [sym("hw"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("omp"), sym("i64"), [sym("+"), sym("sb"), 1024n]],
          [sym("r2p"), sym("i64"), [sym("+"), sym("sb"), 512n]],
          [sym("winp"), sym("i64"), [sym("+"), sym("sb"), 2560n]],
          [sym("tmpp"), sym("i64"), [sym("+"), sym("sb"), 2048n]],
          [sym("om"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sb"), 1024n]]],
          [sym("nb"), sym("i64"), [sym("shl"), sym("nl"), 3n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("hw"), 2n], 0n],
          [sym("call-void"), "rt_mont_rmodn_hw", sym("omp"), sym("sb"), sym("tmpp"), sym("nl")],
          [
            sym("let"),
            [
              [sym("j"), sym("i64"), 0n],
              [sym("bits"), sym("i64"), [sym("shl"), sym("nl"), 6n]],
              [sym("b"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("j"), sym("nb")],
              [sym("store"), sym("i64"), sym("om"), sym("j"), 0n],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
            ],
            [sym("store"), sym("i64"), sym("om"), 0n, 1n],
            [
              sym("while"),
              [sym("<"), sym("b"), sym("bits")],
              [sym("call-void"), "rt_w1d_modexp_dbl_mod", sym("omp"), sym("sb"), sym("tmpp"), sym("nl")],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
            ]
          ]
        ],
        [sym("memcpy"), [sym("i64->ptr"), sym("winp")], sym("om"), sym("nb")],
        [sym("call-void"), "rt_w1d_modexp_dbl_mod", sym("winp"), sym("sb"), sym("tmpp"), sym("nl")],
        [sym("call-void"), "rt_w1d_modexp_mont_sqr_n", sym("winp"), sym("sb"), sym("nl"), 6n, sym("hw")],
        [sym("memcpy"), [sym("i64->ptr"), sym("r2p")], sym("om"), sym("nb")],
        [
          sym("let"),
          [[sym("e"), sym("i64"), sym("nl")]],
          [
            sym("while"),
            [sym(">"), sym("e"), 0n],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("e"), 1n], 0n],
              [
                sym("call-void"),
                "rt_w1d_modexp_mont_mul",
                sym("r2p"),
                sym("r2p"),
                sym("winp"),
                sym("sb"),
                sym("nl"),
                sym("hw")
              ]
            ],
            [sym("set!"), sym("e"), [sym("shr"), sym("e"), 1n]],
            [
              sym("if"),
              [sym(">"), sym("e"), 0n],
              [sym("call-void"), "rt_w1d_modexp_mont_sqr_n", sym("winp"), sym("sb"), sym("nl"), 1n, sym("hw")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_reduce_base",
      [
        [sym("sb"), sym("i64")],
        [sym("bp"), sym("i64")],
        [sym("blen"), sym("i64")],
        [sym("nl"), sym("i64")],
        [sym("hw"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("accp"), sym("i64"), [sym("+"), sym("sb"), 1536n]],
          [sym("r2p"), sym("i64"), [sym("+"), sym("sb"), 512n]],
          [sym("tmpp"), sym("i64"), [sym("+"), sym("sb"), 2048n]],
          [sym("winp"), sym("i64"), [sym("+"), sym("sb"), 2560n]],
          [sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("sb"), 1536n]]],
          [sym("cbytes"), sym("i64"), [sym("shl"), sym("nl"), 3n]],
          [sym("j"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), sym("cbytes")],
          [sym("store"), sym("i64"), sym("ap"), sym("j"), 0n],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
        ],
        [
          sym("if"),
          [sym(">"), sym("blen"), 0n],
          [
            sym("let"),
            [[sym("first"), sym("i64"), sym("blen")]],
            [
              sym("while"),
              [sym(">"), sym("first"), sym("cbytes")],
              [sym("set!"), sym("first"), [sym("-"), sym("first"), sym("cbytes")]]
            ],
            [sym("call-void"), "rt_w1d_modexp_unpack_be", sym("winp"), sym("bp"), sym("first"), sym("nl")],
            [
              sym("call-void"),
              "rt_w1d_modexp_mont_mul",
              sym("accp"),
              sym("winp"),
              sym("r2p"),
              sym("sb"),
              sym("nl"),
              sym("hw")
            ],
            [
              sym("let"),
              [[sym("pos"), sym("i64"), sym("first")]],
              [
                sym("while"),
                [sym("<"), sym("pos"), sym("blen")],
                [
                  sym("call-void"),
                  "rt_w1d_modexp_mont_mul",
                  sym("tmpp"),
                  sym("accp"),
                  sym("r2p"),
                  sym("sb"),
                  sym("nl"),
                  sym("hw")
                ],
                [
                  sym("call-void"),
                  "rt_w1d_modexp_unpack_be",
                  sym("winp"),
                  [sym("+"), sym("bp"), sym("pos")],
                  sym("cbytes"),
                  sym("nl")
                ],
                [
                  sym("call-void"),
                  "rt_w1d_modexp_mont_mul",
                  sym("accp"),
                  sym("winp"),
                  sym("r2p"),
                  sym("sb"),
                  sym("nl"),
                  sym("hw")
                ],
                [
                  sym("call-void"),
                  "rt_w1d_modexp_add_mod",
                  sym("accp"),
                  sym("tmpp"),
                  sym("accp"),
                  sym("sb"),
                  sym("winp"),
                  sym("nl")
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("cbytes")]]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_step4",
      [
        [sym("sb"), sym("i64")],
        [sym("nib"), sym("i64")],
        [sym("nl"), sym("i64")],
        [sym("hw"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("accp"), sym("i64"), [sym("+"), sym("sb"), 1536n]],
          [sym("winp"), sym("i64"), [sym("+"), sym("sb"), 2560n]],
          [sym("tblp"), sym("i64"), [sym("+"), sym("sb"), 4128n]]
        ],
        [sym("call-void"), "rt_w1d_modexp_mont_sqr_n", sym("accp"), sym("sb"), sym("nl"), 4n, sym("hw")],
        [
          sym("call-void"),
          "rt_w1d_modexp_ct_gather",
          sym("winp"),
          sym("tblp"),
          sym("nib"),
          sym("nl"),
          sym("hw")
        ],
        [
          sym("call-void"),
          "rt_w1d_modexp_mont_mul",
          sym("accp"),
          sym("accp"),
          sym("winp"),
          sym("sb"),
          sym("nl"),
          sym("hw")
        ]
      ]
    ]
  ];
}

/** Exponentiation driver and `bytes-modexp-ct` builtin entrypoint. */
// local
function xaAirRtW1dModexpEntryRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_modexp_raw",
      [[sym("ob"), sym("i64")], [sym("oe"), sym("i64")], [sym("om"), sym("i64")], [sym("oo"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("blen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ob")], 8n]],
          [sym("elen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oe")], 8n]],
          [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8n]],
          [sym("nl"), sym("i64"), [sym("shr"), [sym("+"), sym("mlen"), 7n], 3n]],
          [sym("stride"), sym("i64"), [sym("shl"), sym("nl"), 3n]],
          [sym("hw"), sym("i64"), [sym("call"), "rt_w1d_modexp_hw_flags"]],
          [sym("scr"), sym("ptr"), [sym("alloca"), 12800n]],
          [sym("sb"), sym("i64"), [sym("ptr->i64"), sym("scr")]],
          [sym("omp"), sym("i64"), [sym("+"), sym("sb"), 1024n]],
          [sym("accp"), sym("i64"), [sym("+"), sym("sb"), 1536n]],
          [sym("tmpp"), sym("i64"), [sym("+"), sym("sb"), 2048n]],
          [sym("winp"), sym("i64"), [sym("+"), sym("sb"), 2560n]],
          [sym("tblp"), sym("i64"), [sym("+"), sym("sb"), 4128n]]
        ],
        [
          sym("call-void"),
          "rt_w1d_modexp_unpack_be",
          sym("sb"),
          [sym("+"), sym("om"), 16n],
          sym("mlen"),
          sym("nl")
        ],
        [
          sym("let*"),
          [
            [sym("w0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0n]],
            [sym("inv"), sym("i64"), 1n]
          ],
          [sym("set!"), sym("inv"), [sym("*"), sym("inv"), [sym("-"), 2n, [sym("*"), sym("w0"), sym("inv")]]]],
          [sym("set!"), sym("inv"), [sym("*"), sym("inv"), [sym("-"), 2n, [sym("*"), sym("w0"), sym("inv")]]]],
          [sym("set!"), sym("inv"), [sym("*"), sym("inv"), [sym("-"), 2n, [sym("*"), sym("w0"), sym("inv")]]]],
          [sym("set!"), sym("inv"), [sym("*"), sym("inv"), [sym("-"), 2n, [sym("*"), sym("w0"), sym("inv")]]]],
          [sym("set!"), sym("inv"), [sym("*"), sym("inv"), [sym("-"), 2n, [sym("*"), sym("w0"), sym("inv")]]]],
          [sym("set!"), sym("inv"), [sym("*"), sym("inv"), [sym("-"), 2n, [sym("*"), sym("w0"), sym("inv")]]]],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("sb"), 3072n]],
            1040n,
            [sym("-"), 0n, sym("inv")]
          ]
        ],
        [sym("call-void"), "rt_w1d_modexp_setup_r2", sym("sb"), sym("nl"), sym("hw")],
        [
          sym("call-void"),
          "rt_w1d_modexp_reduce_base",
          sym("sb"),
          [sym("+"), sym("ob"), 16n],
          sym("blen"),
          sym("nl"),
          sym("hw")
        ],
        [sym("memcpy"), [sym("i64->ptr"), sym("tblp")], [sym("i64->ptr"), sym("omp")], sym("stride")],
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), sym("tblp"), sym("stride")]],
          [sym("i64->ptr"), sym("accp")],
          sym("stride")
        ],
        [
          sym("let"),
          [[sym("k"), sym("i64"), 2n]],
          [
            sym("while"),
            [sym("<"), sym("k"), 16n],
            [
              sym("call-void"),
              "rt_w1d_modexp_mont_mul",
              [sym("+"), sym("tblp"), [sym("*"), sym("k"), sym("stride")]],
              [sym("+"), sym("tblp"), [sym("*"), [sym("-"), sym("k"), 1n], sym("stride")]],
              [sym("+"), sym("tblp"), sym("stride")],
              sym("sb"),
              sym("nl"),
              sym("hw")
            ],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("elen"), 0n],
          [sym("memcpy"), [sym("i64->ptr"), sym("accp")], [sym("i64->ptr"), sym("omp")], sym("stride")],
          [
            sym("let*"),
            [
              [sym("es"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("oe"), 16n]]],
              [sym("b0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("es"), 0n]]],
              [sym("i"), sym("i64"), 1n]
            ],
            [
              sym("call-void"),
              "rt_w1d_modexp_ct_gather",
              sym("accp"),
              sym("tblp"),
              [sym("shr"), sym("b0"), 4n],
              sym("nl"),
              sym("hw")
            ],
            [
              sym("call-void"),
              "rt_w1d_modexp_step4",
              sym("sb"),
              [sym("and"), sym("b0"), 15n],
              sym("nl"),
              sym("hw")
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("elen")],
              [
                sym("let"),
                [[sym("eb"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("es"), sym("i")]]]],
                [
                  sym("call-void"),
                  "rt_w1d_modexp_step4",
                  sym("sb"),
                  [sym("shr"), sym("eb"), 4n],
                  sym("nl"),
                  sym("hw")
                ],
                [
                  sym("call-void"),
                  "rt_w1d_modexp_step4",
                  sym("sb"),
                  [sym("and"), sym("eb"), 15n],
                  sym("nl"),
                  sym("hw")
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("j"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("j"), sym("stride")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("winp")], sym("j"), 0n],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("winp")], 0n, 1n],
        [
          sym("call-void"),
          "rt_w1d_modexp_mont_mul",
          sym("tmpp"),
          sym("accp"),
          sym("winp"),
          sym("sb"),
          sym("nl"),
          sym("hw")
        ],
        [sym("call-void"), "rt_w1d_modexp_pack_be", [sym("+"), sym("oo"), 16n], sym("tmpp"), sym("mlen")],
        [
          sym("call-void"),
          "rt_w1d_aead_zero_buf",
          sym("scr"),
          [sym("+"), 4128n, [sym("shl"), sym("stride"), 4n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_modexp_scrub_stack",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noinline")],
      [
        sym("let"),
        [[sym("buf"), sym("ptr"), [sym("alloca"), 14336n]]],
        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("buf"), 14336n]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_modexp_ct",
      [[sym("base"), sym("val")], [sym("exp"), sym("val")], [sym("mod"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("base")]],
          [sym("we"), sym("i64"), [sym("val->i64"), sym("exp")]],
          [sym("wm"), sym("i64"), [sym("val->i64"), sym("mod")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wb"), 7n], 2n],
            [sym("!="), [sym("and"), sym("we"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wm"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let"),
          [
            [
              sym("blen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 2n]], 8n]
            ],
            [
              sym("elen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("we"), 2n]], 8n]
            ],
            [
              sym("mlen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wm"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("u>"), [sym("-"), sym("mlen"), 1n], 511n],
              [sym("u>"), sym("blen"), 512n],
              [sym("u>"), sym("elen"), 512n]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_modexp_bad"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("mp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("wm"), 2n], 16n]]],
              [
                sym("last"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("mp0"), [sym("-"), sym("mlen"), 1n]]]
              ],
              [sym("hi_or"), sym("i64"), 0n],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), [sym("-"), sym("mlen"), 1n]],
              [
                sym("set!"),
                sym("hi_or"),
                [sym("or"), sym("hi_or"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("mp0"), sym("i")]]]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("bad"),
                  sym("i64"),
                  [
                    sym("or"),
                    [sym("xor"), [sym("and"), sym("last"), 1n], 1n],
                    [
                      sym("and"),
                      [sym("select"), [sym("=="), sym("hi_or"), 0n], 1n, 0n],
                      [sym("select"), [sym("<"), sym("last"), 3n], 1n, 0n]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("bad"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_modexp_bad"]],
                  [sym("ret"), [null]]
                ]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [
              sym("let*"),
              [
                [sym("nl"), sym("i64"), [sym("shr"), [sym("+"), sym("mlen"), 7n], 3n]],
                [sym("nl2"), sym("i64"), [sym("*"), sym("nl"), sym("nl")]]
              ],
              [
                sym("call-void"),
                "rt_w1d_sb_charge",
                [
                  sym("+"),
                  [sym("+"), 1n, [sym("shl"), sym("nl2"), 2n]],
                  [sym("shr"), [sym("*"), sym("nl2"), [sym("+"), [sym("shl"), sym("elen"), 3n], 48n]], 2n]
                ]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("mlen")]],
              [sym("ob"), sym("i64"), [sym("-"), [sym("val->i64"), sym("base")], 2n]],
              [sym("oe"), sym("i64"), [sym("-"), [sym("val->i64"), sym("exp")], 2n]],
              [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("mod")], 2n]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
            ],
            [sym("call-void"), "rt_w1d_modexp_raw", sym("ob"), sym("oe"), sym("om"), sym("oo")],
            [sym("call-void"), "rt_w1d_modexp_scrub_stack"],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ]
  ];
}

/** Complete modexp routine list merged into `xa-air-rt-w1d-routines`. */
export function xaAirRtW1dModexpRoutines(): unknown {
  return xaAppendFast(
    xaAirRtW1dModexpMulRoutines(),
    xaAppendFast(
      xaAirRtW1dModexpArithRoutines(),
      xaAppendFast(
        xaAirRtW1dModexpIoRoutines(),
        xaAppendFast(xaAirRtW1dModexpPrepRoutines(), xaAirRtW1dModexpEntryRoutines())
      )
    )
  );
}

