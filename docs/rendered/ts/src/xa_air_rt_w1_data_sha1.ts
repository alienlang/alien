// [Alien pure view (ts) | 9 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name

/** Serialize a list of unsigned 32-bit integers into little-endian bytes for static .rodata. */
// local
function xaAirRtW1dSha1U32Bytes(ws: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return reverse(acc);
  } else {
    const w = head(ws);
    return xaAirRtW1dSha1U32Bytes(tail(ws), cons(
      ((w >> 24n) & 255n),
      cons(((w >> 16n) & 255n), cons(((w >> 8n) & 255n), cons((w & 255n), acc)))
    ));
  }
}

/** Static FIPS 180-4 Section 5.3.1 SHA-1 initial hash values H0..H4 in native little-endian u32 order. */
export function xaAirRtW1dSha1Data(): unknown {
  return [
    [
      sym("data"),
      "rt_d_sha1_iv",
      "raw",
      xaAirRtW1dSha1U32Bytes([1732584193n, 4023233417n, 2562383102n, 271733878n, 3285377520n], null)
    ]
  ];
}

/** Emit the core state-update pair for one SHA-1 round `rnd` using current schedule word `w`. */
// local
function xaAirRtW1dSha1Step(rnd: unknown, va: unknown, vb: unknown, vc: unknown, vd: unknown, ve: unknown): unknown {
  const fexpr = ((rnd < 20n) ? [sym("xor"), vd, [sym("and"), vb, [sym("xor"), vc, vd]]] : ((rnd < 40n) ? [sym("xor"), vb, [sym("xor"), vc, vd]] : ((rnd < 60n) ? [sym("or"), [sym("and"), vb, vc], [sym("and"), vd, [sym("or"), vb, vc]]] : [sym("xor"), vb, [sym("xor"), vc, vd]])));
  const kconst = ((rnd < 20n) ? 1518500249n : ((rnd < 40n) ? 1859775393n : ((rnd < 60n) ? -1894007588n : -899497514n)));
  return [
    [
      sym("set!"),
      ve,
      [
        sym("+"),
        [sym("+"), [sym("+"), ve, [sym("rotr32"), va, 27n]], [sym("+"), fexpr, kconst]],
        sym("w")
      ]
    ],
    [sym("set!"), vb, [sym("rotr32"), vb, 2n]]
  ];
}

/** Emit cyclic 16-word message-schedule expansion and state update for SHA-1 round `rnd` in 16..79. */
// local
function xaAirRtW1dSha1SchedStep(rnd: unknown, va: unknown, vb: unknown, vc: unknown, vd: unknown, ve: unknown): unknown {
  const s = (rnd & 15n);
  const i2 = ((s + 2n) & 15n);
  const i8 = ((s + 8n) & 15n);
  const i13 = ((s + 13n) & 15n);
  const wload = [
    sym("set!"),
    sym("w"),
    [
      sym("rotr32"),
      [
        sym("xor"),
        [
          sym("xor"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (i13 * 4n)]],
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (i8 * 4n)]]
        ],
        [
          sym("xor"),
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (i2 * 4n)]],
          [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), (s * 4n)]]
        ]
      ],
      31n
    ]
  ];
  const step = xaAirRtW1dSha1Step(rnd, va, vb, vc, vd, ve);
  if ((rnd < 77n)) {
    return cons(
      wload,
      cons([sym("store"), sym("i32"), sym("wp"), (s * 4n), [sym("trunc"), sym("i32"), sym("w")]], step)
    );
  } else {
    return cons(wload, step);
  }
}

/** Flatten all 80 unrolled SHA-1 rounds while rotating the five working variable names each step. */
// local
function xaAirRtW1dSha1Rounds(rnd: unknown, stvars: unknown, acc: unknown): unknown {
  if ((rnd >= 80n)) {
    return acc;
  } else {
    const va = nth(0n, stvars);
    const vb = nth(1n, stvars);
    const vc = nth(2n, stvars);
    const vd = nth(3n, stvars);
    const ve = nth(4n, stvars);
    const nst = [ve, va, vb, vc, vd];
    const stmts = ((rnd < 16n) ? (() => {
      const step = xaAirRtW1dSha1Step(rnd, va, vb, vc, vd, ve);
      if (((rnd & 1n) === 0n)) {
        return cons(
          [sym("set!"), sym("qw"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), (rnd * 4n)]]],
          cons(
            [sym("set!"), sym("w"), [sym("shr"), sym("qw"), 32n]],
            cons([sym("store"), sym("i32"), sym("wp"), (rnd * 4n), [sym("trunc"), sym("i32"), sym("w")]], step)
          )
        );
      } else {
        return cons(
          [sym("set!"), sym("w"), sym("qw")],
          cons([sym("store"), sym("i32"), sym("wp"), (rnd * 4n), [sym("trunc"), sym("i32"), sym("w")]], step)
        );
      }
    })() : xaAirRtW1dSha1SchedStep(rnd, va, vb, vc, vd, ve));
    return xaAirRtW1dSha1Rounds((rnd + 1n), nst, xaAppendFast(acc, stmts));
  }
}

/** Fully unrolled constant-time 80-round FIPS 180-4 SHA-1 multi-block compressor `rt_w1d_sha1_compress`. */
// local
function xaAirRtW1dSha1CompressRoutine(): unknown {
  const rounds = xaAirRtW1dSha1Rounds(0n, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e")], null);
  return [
    sym("routine"),
    "rt_w1d_sha1_compress",
    [
      [sym("st"), sym("ptr")],
      [sym("blk"), sym("i64")],
      [sym("nblks"), sym("i64")],
      [sym("wp"), sym("ptr")]
    ],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [
        [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
        [sym("rem"), sym("i64"), sym("nblks")],
        [sym("qw"), sym("i64"), 0n],
        [sym("w"), sym("i64"), 0n]
      ],
      [
        sym("while"),
        [sym(">"), sym("rem"), 0n],
        [
          sym("let"),
          [
            [sym("a"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]]],
            [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4n]]],
            [sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8n]]],
            [sym("d"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12n]]],
            [sym("e"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16n]]]
          ],
          cons(sym("progn"), rounds),
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            0n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]], sym("a")]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            4n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4n]], sym("b")]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            8n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8n]], sym("c")]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            12n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12n]], sym("d")]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            16n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16n]], sym("e")]
            ]
          ],
          [sym("set!"), sym("bp"), [sym("ptr+"), sym("bp"), 64n]],
          [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
        ]
      ]
    ]
  ];
}

/** SHA-1 block-zero helper, HW leaf stub, raw driver and `bytes-sha1` builtin entrypoint. */
// local
function xaAirRtW1dSha1HashRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_sha1_blocks_shani",
      [[sym("st"), sym("ptr")], [sym("blk"), sym("i64")], [sym("nblks"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noinline"), sym("hw-sha1")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1d_sha1_zero64",
      [[sym("p"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("store"), sym("i64"), sym("p"), 0n, 0n],
      [sym("store"), sym("i64"), sym("p"), 8n, 0n],
      [sym("store"), sym("i64"), sym("p"), 16n, 0n],
      [sym("store"), sym("i64"), sym("p"), 24n, 0n],
      [sym("store"), sym("i64"), sym("p"), 32n, 0n],
      [sym("store"), sym("i64"), sym("p"), 40n, 0n],
      [sym("store"), sym("i64"), sym("p"), 48n, 0n],
      [sym("store"), sym("i64"), sym("p"), 56n, 0n]
    ],
    [
      sym("routine"),
      "rt_w1d_sha1_raw",
      [[sym("mp"), sym("i64")], [sym("mlen"), sym("i64")], [sym("op"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha1_iv"]]]],
          [
            sym("shani"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ],
          [sym("scr"), sym("ptr"), [sym("alloca"), 224n]],
          [sym("st"), sym("ptr"), sym("scr")],
          [sym("wp"), sym("ptr"), [sym("ptr+"), sym("scr"), 24n]],
          [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scr"), 88n]],
          [sym("nfull"), sym("i64"), [sym("shr"), sym("mlen"), 6n]],
          [sym("rem"), sym("i64"), [sym("and"), sym("mlen"), 63n]]
        ],
        [sym("store"), sym("i64"), sym("st"), 0n, [sym("load"), sym("i64"), sym("iv"), 0n]],
        [sym("store"), sym("i64"), sym("st"), 8n, [sym("load"), sym("i64"), sym("iv"), 8n]],
        [sym("store"), sym("i32"), sym("st"), 16n, [sym("load"), sym("i32"), sym("iv"), 16n]],
        [
          sym("if"),
          [sym(">"), sym("nfull"), 0n],
          [
            sym("if"),
            [sym("=="), sym("shani"), 1n],
            [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), sym("mp"), sym("nfull")],
            [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), sym("mp"), sym("nfull"), sym("wp")]
          ]
        ],
        [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
        [
          sym("if"),
          [sym(">="), sym("rem"), 56n],
          [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64n]]
        ],
        [
          sym("if"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("memcpy"),
            sym("blk"),
            [sym("i64->ptr"), [sym("+"), sym("mp"), [sym("shl"), sym("nfull"), 6n]]],
            sym("rem")
          ]
        ],
        [sym("store"), sym("i8"), sym("blk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]],
        [
          sym("let"),
          [[sym("nb"), sym("i64"), [sym("if"), [sym(">="), sym("rem"), 56n], 2n, 1n]]],
          [
            sym("store"),
            sym("i64"),
            sym("blk"),
            [sym("-"), [sym("shl"), sym("nb"), 6n], 8n],
            [sym("bswap64"), [sym("shl"), sym("mlen"), 3n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("shani"), 1n],
            [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], sym("nb")],
            [
              sym("call-void"),
              "rt_w1d_sha1_compress",
              sym("st"),
              [sym("ptr->i64"), sym("blk")],
              sym("nb"),
              sym("wp")
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("o"), sym("ptr"), [sym("i64->ptr"), sym("op")]]],
          [sym("store"), sym("i32"), sym("o"), 0n, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0n]]],
          [sym("store"), sym("i32"), sym("o"), 4n, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4n]]],
          [sym("store"), sym("i32"), sym("o"), 8n, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8n]]],
          [
            sym("store"),
            sym("i32"),
            sym("o"),
            12n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("o"),
            16n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("shani"), 1n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("st"), 0n, 0n],
            [sym("store"), sym("i64"), sym("st"), 8n, 0n],
            [sym("store"), sym("i64"), sym("st"), 16n, 0n],
            [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
            [
              sym("if"),
              [sym(">="), sym("rem"), 56n],
              [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64n]]
            ]
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 224n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_sha1",
      [[sym("data"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("wd"), sym("i64"), [sym("val->i64"), sym("data")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wd"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("call-void"),
            "rt_w1d_sb_charge",
            [
              sym("+"),
              1n,
              [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2n]], 8n], 6n]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 20n]],
            [sym("od"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data")], 2n]],
            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
          ],
          [
            sym("call-void"),
            "rt_w1d_sha1_raw",
            [sym("+"), sym("od"), 16n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("od")], 8n],
            [sym("+"), sym("oo"), 16n]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ]
  ];
}

/** RFC 2104 HMAC-SHA1 raw driver and `bytes-hmac-sha1` builtin entrypoint. */
// local
function xaAirRtW1dHmacSha1Routines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_hmac_sha1_raw",
      [
        [sym("kp"), sym("i64")],
        [sym("klen"), sym("i64")],
        [sym("mp"), sym("i64")],
        [sym("mlen"), sym("i64")],
        [sym("op"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("iv"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha1_iv"]]]],
          [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
          [
            sym("shani"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0n]
          ],
          [sym("ip_c"), sym("i64"), [sym("load"), sym("i64"), sym("hcp"), 0n]],
          [sym("op_c"), sym("i64"), [sym("load"), sym("i64"), sym("hcp"), 16n]],
          [sym("scr"), sym("ptr"), [sym("alloca"), 408n]],
          [sym("st"), sym("ptr"), sym("scr")],
          [sym("wp"), sym("ptr"), [sym("ptr+"), sym("scr"), 24n]],
          [sym("ipad"), sym("ptr"), [sym("ptr+"), sym("scr"), 88n]],
          [sym("blk"), sym("ptr"), [sym("ptr+"), sym("scr"), 152n]],
          [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scr"), 280n]],
          [sym("oblk"), sym("ptr"), [sym("ptr+"), sym("scr"), 344n]],
          [sym("nfull"), sym("i64"), [sym("shr"), sym("mlen"), 6n]],
          [sym("rem"), sym("i64"), [sym("and"), sym("mlen"), 63n]],
          [sym("j"), sym("i64"), 0n]
        ],
        [sym("call-void"), "rt_w1d_sha1_zero64", sym("ipad")],
        [
          sym("if"),
          [sym(">"), sym("klen"), 64n],
          [sym("call-void"), "rt_w1d_sha1_raw", sym("kp"), sym("klen"), [sym("ptr->i64"), sym("ipad")]],
          [
            sym("if"),
            [sym(">"), sym("klen"), 0n],
            [sym("memcpy"), sym("ipad"), [sym("i64->ptr"), sym("kp")], sym("klen")]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), 64n],
          [
            sym("let"),
            [[sym("kw"), sym("i64"), [sym("load"), sym("i64"), sym("ipad"), sym("j")]]],
            [sym("store"), sym("i64"), sym("opad"), sym("j"), [sym("xor"), sym("kw"), sym("op_c")]],
            [sym("store"), sym("i64"), sym("ipad"), sym("j"), [sym("xor"), sym("kw"), sym("ip_c")]]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 8n]]
        ],
        [sym("store"), sym("i64"), sym("st"), 0n, [sym("load"), sym("i64"), sym("iv"), 0n]],
        [sym("store"), sym("i64"), sym("st"), 8n, [sym("load"), sym("i64"), sym("iv"), 8n]],
        [sym("store"), sym("i32"), sym("st"), 16n, [sym("load"), sym("i32"), sym("iv"), 16n]],
        [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
        [
          sym("if"),
          [sym(">="), sym("rem"), 56n],
          [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64n]]
        ],
        [
          sym("if"),
          [sym(">"), sym("rem"), 0n],
          [
            sym("memcpy"),
            sym("blk"),
            [sym("i64->ptr"), [sym("+"), sym("mp"), [sym("shl"), sym("nfull"), 6n]]],
            sym("rem")
          ]
        ],
        [sym("store"), sym("i8"), sym("blk"), sym("rem"), [sym("trunc"), sym("i8"), 128n]],
        [
          sym("let"),
          [[sym("nb"), sym("i64"), [sym("if"), [sym(">="), sym("rem"), 56n], 2n, 1n]]],
          [
            sym("store"),
            sym("i64"),
            sym("blk"),
            [sym("-"), [sym("shl"), sym("nb"), 6n], 8n],
            [sym("bswap64"), [sym("shl"), [sym("+"), sym("mlen"), 64n], 3n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("shani"), 1n],
            [
              sym("if"),
              [sym("=="), sym("nfull"), 0n],
              [
                sym("call-void"),
                "rt_sha1_blocks_shani",
                sym("st"),
                [sym("ptr->i64"), sym("ipad")],
                [sym("+"), sym("nb"), 1n]
              ],
              [
                sym("progn"),
                [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("ipad")], 1n],
                [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), sym("mp"), sym("nfull")],
                [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], sym("nb")]
              ]
            ],
            [
              sym("progn"),
              [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), [sym("ptr->i64"), sym("ipad")], 1n, sym("wp")],
              [
                sym("if"),
                [sym(">"), sym("nfull"), 0n],
                [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), sym("mp"), sym("nfull"), sym("wp")]
              ],
              [
                sym("call-void"),
                "rt_w1d_sha1_compress",
                sym("st"),
                [sym("ptr->i64"), sym("blk")],
                sym("nb"),
                sym("wp")
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_w1d_sha1_zero64", sym("oblk")],
        [
          sym("store"),
          sym("i32"),
          sym("oblk"),
          0n,
          [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0n]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("oblk"),
          4n,
          [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4n]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("oblk"),
          8n,
          [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8n]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("oblk"),
          12n,
          [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12n]]
        ],
        [
          sym("store"),
          sym("i32"),
          sym("oblk"),
          16n,
          [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16n]]
        ],
        [sym("store"), sym("i8"), sym("oblk"), 20n, [sym("trunc"), sym("i8"), 128n]],
        [sym("store"), sym("i64"), sym("oblk"), 56n, [sym("bswap64"), 672n]],
        [sym("store"), sym("i64"), sym("st"), 0n, [sym("load"), sym("i64"), sym("iv"), 0n]],
        [sym("store"), sym("i64"), sym("st"), 8n, [sym("load"), sym("i64"), sym("iv"), 8n]],
        [sym("store"), sym("i32"), sym("st"), 16n, [sym("load"), sym("i32"), sym("iv"), 16n]],
        [
          sym("if"),
          [sym("=="), sym("shani"), 1n],
          [sym("call-void"), "rt_sha1_blocks_shani", sym("st"), [sym("ptr->i64"), sym("opad")], 2n],
          [sym("call-void"), "rt_w1d_sha1_compress", sym("st"), [sym("ptr->i64"), sym("opad")], 2n, sym("wp")]
        ],
        [
          sym("let"),
          [[sym("o"), sym("ptr"), [sym("i64->ptr"), sym("op")]]],
          [sym("store"), sym("i32"), sym("o"), 0n, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 0n]]],
          [sym("store"), sym("i32"), sym("o"), 4n, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 4n]]],
          [sym("store"), sym("i32"), sym("o"), 8n, [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 8n]]],
          [
            sym("store"),
            sym("i32"),
            sym("o"),
            12n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 12n]]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("o"),
            16n,
            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), 16n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("shani"), 1n],
          [
            sym("progn"),
            [sym("store"), sym("i64"), sym("st"), 0n, 0n],
            [sym("store"), sym("i64"), sym("st"), 8n, 0n],
            [sym("store"), sym("i64"), sym("st"), 16n, 0n],
            [sym("call-void"), "rt_w1d_sha1_zero64", sym("ipad")],
            [sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
            [
              sym("if"),
              [sym(">="), sym("rem"), 56n],
              [sym("call-void"), "rt_w1d_sha1_zero64", [sym("ptr+"), sym("blk"), 64n]]
            ],
            [sym("call-void"), "rt_w1d_sha1_zero64", sym("opad")],
            [sym("call-void"), "rt_w1d_sha1_zero64", sym("oblk")]
          ],
          [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 408n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_hmac_sha1",
      [[sym("key"), sym("val")], [sym("msg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
          [sym("wm"), sym("i64"), [sym("val->i64"), sym("msg")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wk"), 7n], 2n],
            [sym("!="), [sym("and"), sym("wm"), 7n], 2n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
          [
            sym("let*"),
            [
              [
                sym("klen0"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2n]], 8n]
              ],
              [
                sym("mlen0"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wm"), 2n]], 8n]
              ],
              [sym("kcost"), sym("i64"), [sym("select"), [sym(">"), sym("klen0"), 64n], sym("klen0"), 0n]]
            ],
            [
              sym("call-void"),
              "rt_w1d_sb_charge",
              [sym("+"), 2n, [sym("shr"), [sym("+"), sym("kcost"), sym("mlen0")], 6n]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 20n]],
            [sym("ok"), sym("i64"), [sym("-"), [sym("val->i64"), sym("key")], 2n]],
            [sym("om"), sym("i64"), [sym("-"), [sym("val->i64"), sym("msg")], 2n]],
            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]]
          ],
          [
            sym("call-void"),
            "rt_w1d_hmac_sha1_raw",
            [sym("+"), sym("ok"), 16n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok")], 8n],
            [sym("+"), sym("om"), 16n],
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("om")], 8n],
            [sym("+"), sym("oo"), 16n]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ]
  ];
}

/** Complete SHA-1 and HMAC-SHA1 routine list merged into `xa-air-rt-w1d-routines`. */
export function xaAirRtW1dSha1Routines(): unknown {
  return cons(
    xaAirRtW1dSha1CompressRoutine(),
    xaAppendFast(xaAirRtW1dSha1HashRoutines(), xaAirRtW1dHmacSha1Routines())
  );
}

