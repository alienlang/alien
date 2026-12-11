// [Alien pure view (ts) | 133 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
 * Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
 * so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
 */
// local
function xaBeWasmDietGcHooks(usesSyms: unknown, rtSet: unknown): unknown {
  const h0 = [
    (
      al_truthy(usesSyms)
        ? [
          sym("routine"),
          "rt_w1s_gc_sweep_syms_2gen",
          [
            [sym("tc"), sym("i64")],
            [sym("ns"), sym("i64")],
            [sym("ne"), sym("i64")],
            [sym("os"), sym("i64")],
            [sym("oe"), sym("i64")],
            [sym("is_maj"), sym("i64")]
          ],
          sym("->"),
          null,
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("dirty"), sym("i64"), [sym("tc-load"), sym("weak-sym-dirty")]]],
            [
              sym("if"),
              [sym("=="), sym("is_maj"), 0n],
              [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 1n], 0n], [sym("ret")]],
              [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 3n], 0n], [sym("ret")]]
            ],
            [
              sym("let"),
              [
                [
                  sym("bkts"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
                ]
              ],
              [sym("if"), [sym("=="), sym("bkts"), 0n], [sym("ret")]],
              [
                sym("let*"),
                [
                  [
                    sym("nsz"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
                      [sym("-"), sym("ne"), sym("ns")],
                      0n
                    ]
                  ],
                  [
                    sym("osz"),
                    sym("i64"),
                    [
                      sym("if"),
                      [
                        sym("and"),
                        [sym("!="), sym("is_maj"), 0n],
                        [sym("!="), sym("os"), 0n],
                        [sym("u>"), sym("oe"), sym("os")]
                      ],
                      [sym("-"), sym("oe"), sym("os")],
                      0n
                    ]
                  ],
                  [sym("bp"), sym("i64"), sym("bkts")],
                  [sym("bend"), sym("i64"), [sym("+"), sym("bkts"), 131072n]],
                  [sym("any_surv"), sym("i64"), 0n]
                ],
                [
                  sym("while"),
                  [sym("u<"), sym("bp"), sym("bend")],
                  [
                    sym("let"),
                    [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("cur"), 0n],
                      [
                        sym("let"),
                        [[sym("pa"), sym("i64"), sym("bp")]],
                        [
                          sym("while"),
                          [sym("!="), sym("cur"), 0n],
                          [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]],
                            [
                              sym("if"),
                              [
                                sym("or"),
                                [sym("u<"), [sym("-"), sym("cur"), sym("ns")], sym("nsz")],
                                [sym("u<"), [sym("-"), sym("cur"), sym("os")], sym("osz")]
                              ],
                              [
                                sym("let"),
                                [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
                                  [
                                    sym("let"),
                                    [[sym("mv"), sym("i64"), [sym("-"), sym("hdr"), 1n]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("mv")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mv")], 24n, sym("nxt")],
                                    [sym("set!"), sym("pa"), [sym("+"), sym("mv"), 24n]],
                                    [sym("set!"), sym("any_surv"), 1n]
                                  ],
                                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0n, sym("nxt")]
                                ]
                              ],
                              [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24n]]
                            ],
                            [sym("set!"), sym("cur"), sym("nxt")]
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("bp"), [sym("+"), sym("bp"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("is_maj"), 0n],
                  [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0n], 2n, 0n]],
                  [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("old-start")], 0n],
                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0n], 1n, 0n]],
                    [
                      sym("tc-store"),
                      sym("weak-sym-dirty"),
                      [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("any_surv"), 0n], [sym("!="), [sym("and"), sym("dirty"), 2n], 0n]],
                        2n,
                        0n
                      ]
                    ]
                  ]
                ]
              ]
            ]
          ]
        ]
        : [
          sym("routine"),
          "rt_w1s_gc_sweep_syms_2gen",
          [
            [sym("tc"), sym("i64")],
            [sym("ns"), sym("i64")],
            [sym("ne"), sym("i64")],
            [sym("os"), sym("i64")],
            [sym("oe"), sym("i64")],
            [sym("is_maj"), sym("i64")]
          ],
          sym("->"),
          null,
          [sym("attrs"), sym("noguard")],
          [sym("ret")]
        ]
    ),
    [
      sym("routine"),
      "rt_w1s_fut_weak_sweep",
      [
        [sym("tc"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("ne"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("oe"), sym("i64")],
        [sym("is_maj"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_sbin_sweep",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_ring_ok",
      [[sym("ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_ring_leave",
      [[sym("os"), sym("i64")], [sym("oe"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_ring_cap",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), 0n]
    ],
    [
      sym("routine"),
      "rt_w1s_thp_hint",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")], [sym("skip"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_thp_hint_heap",
      [[sym("base"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1s_env_old_va_cap",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -1n]
    ]
  ];
  if ((!((rtSet.get("rt_w1s_gc_scan_major_loop") ?? null) === null))) {
    return cons(
      [
        sym("routine"),
        "rt_w1s_gc_scan_major_loop_sbin",
        [
          [sym("scan_s"), sym("i64")],
          [sym("to_p_in"), sym("i64")],
          [sym("ns"), sym("i64")],
          [sym("nsz"), sym("i64")],
          [sym("os"), sym("i64")],
          [sym("osz"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("tailcall"),
          "rt_w1s_gc_scan_major_loop",
          sym("scan_s"),
          sym("to_p_in"),
          sym("ns"),
          sym("nsz"),
          sym("os"),
          sym("osz")
        ]
      ],
      h0
    );
  } else {
    return h0;
  }
}

/** Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`). */
// local
function xaBeWasmDietSymCore(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_sym_hash",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("h"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0n]
          ],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("n")],
          [
            sym("let*"),
            [
              [
                sym("c0"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
              ],
              [
                sym("c"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                  [sym("+"), sym("c0"), 32n],
                  sym("c0")
                ]
              ]
            ],
            [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("c")], 1099511628211n]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 33n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_intern_hit",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("h"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [
            sym("bkts"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
          ],
          [
            sym("cur"),
            sym("i64"),
            [
              sym("load"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]]],
              0n
            ]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("if"),
            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n], sym("h")],
            [
              sym("let*"),
              [
                [
                  sym("nm"),
                  sym("i64"),
                  [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n], 2n]
                ],
                [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8n]]
              ],
              [
                sym("if"),
                [sym("=="), sym("nlen"), sym("n")],
                [
                  sym("let"),
                  [[sym("k"), sym("i64"), 0n], [sym("eqp"), sym("i64"), 1n]],
                  [
                    sym("while"),
                    [sym("<"), sym("k"), sym("n")],
                    [
                      sym("let*"),
                      [
                        [
                          sym("c0"),
                          sym("i64"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                        ],
                        [
                          sym("c"),
                          sym("i64"),
                          [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                            [sym("+"), sym("c0"), 32n],
                            sym("c0")
                          ]
                        ]
                      ],
                      [
                        sym("if"),
                        [
                          sym("!="),
                          sym("c"),
                          [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("nm"), 16n]], sym("k")]
                          ]
                        ],
                        [sym("progn"), [sym("set!"), sym("eqp"), 0n], [sym("break")]]
                      ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("eqp"), 0n],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3n]]]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
        ],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_str_wasm",
      [[sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("arena-depth")], 0n],
        [sym("tailcall"), "rt_str_alloc", sym("n")]
      ],
      [
        sym("let*"),
        [
          [sym("sz"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("n"), 16n], 7n], -8n]],
          [sym("p"), sym("i64"), [sym("call"), "rt_old_alloc", sym("sz")]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("sz"), 8n], 16n]],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_link_wasm",
      [[sym("nm"), sym("val")], [sym("h"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("in_ar"),
            sym("i64"),
            [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n], 1n, 0n]
          ],
          [
            sym("p"),
            sym("i64"),
            [
              sym("if"),
              [sym("!="), sym("in_ar"), 0n],
              [sym("call"), "rt_old_alloc", 32n],
              [sym("call"), "rt_alloc", 32n]
            ]
          ],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
          [
            sym("slot_a"),
            sym("i64"),
            [
              sym("+"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n],
              [sym("shl"), [sym("and"), sym("h"), 16383n], 3n]
            ]
          ],
          [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 8216n],
        [sym("store"), sym("val"), sym("pp"), 8n, sym("nm")],
        [sym("store"), sym("i64"), sym("pp"), 16n, sym("h")],
        [sym("store"), sym("i64"), sym("pp"), 24n, sym("head")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0n, sym("p")],
        [
          sym("tc-store"),
          sym("weak-sym-dirty"),
          [
            sym("or"),
            [sym("tc-load"), sym("weak-sym-dirty")],
            [sym("if"), [sym("!="), sym("in_ar"), 0n], 2n, 1n]
          ]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_buf_ptr",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("h"), sym("i64"), [sym("call"), "rt_wasm_sym_hash", sym("buf"), sym("n")]],
          [sym("hit"), sym("val"), [sym("call"), "rt_wasm_intern_hit", sym("buf"), sym("n"), sym("h")]]
        ],
        [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7n], [sym("ret"), sym("hit")]],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [
            sym("tailcall"),
            "rt_intern_link_wasm",
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0n],
            sym("h")
          ]
        ],
        [
          sym("if"),
          [sym("<="), sym("n"), 512n],
          [
            sym("let"),
            [[sym("tmp"), sym("ptr"), [sym("alloca"), 512n]], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("let*"),
                [
                  [
                    sym("c0"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                  ],
                  [
                    sym("c"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                      [sym("+"), sym("c0"), 32n],
                      sym("c0")
                    ]
                  ]
                ],
                [sym("store"), sym("i8"), sym("tmp"), sym("i"), [sym("trunc"), sym("i8"), sym("c")]],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ],
            [
              sym("let"),
              [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]],
                sym("tmp"),
                sym("n")
              ],
              [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
            ]
          ]
        ],
        [
          sym("let"),
          [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]], [sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("let*"),
              [
                [
                  sym("c0"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                ],
                [
                  sym("c"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                    [sym("+"), sym("c0"), 32n],
                    sym("c0")
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]],
                sym("i"),
                [sym("trunc"), sym("i8"), sym("c")]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_intern_buf",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
    ]
  ];
}

/** Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers. */
// local
function xaBeWasmDietSymRoutines(hasCstrNum: unknown): unknown {
  const tail_2 = [
    [
      sym("routine"),
      "rt_b_string_to_symbol",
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
          [
            [
              sym("slen"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ]
          ],
          [
            sym("if"),
            [sym("<="), sym("slen"), 512n],
            [sym("tailcall"), "rt_intern_buf_ptr", [sym("+"), [sym("-"), sym("ws"), 2n], 16n], sym("slen")]
          ],
          [
            sym("let*"),
            [
              [
                sym("h"),
                sym("i64"),
                [sym("call"), "rt_wasm_sym_hash", [sym("+"), [sym("-"), sym("ws"), 2n], 16n], sym("slen")]
              ],
              [
                sym("hit"),
                sym("val"),
                [
                  sym("call"),
                  "rt_wasm_intern_hit",
                  [sym("+"), [sym("-"), sym("ws"), 2n], 16n],
                  sym("slen"),
                  sym("h")
                ]
              ]
            ],
            [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7n], [sym("ret"), sym("hit")]],
            [
              sym("let"),
              [
                [sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("slen")]],
                [sym("i"), sym("i64"), 0n]
              ],
              [
                sym("let"),
                [
                  [sym("src"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]],
                  [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2n], 16n]]
                ],
                [
                  sym("while"),
                  [sym("<"), sym("i"), sym("slen")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("c0"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("i")]]
                      ],
                      [
                        sym("c"),
                        sym("i64"),
                        [
                          sym("if"),
                          [sym("and"), [sym(">="), sym("c0"), 65n], [sym("<="), sym("c0"), 90n]],
                          [sym("+"), sym("c0"), 32n],
                          sym("c0")
                        ]
                      ]
                    ],
                    [
                      sym("store"),
                      sym("i8"),
                      [sym("i64->ptr"), sym("dst")],
                      sym("i"),
                      [sym("trunc"), sym("i8"), sym("c")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_str_range_to_sym",
      [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
          [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
            [sym("!="), [sym("and"), sym("wj"), 7n], 0n]
          ],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3n]],
            [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
            [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7n]],
            [sym("bstr"), sym("val"), sym("s")],
            [sym("off"), sym("i64"), 0n],
            [sym("slen"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("=="), sym("ts"), 2n],
            [
              sym("set!"),
              sym("slen"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2n]], 8n]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ts"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]], 0n], 248n],
                  200n
                ]
              ],
              [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5n]]]],
                [sym("set!"), sym("bstr"), [sym("load"), sym("val"), sym("sp"), 8n]],
                [sym("set!"), sym("off"), [sym("load"), sym("i64"), sym("sp"), 16n]],
                [sym("set!"), sym("slen"), [sym("load"), sym("i64"), sym("sp"), 24n]]
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("si"), 0n],
              [sym(">"), sym("si"), sym("sj")],
              [sym(">"), sym("sj"), sym("slen")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
            [
              sym("if"),
              [sym("<="), sym("rlen"), 512n],
              [
                sym("tailcall"),
                "rt_intern_buf_ptr",
                [
                  sym("+"),
                  [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                  sym("si")
                ],
                sym("rlen")
              ]
            ],
            [
              sym("let"),
              [[sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]]],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2n], 16n]],
                [
                  sym("i64->ptr"),
                  [
                    sym("+"),
                    [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2n], [sym("+"), 16n, sym("off")]],
                    sym("si")
                  ]
                ],
                sym("rlen")
              ],
              [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_init_syms_wasm",
      [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
      sym("->"),
      null,
      [
        sym("let"),
        [[sym("i"), sym("i64"), 0n], [sym("p"), sym("i64"), sym("blob")]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let*"),
            [
              [
                sym("n"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]]
              ],
              [sym("sv"), sym("val"), [sym("call"), "rt_intern_buf_ptr", [sym("+"), sym("p"), 4n], sym("n")]]
            ],
            [
              sym("store"),
              sym("val"),
              [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
              0n,
              sym("sv")
            ],
            [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4n], sym("n")]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ]
      ]
    ]
  ];
  return xaAppendFast(
    xaBeWasmDietSymCore(),
    (
      al_truthy(hasCstrNum)
        ? cons(
          [
            sym("routine"),
            "rt_init_bigs_wasm",
            [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
            sym("->"),
            null,
            [
              sym("let"),
              [[sym("i"), sym("i64"), 0n], [sym("p"), sym("i64"), sym("blob")]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                  sym("let*"),
                  [
                    [
                      sym("n"),
                      sym("i64"),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0n]]
                    ],
                    [sym("bv"), sym("val"), [sym("call"), "rt_cstr_to_num", [sym("+"), sym("p"), 4n], sym("n")]]
                  ],
                  [
                    sym("store"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                    0n,
                    sym("bv")
                  ],
                  [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4n], sym("n")]],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ]
            ]
          ],
          tail_2
        )
        : tail_2
    )
  );
}

/**
 * Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
 * and skips unused nursery mmap when `uses-heap` is nil.
 */
// local
function xaBeWasmDietInitTcRoutine(usesSyms: unknown, usesHeap: unknown): unknown {
  return [
    sym("routine"),
    "rt_init_main_tc",
    [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    (
      al_truthy(usesHeap)
        ? [
          sym("let"),
          [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("nur"), 0n], [sym("u>"), sym("nur"), -4096n]],
            [sym("call-void"), "rt_pal_exit", 1n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
            0n,
            sym("nursery_bytes")
          ],
          [
            sym("let"),
            [[sym("end"), sym("i64"), [sym("+"), sym("nur"), sym("nursery_bytes")]]],
            [sym("tc-store"), sym("nursery-start"), sym("nur")],
            [sym("tc-store"), sym("nursery-end"), sym("end")],
            [sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
            [sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
            [sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
            [sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
            [sym("hp-set"), sym("nur")],
            [sym("hl-set"), sym("end")]
          ]
        ]
        : [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
          0n,
          sym("nursery_bytes")
        ]
    ),
    [
      sym("store"),
      sym("i64"),
      [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
      0n,
      -7046029254386353131n
    ],
    [
      sym("store"),
      sym("i64"),
      [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
      0n,
      [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2n]
    ],
    (
      al_truthy(usesSyms)
        ? [
          sym("progn"),
          [
            sym("let"),
            [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168n]]],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("tab"), 0n], [sym("u>"), sym("tab"), -4096n]],
              [sym("call-void"), "rt_pal_exit", 1n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, sym("tab")]
          ],
          [
            sym("let"),
            [
              [
                sym("tv"),
                sym("val"),
                [sym("call"), "rt_intern_buf_ptr", [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 16n], 1n]
              ]
            ],
            [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n, sym("tv")]
          ]
        ]
        : [
          sym("progn"),
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_static_sym_t"]],
            8n,
            [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 2n]
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]],
            0n,
            [sym("+"), [sym("sym-addr"), "rt_wasm_static_sym_t"], 3n]
          ]
        ]
    ),
    [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
    [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
    [sym("tc-store"), sym("ffi-tramp-prev"), 1n]
  ];
}

/**
 * Compact `rt_b_number_to_string` (dropping the 2.4 KiB `rt_d_w1n_i100_strs` table and pruning `rt_w1n_fmt_big` when
 * `has-big` is false), plus a compact loop `rt_w1n_fmt_u64` under `--wasm-compact` (dropping ~4.4 KiB of unrolled helpers).
 */
// local
function xaBeWasmDietFmtNumRoutines(hasBig: unknown, compactP: unknown): unknown {
  const n2s = [
    sym("routine"),
    "rt_b_number_to_string",
    [[sym("n"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
      [
        sym("if"),
        [sym("=="), [sym("and"), sym("w"), 7n], 0n],
        [
          sym("let"),
          [
            [sym("mask"), sym("i64"), [sym("sar"), sym("w"), 63n]],
            [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3n]]
          ],
          [
            sym("tailcall"),
            "rt_w1n_fmt_u64",
            [sym("-"), [sym("xor"), sym("x"), sym("mask")], sym("mask")],
            [sym("and"), sym("mask"), 1n]
          ]
        ]
      ],
      (
        al_truthy(hasBig)
          ? [
            sym("if"),
            [sym("=="), [sym("and"), sym("w"), 7n], 6n],
            [sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
          ]
          : [sym("set!"), sym("w"), sym("w")]
      ),
      [sym("call-void"), "rt_err_not_num"],
      [sym("ret"), [null]]
    ]
  ];
  if ((!al_truthy(compactP))) {
    return [n2s];
  } else {
    return [
      n2s,
      [
        sym("routine"),
        "rt_w1n_fmt_u64",
        [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [
          sym("let"),
          [
            [sym("tmp"), sym("i64"), sym("u")],
            [sym("nd"), sym("i64"), [sym("if"), [sym("!="), sym("neg"), 0n], 2n, 1n]]
          ],
          [
            sym("while"),
            [sym("u>="), sym("tmp"), 10n],
            [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]],
            [sym("set!"), sym("tmp"), [sym("udiv"), sym("tmp"), 10n]]
          ],
          [
            sym("let*"),
            [
              [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("nd")]],
              [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
              [sym("rem"), sym("i64"), sym("u")],
              [sym("idx"), sym("i64"), [sym("-"), sym("nd"), 1n]]
            ],
            [
              sym("while"),
              [sym("u>="), sym("rem"), 10n],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                sym("idx"),
                [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("rem"), 10n], 48n]]
              ],
              [sym("set!"), sym("rem"), [sym("udiv"), sym("rem"), 10n]],
              [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
              sym("idx"),
              [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("neg"), 0n],
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
                0n,
                [sym("trunc"), sym("i8"), 45n]
              ]
            ],
            [sym("ret"), sym("out")]
          ]
        ]
      ]
    ];
  }
}

/** Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8). */
// local
function xaBeWasmDietStrbufI64Routines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("x"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("value")]],
          [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], 1n, 0n]],
          [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0n], [sym("-"), 0n, sym("x")], sym("x")]],
          [sym("buf"), sym("ptr"), [sym("alloca"), 24n]],
          [sym("idx"), sym("i64"), 24n]
        ],
        [
          sym("if"),
          [sym("=="), sym("u"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("idx"), 23n],
            [sym("store"), sym("i8"), sym("buf"), 23n, [sym("trunc"), sym("i8"), 48n]]
          ],
          [
            sym("while"),
            [sym("!="), sym("u"), 0n],
            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]],
            [
              sym("store"),
              sym("i8"),
              sym("buf"),
              sym("idx"),
              [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]]
            ],
            [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("neg"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]],
            [sym("store"), sym("i8"), sym("buf"), sym("idx"), [sym("trunc"), sym("i8"), 45n]]
          ]
        ],
        [
          sym("let"),
          [[sym("cnt"), sym("i64"), [sym("-"), 24n, sym("idx")]]],
          [
            sym("let-mv"),
            [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
            [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("cnt"), sym("unique")],
            [
              sym("let"),
              [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
              [
                sym("memcpy"),
                [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19n]],
                [sym("ptr+"), sym("buf"), sym("idx")],
                sym("cnt")
              ],
              [sym("store"), sym("i64"), sym("p"), 3n, [sym("+"), sym("n"), sym("cnt")]],
              [sym("ret"), sym("out")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_strbuf_push_i64",
      [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1n]
    ]
  ];
}

/** Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed). */
// local
function xaBeWasmDietCrc32cRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_crc32c_sw",
      [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tab"), sym("i64"), [sym("sym-addr"), "rt_wasm_crc32c_tab"]]],
        [
          sym("if"),
          [
            sym("=="),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0n],
            0n
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 256n],
              [
                sym("let"),
                [[sym("c"), sym("i64"), sym("i")], [sym("k"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), sym("k"), 8n],
                  [
                    sym("set!"),
                    sym("c"),
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("c"), 1n], 0n],
                      [sym("xor"), [sym("shr"), sym("c"), 1n], 2197175160n],
                      [sym("shr"), sym("c"), 1n]
                    ]
                  ],
                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), sym("tab")],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c")]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("set!"), sym("i"), 0n],
            [
              sym("while"),
              [sym("<"), sym("i"), 256n],
              [
                sym("let*"),
                [
                  [
                    sym("c0"),
                    sym("i64"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i32"), [sym("i64->ptr"), sym("tab")], [sym("shl"), sym("i"), 2n]]
                    ]
                  ],
                  [
                    sym("c1"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [sym("shr"), sym("c0"), 8n],
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("tab")],
                          [sym("shl"), [sym("and"), sym("c0"), 255n], 2n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("c2"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [sym("shr"), sym("c1"), 8n],
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("tab")],
                          [sym("shl"), [sym("and"), sym("c1"), 255n], 2n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("c3"),
                    sym("i64"),
                    [
                      sym("xor"),
                      [sym("shr"), sym("c2"), 8n],
                      [
                        sym("zext"),
                        sym("i64"),
                        [
                          sym("load"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("tab")],
                          [sym("shl"), [sym("and"), sym("c2"), 255n], 2n]
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), 1024n]],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c1")]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), 2048n]],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c2")]
                ],
                [
                  sym("store"),
                  sym("i32"),
                  [sym("i64->ptr"), [sym("+"), sym("tab"), 3072n]],
                  [sym("shl"), sym("i"), 2n],
                  [sym("trunc"), sym("i32"), sym("c3")]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0n, 1n]
          ]
        ],
        [
          sym("let"),
          [
            [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295n], 4294967295n]],
            [sym("pos"), sym("i64"), 0n],
            [sym("lim4"), sym("i64"), [sym("-"), sym("len"), 3n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("lim4")],
            [
              sym("let*"),
              [
                [
                  sym("w"),
                  sym("i64"),
                  [
                    sym("xor"),
                    sym("crc"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("base")], sym("pos")]]
                  ]
                ],
                [
                  sym("t3"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tab"), 3072n]],
                      [sym("shl"), [sym("and"), sym("w"), 255n], 2n]
                    ]
                  ]
                ],
                [
                  sym("t2"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tab"), 2048n]],
                      [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 8n], 255n], 2n]
                    ]
                  ]
                ],
                [
                  sym("t1"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), [sym("+"), sym("tab"), 1024n]],
                      [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 16n], 255n], 2n]
                    ]
                  ]
                ],
                [
                  sym("t0"),
                  sym("i64"),
                  [
                    sym("zext"),
                    sym("i64"),
                    [
                      sym("load"),
                      sym("i32"),
                      [sym("i64->ptr"), sym("tab")],
                      [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 24n], 255n], 2n]
                    ]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("crc"),
                [sym("xor"), [sym("xor"), sym("t3"), sym("t2")], [sym("xor"), sym("t1"), sym("t0")]]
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
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base")], sym("pos")]]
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
      ]
    ]
  ];
}

/**
 * Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks,
 * plus `rt_wasm_error_str` for specialized single-string `(error msg)` sites without pulling `rt_b_format_sexp`.
 */
// local
function xaBeWasmDietErrorRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_error_str",
      [[sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_restore_heap_regs"],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
      [sym("call-void"), "rt_write_cstr", 2n, sym("msg")],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
      [sym("sys-void"), sym("exit_group"), 1n],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_tag2",
      [[sym("v"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7n], 2n],
        [sym("call-void"), "rt_err_type"]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_pair",
      [[sym("v"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7n], 1n],
        [sym("call-void"), "rt_err_pair"]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_sub",
      [[sym("v"), sym("val")], [sym("sub"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              sym("sub")
            ]
          ],
          [sym("call-void"), "rt_err_type"]
        ]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_wasm_vref0",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]]]],
        [
          sym("if"),
          [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0n], 248n], 104n],
          [sym("ret"), [sym("load"), sym("val"), sym("p"), 16n]],
          [sym("ret"), [sym("load"), sym("val"), sym("p"), 8n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_vref1",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_b_vec_ref", sym("v"), [sym("i64->val"), 8n]]
    ],
    [
      sym("routine"),
      "rt_wasm_match_adt2",
      [
        [sym("v"), sym("val")],
        [sym("vlen"), sym("val")],
        [sym("t0"), sym("i64")],
        [sym("t1"), sym("i64")],
        [sym("ma"), sym("val")],
        [sym("mf"), sym("val")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("lf"), sym("i64"), [sym("val->i64"), sym("vlen")]]],
        [sym("if"), [sym("<"), sym("lf"), 8n], [sym("call-void"), "rt_wasm_error_str", sym("mf")]],
        [
          sym("let"),
          [[sym("tg"), sym("i64"), [sym("val->i64"), [sym("call"), "rt_wasm_vref0", sym("v")]]]],
          [
            sym("if"),
            [sym("=="), sym("tg"), sym("t0")],
            [
              sym("progn"),
              [sym("if"), [sym("!="), sym("lf"), 16n], [sym("call-void"), "rt_wasm_error_str", sym("ma")]],
              [sym("ret"), 1n]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), sym("t1")],
            [
              sym("progn"),
              [sym("if"), [sym("!="), sym("lf"), 16n], [sym("call-void"), "rt_wasm_error_str", sym("ma")]],
              [sym("ret"), 0n]
            ]
          ],
          [sym("call-void"), "rt_wasm_error_str", sym("mf")],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_i64",
      [[sym("v"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7n], 0n],
        [sym("call-void"), "rt_err_i64_val", sym("v")]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_int",
      [[sym("v"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7n], 0n],
        [sym("call-void"), "rt_err_not_num"]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_tag_msg",
      [[sym("v"), sym("val")], [sym("tg"), sym("i64")], [sym("msg"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7n], sym("tg")],
        [sym("call-void"), "rt_wasm_error_str", sym("msg")]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_struct",
      [[sym("v"), sym("val")], [sym("len_fx"), sym("i64")], [sym("sym"), sym("val")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), sym("w"), 7n], 5n],
            [
              sym("=="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              104n
            ],
            [
              sym("=="),
              [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n], 3n],
              sym("len_fx")
            ],
            [
              sym("=="),
              [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]],
              [sym("val->i64"), sym("sym")]
            ]
          ],
          [sym("ret")]
        ],
        [sym("call-void"), "rt_wasm_error_str", [sym("data"), "rt_d_msg_type"]],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_chk_adt",
      [[sym("v"), sym("val")], [sym("lo_w"), sym("i64")], [sym("hi_w"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), sym("w"), 7n], 5n],
            [
              sym("=="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              104n
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("lfx"),
                sym("i64"),
                [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n], 3n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("lfx"), 8n],
              [
                sym("let"),
                [
                  [
                    sym("t0"),
                    sym("i64"),
                    [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 16n]]
                  ]
                ],
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("=="), [sym("and"), sym("t0"), 7n], 0n],
                    [sym(">="), sym("t0"), sym("lo_w")],
                    [sym("<"), sym("t0"), sym("hi_w")]
                  ],
                  [sym("ret"), sym("lfx")]
                ]
              ]
            ]
          ]
        ],
        [sym("call-void"), "rt_wasm_error_str", [sym("data"), "rt_d_msg_type"]],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_wasm_f64_from_num",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 0n],
          [sym("tailcall"), "rt_f64_box", [sym("i64->f64"), [sym("sar"), sym("w"), 3n]]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("progn"),
            [
              sym("if"),
              [
                sym("!="),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                216n
              ],
              [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [null]]]
            ],
            [sym("ret"), sym("x")]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 6n],
          [
            sym("let"),
            [[sym("f"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("x")]]],
            [sym("tailcall"), "rt_f64_box", sym("f")]
          ]
        ],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_b_error",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [
        sym("let"),
        [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0n]],
        [sym("call-void"), "rt_restore_heap_regs"],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
        [
          sym("if"),
          [sym("<="), sym("argc"), 0n],
          [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_msg_error"]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("argc")],
          [
            sym("if"),
            [sym(">"), sym("i"), 0n],
            [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_sp"]]
          ],
          [
            sym("let*"),
            [
              [sym("a"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8n, 0n]],
              [
                sym("s"),
                sym("val"),
                [
                  sym("if"),
                  [sym("=="), [sym("and"), [sym("val->i64"), sym("a")], 7n], 2n],
                  sym("a"),
                  [sym("call"), "rt_b_format_sexp", sym("a")]
                ]
              ]
            ],
            [sym("call-void"), "rt_write_cstr", 2n, sym("s")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_nl"]],
        [sym("sys-void"), sym("exit_group"), 1n],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_err_vsz",
      [[sym("mx"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("call-void"), "rt_restore_heap_regs"],
      [
        sym("if"),
        [
          sym("not"),
          [
            sym("or"),
            [sym("=="), sym("mx"), 33554432n],
            [sym("=="), sym("mx"), 134217724n],
            [sym("=="), sym("mx"), 268435456n]
          ]
        ],
        [sym("tailcall"), "rt_prim_oob"]
      ],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_err_pfx"]],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_ef_vsz1"]],
      [
        sym("let"),
        [
          [sym("buf"), sym("ptr"), [sym("alloca"), 16n]],
          [sym("idx"), sym("i64"), 16n],
          [sym("u"), sym("i64"), sym("mx")]
        ],
        [
          sym("while"),
          [sym("!="), sym("u"), 0n],
          [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]],
          [
            sym("store"),
            sym("i8"),
            sym("buf"),
            sym("idx"),
            [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10n], 48n]]
          ],
          [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10n]]
        ],
        [
          sym("call-void"),
          "rt_write_all",
          2n,
          [sym("+"), [sym("ptr->i64"), sym("buf")], sym("idx")],
          [sym("-"), 16n, sym("idx")]
        ]
      ],
      [sym("call-void"), "rt_write_cstr", 2n, [sym("data"), "rt_d_ef_vsz2"]],
      [sym("sys-void"), sym("exit_group"), 1n],
      [sym("ret")]
    ]
  ];
}

/** Subtype-pruned `rt_err_i64_msg` omitting unconstructible subtype error strings from closed-world `.data`. */
// local
function xaBeWasmDietErrI64Routine(caps: unknown): unknown {
  const nop = [sym("set!"), sym("sub"), sym("sub")];
  const aBig = (
    al_truthy((caps.get("has-big") ?? null))
      ? [sym("if"), [sym("=="), sym("tg"), 6n], [sym("ret"), [sym("data"), "rt_d_msg_i64ovf"]]]
      : [sym("set!"), sym("tg"), sym("tg")]
  );
  const aSym = (
    al_truthy((caps.get("uses-syms") ?? null))
      ? [sym("if"), [sym("=="), sym("tg"), 3n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_sym"]]]
      : [sym("set!"), sym("tg"), sym("tg")]
  );
  const aVec = (
    al_truthy((caps.get("has-vec") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 104n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_vec"]]]
      : nop
  );
  const aF32v = (
    al_truthy((caps.get("has-f32v") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 88n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f32v"]]]
      : nop
  );
  const aI64v = (
    al_truthy((caps.get("has-i64v") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 136n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i64v"]]]
      : nop
  );
  const aMap = (
    al_truthy((caps.get("has-map") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 168n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_map"]]]
      : nop
  );
  const aI32v = (
    al_truthy((caps.get("has-i32v") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 184n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i32v"]]]
      : nop
  );
  const aSlc = (
    al_truthy((caps.get("has-slice") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 200n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_slice"]]]
      : nop
  );
  const aF64 = (
    al_truthy((caps.get("has-f64") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 216n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64"]]]
      : nop
  );
  const aU8v = (
    al_truthy((caps.get("has-u8v") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 248n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_u8v"]]]
      : nop
  );
  const aF64v = (
    al_truthy((caps.get("has-f64v") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 56n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64v"]]]
      : nop
  );
  const aPid = (
    al_truthy((caps.get("has-pid") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 72n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pid"]]]
      : nop
  );
  const aSt = (
    (al_truthy((caps.get("has-f64s") ?? null)) || al_truthy((caps.get("has-i64s") ?? null)))
      ? [
        sym("if"),
        [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
        [sym("ret"), [sym("data"), "rt_d_msg_i64ty_struct"]]
      ]
      : nop
  );
  return [
    sym("routine"),
    "rt_err_i64_msg",
    [[sym("w"), sym("i64")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
      aBig,
      [sym("if"), [sym("=="), sym("tg"), 0n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_int"]]],
      [sym("if"), [sym("=="), sym("tg"), 1n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pair"]]],
      [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_str"]]],
      aSym,
      [sym("if"), [sym("=="), sym("tg"), 4n], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_fn"]]],
      [
        sym("if"),
        [sym("=="), sym("tg"), 5n],
        [
          sym("if"),
          [sym("u<"), sym("w"), 4096n],
          [sym("ret"), [sym("data"), "rt_d_msg_i64ty_obj"]],
          [
            sym("let"),
            [
              [
                sym("sub"),
                sym("i64"),
                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
              ]
            ],
            aVec,
            aF32v,
            aI64v,
            aMap,
            aI32v,
            aSlc,
            aF64,
            aU8v,
            aF64v,
            aPid,
            aSt,
            [sym("ret"), [sym("data"), "rt_d_msg_i64ty_obj"]]
          ]
        ]
      ],
      [sym("ret"), [sym("data"), "rt_d_msg_i64ty_nil"]]
    ]
  ];
}

/** Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise). */
// local
function xaBeWasmDietHasNanRoutines(hasFlt: unknown): unknown {
  if ((!al_truthy(hasFlt))) {
    return [
      [
        sym("routine"),
        "rt_w1d_has_nan",
        [[sym("root_w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("ret"), 0n]
      ],
      [
        sym("routine"),
        "rt_w1d_eq_self_fast",
        [[sym("w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("ret"), 1n]
      ]
    ];
  } else {
    return [
      [
        sym("routine"),
        "rt_wasm_nan_vis",
        [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let*"),
          [
            [sym("vp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0n]],
            [sym("vc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8n]],
            [sym("vl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16n]]
          ],
          [
            sym("if"),
            [sym(">="), [sym("+"), sym("vl"), sym("vl")], sym("vc")],
            [
              sym("let*"),
              [
                [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("vc"), 64n], 512n, [sym("shl"), sym("vc"), 1n]]],
                [
                  sym("nv"),
                  sym("i64"),
                  [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("nc"), 3n], 3n, 34n, -1n, 0n]
                ]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("nv"), 0n], [sym("u>"), sym("nv"), -4096n]],
                [sym("ret"), -1n]
              ],
              [
                sym("let"),
                [[sym("j"), sym("i64"), 0n], [sym("nm"), sym("i64"), [sym("-"), sym("nc"), 1n]]],
                [
                  sym("while"),
                  [sym("<"), sym("j"), sym("vc")],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("j"), 8n, 0n]]],
                    [
                      sym("if"),
                      [sym("!="), sym("k"), 0n],
                      [
                        sym("let"),
                        [
                          [
                            sym("sl"),
                            sym("i64"),
                            [sym("and"), [sym("*"), [sym("shr"), sym("k"), 3n], -7046029254386353131n], sym("nm")]
                          ]
                        ],
                        [
                          sym("while"),
                          [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8n, 0n], 0n],
                          [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1n], sym("nm")]]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8n, 0n, sym("k")]
                      ]
                    ]
                  ],
                  [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("vc"), 64n],
                [sym("sys-void"), sym("munmap"), sym("vp"), [sym("shl"), sym("vc"), 3n]]
              ],
              [sym("set!"), sym("vp"), sym("nv")],
              [sym("set!"), sym("vc"), sym("nc")],
              [sym("store"), sym("i64"), sym("st"), 0n, sym("vp")],
              [sym("store"), sym("i64"), sym("st"), 8n, sym("vc")]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("msk"), sym("i64"), [sym("-"), sym("vc"), 1n]],
              [
                sym("sl"),
                sym("i64"),
                [sym("and"), [sym("*"), [sym("shr"), sym("w"), 3n], -7046029254386353131n], sym("msk")]
              ]
            ],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [
                sym("let"),
                [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8n, 0n]]],
                [sym("if"), [sym("=="), sym("e"), sym("w")], [sym("ret"), 1n]],
                [
                  sym("if"),
                  [sym("=="), sym("e"), 0n],
                  [
                    sym("progn"),
                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8n, 0n, sym("w")],
                    [sym("store"), sym("i64"), sym("st"), 16n, [sym("+"), sym("vl"), 1n]],
                    [sym("ret"), 0n]
                  ]
                ],
                [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1n], sym("msk")]]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_wasm_nan_push",
        [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
          [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1n], [sym("!="), sym("tg"), 5n]], [sym("ret"), 0n]],
          [
            sym("let"),
            [
              [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24n]],
              [sym("sc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32n]],
              [sym("sl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 40n]]
            ],
            [
              sym("if"),
              [sym(">="), sym("sl"), sym("sc")],
              [
                sym("let*"),
                [
                  [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("sc"), 64n], 512n, [sym("shl"), sym("sc"), 1n]]],
                  [
                    sym("ns"),
                    sym("i64"),
                    [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("nc"), 3n], 3n, 34n, -1n, 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<="), sym("ns"), 0n], [sym("u>"), sym("ns"), -4096n]],
                  [sym("ret"), 1n]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("ns")],
                  [sym("i64->ptr"), sym("sp")],
                  [sym("shl"), sym("sl"), 3n]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("sc"), 64n],
                  [sym("sys-void"), sym("munmap"), sym("sp"), [sym("shl"), sym("sc"), 3n]]
                ],
                [sym("set!"), sym("sp"), sym("ns")],
                [sym("set!"), sym("sc"), sym("nc")],
                [sym("store"), sym("i64"), sym("st"), 24n, sym("sp")],
                [sym("store"), sym("i64"), sym("st"), 32n, sym("sc")]
              ]
            ],
            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("sp")], sym("sl"), 8n, 0n, sym("w")],
            [sym("store"), sym("i64"), sym("st"), 40n, [sym("+"), sym("sl"), 1n]],
            [sym("ret"), 0n]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_has_nan",
        [[sym("root_w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("tg0"), sym("i64"), [sym("and"), sym("root_w"), 7n]]],
          [
            sym("if"),
            [sym("and"), [sym("!="), sym("tg0"), 1n], [sym("!="), sym("tg0"), 5n]],
            [sym("ret"), 0n]
          ],
          [
            sym("let*"),
            [
              [sym("vbuf"), sym("ptr"), [sym("alloca"), 512n]],
              [sym("sbuf"), sym("ptr"), [sym("alloca"), 512n]],
              [sym("st"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("res"), sym("i64"), 0n]
            ],
            [sym("memset"), sym("vbuf"), [sym("trunc"), sym("i8"), 0n], 512n],
            [sym("store"), sym("i64"), sym("st"), 0n, [sym("ptr->i64"), sym("vbuf")]],
            [sym("store"), sym("i64"), sym("st"), 8n, 64n],
            [sym("store"), sym("i64"), sym("st"), 16n, 0n],
            [sym("store"), sym("i64"), sym("st"), 24n, [sym("ptr->i64"), sym("sbuf")]],
            [sym("store"), sym("i64"), sym("st"), 32n, 64n],
            [sym("store"), sym("i64"), sym("st"), 40n, 1n],
            [sym("store"), sym("i64"), sym("sbuf"), 0n, sym("root_w")],
            [
              sym("while"),
              [sym(">"), [sym("load"), sym("i64"), sym("st"), 40n], 0n],
              [
                sym("let*"),
                [
                  [sym("sl"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("st"), 40n], 1n]],
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("loadx"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("load"), sym("i64"), sym("st"), 24n]],
                      sym("sl"),
                      8n,
                      0n
                    ]
                  ],
                  [sym("tg"), sym("i64"), [sym("and"), sym("cur"), 7n]]
                ],
                [sym("store"), sym("i64"), sym("st"), 40n, sym("sl")],
                [
                  sym("if"),
                  [sym("=="), sym("tg"), 1n],
                  [
                    sym("let"),
                    [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                    [
                      sym("if"),
                      [sym("<"), sym("vr"), 0n],
                      [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("vr"), 0n],
                      [
                        sym("let"),
                        [[sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]]]],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [
                              sym("!="),
                              [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 16n], sym("st")],
                              0n
                            ],
                            [
                              sym("!="),
                              [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 8n], sym("st")],
                              0n
                            ]
                          ],
                          [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tg"), 5n],
                    [
                      sym("let*"),
                      [
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 5n]]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0n]],
                        [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
                      ],
                      [
                        sym("if"),
                        [sym("=="), sym("sub"), 216n],
                        [
                          sym("let"),
                          [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8n]]],
                          [
                            sym("if"),
                            [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                            [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                          ]
                        ],
                        [
                          sym("if"),
                          [
                            sym("or"),
                            [sym("=="), sym("sub"), 56n],
                            [sym("=="), sym("sub"), 88n],
                            [sym("=="), sym("sub"), 120n]
                          ],
                          [
                            sym("let"),
                            [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                            [
                              sym("if"),
                              [sym("<"), sym("vr"), 0n],
                              [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                            ],
                            [
                              sym("if"),
                              [sym("=="), sym("vr"), 0n],
                              [
                                sym("let"),
                                [
                                  [
                                    sym("n"),
                                    sym("i64"),
                                    [
                                      sym("if"),
                                      [sym("=="), sym("sub"), 120n],
                                      [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n],
                                      [sym("load"), sym("i64"), sym("op"), 8n]
                                    ]
                                  ],
                                  [sym("k"), sym("i64"), 0n]
                                ],
                                [
                                  sym("if"),
                                  [
                                    sym("and"),
                                    [sym("=="), sym("sub"), 120n],
                                    [
                                      sym("!="),
                                      [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("op"), 8n], sym("st")],
                                      0n
                                    ]
                                  ],
                                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                ],
                                [
                                  sym("while"),
                                  [sym("<"), sym("k"), sym("n")],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("fv"),
                                        sym("f64"),
                                        [
                                          sym("if"),
                                          [sym("=="), sym("sub"), 88n],
                                          [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("op"), sym("k"), 4n, 16n]],
                                          [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8n, 16n]
                                        ]
                                      ]
                                    ],
                                    [
                                      sym("if"),
                                      [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                      [sym("progn"), [sym("set!"), sym("res"), 1n], [sym("break")]]
                                    ]
                                  ],
                                  [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                ],
                                [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]]
                              ]
                            ]
                          ],
                          [
                            sym("if"),
                            [sym("=="), sym("sub"), 168n],
                            [
                              sym("let"),
                              [[sym("rh"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]]],
                              [
                                sym("if"),
                                [sym("and"), [sym(">"), [sym("load"), sym("i64"), sym("op"), 8n], 0n], [sym("!="), sym("rh"), 7n]],
                                [
                                  sym("if"),
                                  [sym("!="), [sym("call"), "rt_wasm_nan_push", sym("rh"), sym("st")], 0n],
                                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                ]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("or"), [sym("=="), sym("sub"), 104n], [sym("=="), sym("sub"), 232n]],
                              [
                                sym("let"),
                                [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                [
                                  sym("if"),
                                  [sym("<"), sym("vr"), 0n],
                                  [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                ],
                                [
                                  sym("if"),
                                  [sym("=="), sym("vr"), 0n],
                                  [
                                    sym("let"),
                                    [
                                      [
                                        sym("n"),
                                        sym("i64"),
                                        [
                                          sym("if"),
                                          [sym("=="), sym("sub"), 104n],
                                          [sym("load"), sym("i64"), sym("op"), 8n],
                                          [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 16n], 3n]
                                        ]
                                      ],
                                      [sym("k"), sym("i64"), 0n]
                                    ],
                                    [
                                      sym("while"),
                                      [sym("<"), sym("k"), sym("n")],
                                      [
                                        sym("if"),
                                        [
                                          sym("!="),
                                          [
                                            sym("call"),
                                            "rt_wasm_nan_push",
                                            [sym("loadx"), sym("i64"), sym("op"), sym("k"), 8n, 16n],
                                            sym("st")
                                          ],
                                          0n
                                        ],
                                        [sym("progn"), [sym("set!"), sym("res"), 4n], [sym("break")]]
                                      ],
                                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
                                    ],
                                    [sym("if"), [sym("!="), sym("res"), 0n], [sym("break")]]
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
            ],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("st"), 8n], 64n],
              [
                sym("sys-void"),
                sym("munmap"),
                [sym("load"), sym("i64"), sym("st"), 0n],
                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 8n], 3n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("load"), sym("i64"), sym("st"), 32n], 64n],
              [
                sym("sys-void"),
                sym("munmap"),
                [sym("load"), sym("i64"), sym("st"), 24n],
                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 32n], 3n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("res"), 4n],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
            ],
            [sym("ret"), sym("res")]
          ]
        ]
      ],
      [
        sym("routine"),
        "rt_w1d_eq_self_fast",
        [[sym("w"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
          sym("let"),
          [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]],
          [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1n], [sym("!="), sym("tg"), 5n]], [sym("ret"), 1n]],
          [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_w1d_has_nan", sym("w")], 0n], 1n, 0n]]
        ]
      ]
    ];
  }
}

/** Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`. */
// local
function xaBeWasmDietPutRoutine(caps: unknown, rtSet: unknown): unknown {
  const a0 = (
    (al_truthy((caps.get("has-u8v") ?? null)) &&
      (!((rtSet.get("rt_b_u8_vec_set") ?? null) === null)))
      ? [
        [
          sym("if"),
          [sym("=="), sym("sub"), 248n],
          [sym("tailcall"), "rt_b_u8_vec_set", sym("col"), sym("k"), sym("v")]
        ]
      ]
      : null
  );
  const a1 = (
    (al_truthy((caps.get("has-i32v") ?? null)) &&
      (!((rtSet.get("rt_b_i32_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 184n],
          [sym("tailcall"), "rt_b_i32_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a0
      )
      : a0
  );
  const a2 = (
    (al_truthy((caps.get("has-f32v") ?? null)) &&
      (!((rtSet.get("rt_b_f32_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 88n],
          [sym("tailcall"), "rt_b_f32_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a1
      )
      : a1
  );
  const a3 = (
    (al_truthy((caps.get("has-f64v") ?? null)) &&
      (!((rtSet.get("rt_b_f64_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 56n],
          [sym("tailcall"), "rt_b_f64_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a2
      )
      : a2
  );
  const a4 = (
    (al_truthy((caps.get("has-i64v") ?? null)) &&
      (!((rtSet.get("rt_b_i64_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 136n],
          [sym("tailcall"), "rt_b_i64_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a3
      )
      : a3
  );
  const a5 = (
    ((al_truthy((caps.get("has-vec") ?? null)) ||
        al_truthy((caps.get("has-f64s") ?? null)) ||
        al_truthy((caps.get("has-i64s") ?? null))) &&
      (!((rtSet.get("rt_b_vec_set") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), sym("sub"), 104n],
            [sym("=="), sym("sub"), 120n],
            [sym("=="), sym("sub"), 152n]
          ],
          [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
        ],
        a4
      )
      : a4
  );
  const a6 = (
    (al_truthy((caps.get("has-map") ?? null)) &&
      (!((rtSet.get("rt_w1d_map_put_unchecked") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 168n],
          [sym("tailcall"), "rt_w1d_map_put_unchecked", sym("col"), sym("k"), sym("v")]
        ],
        a5
      )
      : a5
  );
  return [
    sym("routine"),
    "rt_b_put",
    [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      (
        (a6 === null)
          ? [sym("set!"), sym("tg"), sym("tg")]
          : [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            cons(
              sym("let"),
              cons(
                [
                  [
                    sym("sub"),
                    sym("i64"),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
                  ]
                ],
                a6
              )
            )
          ]
      ),
      [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_put"], sym("w")]
    ]
  ];
}

/** Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`. */
// local
function xaBeWasmDietAtRoutine(caps: unknown, rtSet: unknown): unknown {
  const a0 = (
    (al_truthy((caps.get("has-u8v") ?? null)) &&
      (!((rtSet.get("rt_b_u8_vec_ref") ?? null) === null)))
      ? [
        [
          sym("if"),
          [sym("=="), sym("sub"), 248n],
          [sym("tailcall"), "rt_b_u8_vec_ref", sym("col"), sym("idx")]
        ]
      ]
      : null
  );
  const a1 = (
    (al_truthy((caps.get("has-i32v") ?? null)) &&
      (!((rtSet.get("rt_b_i32_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 184n],
          [sym("tailcall"), "rt_b_i32_vec_ref", sym("col"), sym("idx")]
        ],
        a0
      )
      : a0
  );
  const a2 = (
    (al_truthy((caps.get("has-f32v") ?? null)) &&
      (!((rtSet.get("rt_b_f32_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 88n],
          [sym("tailcall"), "rt_b_f32_vec_ref", sym("col"), sym("idx")]
        ],
        a1
      )
      : a1
  );
  const a3 = (
    (al_truthy((caps.get("has-f64v") ?? null)) &&
      (!((rtSet.get("rt_b_f64_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 56n],
          [sym("tailcall"), "rt_b_f64_vec_ref", sym("col"), sym("idx")]
        ],
        a2
      )
      : a2
  );
  const a4 = (
    (al_truthy((caps.get("has-i64v") ?? null)) &&
      (!((rtSet.get("rt_b_i64_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 136n],
          [sym("tailcall"), "rt_b_i64_vec_ref", sym("col"), sym("idx")]
        ],
        a3
      )
      : a3
  );
  const a5 = (
    (al_truthy((caps.get("has-slice") ?? null)) &&
      (!((rtSet.get("rt_b_slice_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 200n],
          [sym("tailcall"), "rt_b_slice_ref", sym("col"), sym("idx")]
        ],
        a4
      )
      : a4
  );
  const a6 = (
    (al_truthy((caps.get("has-i64s") ?? null)) &&
      (!((rtSet.get("rt_w1d_raws_at") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 152n],
          [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 1n]
        ],
        a5
      )
      : a5
  );
  const a7 = (
    (al_truthy((caps.get("has-f64s") ?? null)) &&
      (!((rtSet.get("rt_w1d_raws_at") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 120n],
          [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 0n]
        ],
        a6
      )
      : a6
  );
  const a8 = (
    (al_truthy((caps.get("has-vec") ?? null)) && (!((rtSet.get("rt_b_vec_ref") ?? null) === null)))
      ? cons(
        [
          sym("if"),
          [sym("=="), sym("sub"), 104n],
          [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
        ],
        a7
      )
      : a7
  );
  return [
    sym("routine"),
    "rt_b_at",
    [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      [
        sym("if"),
        [sym("=="), sym("tg"), 2n],
        [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 1n], [sym("=="), sym("w"), 7n]],
        [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
      ],
      (
        (a8 === null)
          ? [sym("set!"), sym("tg"), sym("tg")]
          : [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            cons(
              sym("let"),
              cons(
                [
                  [
                    sym("sub"),
                    sym("i64"),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
                  ]
                ],
                a8
              )
            )
          ]
      ),
      [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_at"], sym("w")]
    ]
  ];
}

/** Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible. */
// local
function xaBeWasmDietStrRoutine(caps: unknown, rtSet: unknown): unknown {
  const a0 = (
    (al_truthy((caps.get("has-f64") ?? null)) &&
      (!((rtSet.get("rt_b_f64_to_str") ?? null) === null)))
      ? [[sym("if"), [sym("=="), sym("sub"), 216n], [sym("tailcall"), "rt_b_f64_to_str", sym("x")]]]
      : null
  );
  const a1 = (
    (al_truthy((caps.get("has-slice") ?? null)) &&
      (!((rtSet.get("rt_b_slice_to_string") ?? null) === null)))
      ? cons(
        [sym("if"), [sym("=="), sym("sub"), 200n], [sym("tailcall"), "rt_b_slice_to_string", sym("x")]],
        a0
      )
      : a0
  );
  return [
    sym("routine"),
    "rt_b_str",
    [[sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      [sym("if"), [sym("=="), sym("tg"), 2n], [sym("ret"), sym("x")]],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]],
        [sym("tailcall"), "rt_b_number_to_string", sym("x")]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 3n], [sym("=="), sym("w"), 7n]],
        [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
      ],
      (
        (a1 === null)
          ? [sym("set!"), sym("tg"), sym("tg")]
          : [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            cons(
              sym("let"),
              cons(
                [
                  [
                    sym("sub"),
                    sym("i64"),
                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n]
                  ]
                ],
                a1
              )
            )
          ]
      ),
      [sym("tailcall"), "rt_b_format_sexp", sym("x")]
    ]
  ];
}

/** Subtype-pruned `rt_w1d_fmt_inner` omitting unreachable float, symbol, slice, typed-vec, map, pid, and vec arms. */
// local
function xaBeWasmDietFmtInnerRoutine(caps: unknown, rtSet: unknown): unknown {
  const noop = [sym("set!"), sym("sub"), sym("sub")];
  const f64Arm = (
    (al_truthy((caps.get("has-f64") ?? null)) &&
      (!((rtSet.get("rt_b_f64_to_str") ?? null) === null)))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 216n],
        [sym("ret"), [sym("call-rt"), "rt_b_f64_to_str", sym("x")]]
      ]
      : noop
  );
  const symArm = (
    al_truthy((caps.get("uses-syms") ?? null))
      ? [sym("if"), [sym("=="), sym("tg"), 3n], [sym("tailcall"), "rt_w1d_fmt_sym", sym("x")]]
      : [sym("set!"), sym("tg"), sym("tg")]
  );
  const slcArm = (
    al_truthy((caps.get("has-slice") ?? null))
      ? [sym("if"), [sym("=="), sym("sub"), 200n], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 1n]]
      : noop
  );
  const mapArm = (
    al_truthy((caps.get("has-map") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 168n],
        [
          sym("tailcall"),
          "rt_w1d_fmt_tag_len",
          [sym("data"), "rt_d_fmt_map_pfx"],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
        ]
      ]
      : noop
  );
  const i64vArm = (
    al_truthy((caps.get("has-i64v") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 136n],
        [
          sym("tailcall"),
          "rt_w1d_fmt_tag_len",
          [sym("data"), "rt_d_fmt_i64v_pfx"],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
        ]
      ]
      : noop
  );
  const f64vArm = (
    al_truthy((caps.get("has-f64v") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 56n],
        [
          sym("tailcall"),
          "rt_w1d_fmt_tag_len",
          [sym("data"), "rt_d_fmt_f64v_pfx"],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
        ]
      ]
      : noop
  );
  const f32vArm = (
    al_truthy((caps.get("has-f32v") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 88n],
        [
          sym("tailcall"),
          "rt_w1d_fmt_tag_len",
          [sym("data"), "rt_d_fmt_f32v_pfx"],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
        ]
      ]
      : noop
  );
  const i32vArm = (
    al_truthy((caps.get("has-i32v") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 184n],
        [
          sym("tailcall"),
          "rt_w1d_fmt_tag_len",
          [sym("data"), "rt_d_fmt_i32v_pfx"],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
        ]
      ]
      : noop
  );
  const u8vArm = (
    al_truthy((caps.get("has-u8v") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 248n],
        [
          sym("tailcall"),
          "rt_w1d_fmt_tag_len",
          [sym("data"), "rt_d_fmt_u8v_pfx"],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]
        ]
      ]
      : noop
  );
  const pidArm = (
    al_truthy((caps.get("has-pid") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 72n],
        [
          sym("let*"),
          [
            [sym("pv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]],
            [sym("ns"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("shr"), sym("pv"), 32n]]],
            [sym("ls"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("and"), sym("pv"), 4294967295n]]],
            [
              sym("s1"),
              sym("val"),
              [sym("call"), "rt_str_append2", [sym("data"), "rt_d_fmt_pid_pfx"], sym("ns")]
            ],
            [sym("s2"), sym("val"), [sym("call"), "rt_str_append2", sym("s1"), [sym("data"), "rt_d_fmt_dotch"]]],
            [sym("s3"), sym("val"), [sym("call"), "rt_str_append2", sym("s2"), sym("ls")]]
          ],
          [sym("tailcall"), "rt_str_append2", sym("s3"), [sym("data"), "rt_d_fmt_gt"]]
        ]
      ]
      : noop
  );
  const ebArm = (
    al_truthy((caps.get("has-ext-bytes") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 64n],
        [
          sym("tailcall"),
          "rt_w1d_fmt_tag_len",
          [sym("data"), "rt_d_fmt_eb_pfx"],
          [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 24n]
        ]
      ]
      : noop
  );
  const vecArm = (
    al_truthy((caps.get("has-vec") ?? null))
      ? [
        sym("if"),
        [sym("=="), sym("sub"), 104n],
        [
          sym("let"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8n]],
            [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [null]]],
            [sym("tot"), sym("i64"), 2n],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("if"),
              [sym(">"), sym("i"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]]
              ]
            ],
            [
              sym("let*"),
              [
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("loadx"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5n]],
                    sym("i"),
                    8n,
                    16n
                  ]
                ],
                [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
              ],
              [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
              [
                sym("set!"),
                sym("tot"),
                [
                  sym("+"),
                  sym("tot"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2n]], 8n]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("set!"),
            sym("rchunks"),
            [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
          ],
          [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1n]]
        ]
      ]
      : noop
  );
  const rawsArm = (
    ((al_truthy((caps.get("has-f64s") ?? null)) || al_truthy((caps.get("has-i64s") ?? null))) &&
      (!((rtSet.get("rt_w1d_i64_to_val") ?? null) === null)))
      ? [
        sym("if"),
        [sym("or"), [sym("=="), sym("sub"), 120n], [sym("=="), sym("sub"), 152n]],
        [
          sym("let"),
          [
            [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8n], 8n], 3n]],
            [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [null]]],
            [sym("tot"), sym("i64"), 2n],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("n")],
            [
              sym("if"),
              [sym(">"), sym("i"), 0n],
              [
                sym("progn"),
                [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1n]]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("x")], 5n]],
                [
                  sym("el"),
                  sym("val"),
                  [
                    sym("if"),
                    [sym("=="), sym("i"), 0n],
                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8n],
                    (
                      (al_truthy((caps.get("has-f64s") ?? null)) && (!((rtSet.get("rt_f64_box") ?? null) === null)))
                        ? [
                          sym("if"),
                          [sym("=="), sym("sub"), 120n],
                          [
                            sym("call"),
                            "rt_f64_box",
                            [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                          ],
                          [
                            sym("call"),
                            "rt_w1d_i64_to_val",
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                          ]
                        ]
                        : [
                          sym("call"),
                          "rt_w1d_i64_to_val",
                          [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8n, 8n]
                        ]
                    )
                  ]
                ],
                [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
              ],
              [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
              [
                sym("set!"),
                sym("tot"),
                [
                  sym("+"),
                  sym("tot"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2n]], 8n]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("set!"),
            sym("rchunks"),
            [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
          ],
          [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1n]]
        ]
      ]
      : noop
  );
  return [
    sym("routine"),
    "rt_w1d_fmt_inner",
    [[sym("x"), sym("val")]],
    sym("->"),
    [sym("val")],
    [
      sym("let*"),
      [
        [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
        [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
      ],
      [sym("if"), [sym("=="), sym("w"), 7n], [sym("ret"), [sym("data"), "rt_d_nil"]]],
      [
        sym("if"),
        [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
        [sym("ret"), [sym("data"), "rt_d_t"]]
      ],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("tg"), 0n], [sym("=="), sym("tg"), 6n]],
        [sym("tailcall"), "rt_b_number_to_string", sym("x")]
      ],
      [sym("if"), [sym("=="), sym("tg"), 2n], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 0n]],
      symArm,
      [sym("if"), [sym("=="), sym("tg"), 4n], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
      [sym("if"), [sym("=="), sym("tg"), 1n], [sym("tailcall"), "rt_w1d_fmt_list", sym("x")]],
      [
        sym("if"),
        [sym("=="), sym("tg"), 5n],
        [
          sym("let*"),
          [
            [sym("op_i"), sym("i64"), [sym("-"), sym("w"), 5n]],
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 0n]],
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248n]]
          ],
          f64Arm,
          slcArm,
          mapArm,
          i64vArm,
          f64vArm,
          f32vArm,
          i32vArm,
          u8vArm,
          [sym("if"), [sym("=="), sym("sub"), 176n], [sym("ret"), [sym("data"), "rt_d_fmt_fut"]]],
          ebArm,
          pidArm,
          vecArm,
          rawsArm
        ]
      ],
      [sym("ret"), [sym("data"), "rt_d_obj_str"]]
    ]
  ];
}

/** Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`. */
// local
function xaBeWasmDietNoF64One(nm: unknown): unknown {
  return [
    sym("routine"),
    nm,
    [[sym("a"), sym("val")], [sym("b"), sym("val")]],
    sym("->"),
    [sym("val")],
    [sym("attrs"), sym("noguard")],
    [sym("call-void"), "rt_err_not_num"],
    [sym("ret"), [null]]
  ];
}

/** Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false. */
// local
function xaBeWasmDietNoF64Arith(rtSet: unknown): unknown {
  const r0 = (
    (!((rtSet.get("rt_b_f64_div") ?? null) === null))
      ? [xaBeWasmDietNoF64One("rt_b_f64_div")]
      : null
  );
  const r1 = (
    (!((rtSet.get("rt_b_f64_mul") ?? null) === null))
      ? cons(xaBeWasmDietNoF64One("rt_b_f64_mul"), r0)
      : r0
  );
  const r2 = (
    (!((rtSet.get("rt_b_f64_sub") ?? null) === null))
      ? cons(xaBeWasmDietNoF64One("rt_b_f64_sub"), r1)
      : r1
  );
  if ((!((rtSet.get("rt_b_f64_add") ?? null) === null))) {
    return cons(xaBeWasmDietNoF64One("rt_b_f64_add"), r2);
  } else {
    return r2;
  }
}

/**
 * Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
 * dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
 */
// local
function xaBeWasmDietHamtRoutines(rtSet: unknown): unknown {
  const hasErr = al_bool((!((rtSet.get("rt_w1d_err_not_map_val") ?? null) === null)));
  const p0 = (
    (al_truthy(hasErr) && (!((rtSet.get("rt_w1d_map_put_slow") ?? null) === null)))
      ? [
        [
          sym("routine"),
          "rt_w1d_map_put_unchecked",
          [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
        ],
        [
          sym("routine"),
          "rt_b_map_put",
          [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("w"), 7n], 5n],
                [
                  sym("!="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
                  168n
                ]
              ],
              [sym("tailcall"), "rt_w1d_err_not_map_val"]
            ],
            [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
          ]
        ],
        [
          sym("routine"),
          "rt_fbip_map_put",
          [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [sym("tailcall"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]
        ]
      ]
      : null
  );
  const g0 = (
    (al_truthy(hasErr) && (!((rtSet.get("rt_w1d_map_find_slow") ?? null) === null)))
      ? [
        [
          sym("routine"),
          "rt_b_map_get_raw",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [
              [
                sym("r"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11n]
              ]
            ],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7n], [sym("ret"), [null]]],
            [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 1n]
          ]
        ],
        [
          sym("routine"),
          "rt_b_map_has_raw",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [
              [
                sym("r"),
                sym("val"),
                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11n]
              ]
            ],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7n], [sym("ret"), [null]]],
            [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 2n]
          ]
        ],
        [
          sym("routine"),
          "rt_b_map_get",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("w"), 7n], 5n],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 168n]
              ],
              [sym("tailcall"), "rt_w1d_err_not_map_val"]
            ],
            [sym("tailcall"), "rt_b_map_get_raw", sym("m"), sym("k")]
          ]
        ],
        [
          sym("routine"),
          "rt_b_map_has",
          [[sym("m"), sym("val")], [sym("k"), sym("val")]],
          sym("->"),
          [sym("val")],
          [sym("attrs"), sym("noguard")],
          [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("and"), sym("w"), 7n], 5n],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 168n]
              ],
              [sym("tailcall"), "rt_w1d_err_not_map_val"]
            ],
            [sym("tailcall"), "rt_b_map_has_raw", sym("m"), sym("k")]
          ]
        ]
      ]
      : null
  );
  return xaAppendFast(p0, g0);
}

/**
 * Subtype-pruned `rt_w1d_key_cmp_atom` omitting unconstructible vector/slice/float/symbol arms and avoiding `rt_b_str`
 * on rank-10 atoms when `has-pid` is false (`#<fn>` < `#<future>` < `#<obj>` matches `rt_b_str` order exactly).
 * All arm templates live in one quoted list (>= 128 cells) so they pack into the lazy static quote DAG (zero init-prefix cost).
 */
// local
function xaBeWasmDietKeyCmpAtomRoutine(caps: unknown): unknown {
  const tpl = [
    [sym("set!"), sym("ra"), sym("ra")],
    [
      sym("if"),
      [sym("=="), sym("ra"), 1n],
      [
        sym("tailcall"),
        "rt_w1d_cmp_f64",
        [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]], 8n],
        [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]], 8n]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ra"), 3n],
      [
        sym("let"),
        [
          [sym("sa"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("a")]],
          [sym("sb"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("b")]]
        ],
        [sym("tailcall"), "rt_w1d_cmp_str", sym("sa"), sym("sb")]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ra"), 8n],
      [
        sym("let*"),
        [
          [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
          [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
          [sym("sa"), sym("val"), [sym("load"), sym("val"), sym("oa"), 8n]],
          [sym("sb"), sym("val"), [sym("load"), sym("val"), sym("ob"), 8n]]
        ],
        [
          sym("tailcall"),
          "rt_w1d_cmp_bytes",
          [
            sym("+"),
            [sym("-"), [sym("val->i64"), sym("sa")], 2n],
            [sym("+"), 16n, [sym("load"), sym("i64"), sym("oa"), 16n]]
          ],
          [sym("load"), sym("i64"), sym("oa"), 24n],
          [
            sym("+"),
            [sym("-"), [sym("val->i64"), sym("sb")], 2n],
            [sym("+"), 16n, [sym("load"), sym("i64"), sym("ob"), 16n]]
          ],
          [sym("load"), sym("i64"), sym("ob"), 24n]
        ]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ra"), 9n],
      [
        sym("let*"),
        [
          [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
          [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
          [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
          [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
        ],
        [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
        [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("la")],
            [
              sym("let"),
              [
                [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("oa"), sym("i"), 8n, 16n]],
                [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("ob"), sym("i"), 8n, 16n]]
              ],
              [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1n]],
              [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ra"), 11n],
      [
        sym("let*"),
        [
          [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
          [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
          [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
          [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
        ],
        [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
        [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("la")],
            [
              sym("let"),
              [
                [
                  sym("cf"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1d_cmp_f64",
                    [sym("loadx"), sym("f64"), sym("oa"), sym("i"), 8n, 16n],
                    [sym("loadx"), sym("f64"), sym("ob"), sym("i"), 8n, 16n]
                  ]
                ]
              ],
              [sym("if"), [sym("!="), sym("cf"), 0n], [sym("ret"), sym("cf")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ra"), 12n],
      [
        sym("let*"),
        [
          [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
          [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
          [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
          [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
        ],
        [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
        [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("la")],
            [
              sym("let"),
              [
                [
                  sym("cf"),
                  sym("i64"),
                  [
                    sym("call"),
                    "rt_w1d_cmp_f64",
                    [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("oa"), sym("i"), 4n, 16n]],
                    [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("ob"), sym("i"), 4n, 16n]]
                  ]
                ]
              ],
              [sym("if"), [sym("!="), sym("cf"), 0n], [sym("ret"), sym("cf")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ra"), 13n],
      [
        sym("let*"),
        [
          [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
          [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
          [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
          [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
        ],
        [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
        [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("la")],
            [
              sym("let"),
              [
                [
                  sym("va"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("oa"), sym("i"), 4n, 16n]]
                ],
                [
                  sym("vb"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("ob"), sym("i"), 4n, 16n]]
                ]
              ],
              [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1n]],
              [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("if"),
      [sym("=="), sym("ra"), 14n],
      [
        sym("let*"),
        [
          [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5n]]],
          [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5n]]],
          [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8n]],
          [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8n]]
        ],
        [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1n]],
        [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1n]],
        [
          sym("let"),
          [[sym("i"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("la")],
            [
              sym("let"),
              [
                [
                  sym("va"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("oa"), sym("i"), 1n, 16n]]
                ],
                [
                  sym("vb"),
                  sym("i64"),
                  [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("ob"), sym("i"), 1n, 16n]]
                ]
              ],
              [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1n]],
              [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1n]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), 0n]
      ]
    ],
    [
      sym("let*"),
      [
        [sym("sa"), sym("val"), [sym("call"), "rt_b_str", sym("a")]],
        [sym("sb"), sym("val"), [sym("call"), "rt_b_str", sym("b")]]
      ],
      [sym("tailcall"), "rt_w1d_cmp_str", sym("sa"), sym("sb")]
    ],
    [
      sym("let*"),
      [
        [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
        [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
        [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7n]],
        [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7n]],
        [
          sym("ka"),
          sym("i64"),
          [
            sym("if"),
            [sym("=="), sym("ta"), 4n],
            0n,
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("ta"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5n]], 0n], 248n],
                  176n
                ]
              ],
              1n,
              2n
            ]
          ]
        ],
        [
          sym("kb"),
          sym("i64"),
          [
            sym("if"),
            [sym("=="), sym("tb"), 4n],
            0n,
            [
              sym("if"),
              [
                sym("and"),
                [sym("=="), sym("tb"), 5n],
                [
                  sym("=="),
                  [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5n]], 0n], 248n],
                  176n
                ]
              ],
              1n,
              2n
            ]
          ]
        ]
      ],
      [
        sym("ret"),
        [
          sym("if"),
          [sym("<"), sym("ka"), sym("kb")],
          -1n,
          [sym("if"), [sym(">"), sym("ka"), sym("kb")], 1n, 0n]
        ]
      ]
    ],
    [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("ra"), sym("i64")]],
    [sym("i64")],
    [sym("if"), [sym("=="), sym("ra"), 0n], [sym("tailcall"), "rt_w1d_cmp_num", sym("a"), sym("b")]],
    [sym("if"), [sym("=="), sym("ra"), 2n], [sym("tailcall"), "rt_w1d_cmp_str", sym("a"), sym("b")]],
    [sym("if"), [sym("=="), sym("ra"), 4n], [sym("ret"), 0n]]
  ];
  const noop = nth(0n, tpl);
  return [
    sym("routine"),
    "rt_w1d_key_cmp_atom",
    nth(11n, tpl),
    sym("->"),
    nth(12n, tpl),
    nth(13n, tpl),
    (al_truthy((caps.get("has-f64") ?? null)) ? nth(1n, tpl) : noop),
    nth(14n, tpl),
    (al_truthy((caps.get("uses-syms") ?? null)) ? nth(2n, tpl) : noop),
    nth(15n, tpl),
    (al_truthy((caps.get("has-slice") ?? null)) ? nth(3n, tpl) : noop),
    (al_truthy((caps.get("has-i64v") ?? null)) ? nth(4n, tpl) : noop),
    (al_truthy((caps.get("has-f64v") ?? null)) ? nth(5n, tpl) : noop),
    (al_truthy((caps.get("has-f32v") ?? null)) ? nth(6n, tpl) : noop),
    (al_truthy((caps.get("has-i32v") ?? null)) ? nth(7n, tpl) : noop),
    (al_truthy((caps.get("has-u8v") ?? null)) ? nth(8n, tpl) : noop),
    (al_truthy((caps.get("has-pid") ?? null)) ? nth(9n, tpl) : nth(10n, tpl))
  ];
}

/**
 * Compact Wasm32 f32 dot/sum kernels without software FMA or dead AVX2 tiled branches.
 * Exact IEEE-754 parity: f32->f64(a)*f32->f64(b) has at most 48 significand bits (exact in f64), so fadd(fmul) == fma.
 */
// local
function xaBeWasmDietF32DotRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_f32_red_chunk",
      [
        [sym("a"), sym("val")],
        [sym("b"), sym("val")],
        [sym("start"), sym("i64")],
        [sym("m"), sym("i64")],
        [sym("has_avx"), sym("i64")],
        [sym("dot"), sym("i64")]
      ],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [
            sym("pa"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5n], 16n],
                [sym("shl"), sym("start"), 2n]
              ]
            ]
          ],
          [
            sym("pb"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [
                sym("+"),
                [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5n], 16n],
                [sym("shl"), sym("start"), 2n]
              ]
            ]
          ],
          [sym("k"), sym("i64"), 0n],
          [sym("acc"), sym("f64"), [sym("f"), 0.0]]
        ],
        [
          sym("if"),
          [sym("!="), sym("dot"), 0n],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("m")],
            [
              sym("set!"),
              sym("acc"),
              [
                sym("fadd"),
                sym("acc"),
                [
                  sym("fmul"),
                  [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]],
                  [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 0n]]
                ]
              ]
            ],
            [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
            [sym("set!"), sym("pb"), [sym("ptr+"), sym("pb"), 4n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ],
          [
            sym("while"),
            [sym("<"), sym("k"), sym("m")],
            [
              sym("set!"),
              sym("acc"),
              [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0n]]]
            ],
            [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
          ]
        ],
        [sym("ret"), sym("acc")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f32_dot32_sc",
      [[sym("qp"), sym("i64")], [sym("rp"), sym("i64")], [sym("dim"), sym("i64")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("acc"), sym("ptr"), [sym("alloca"), 128n]],
          [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
          [sym("pr"), sym("ptr"), [sym("i64->ptr"), sym("rp")]],
          [sym("lim16"), sym("i64"), [sym("and"), sym("dim"), -16n]],
          [sym("j"), sym("i64"), 0n],
          [sym("k"), sym("i64"), 0n],
          [sym("d"), sym("f64"), [sym("f"), 0.0]]
        ],
        [
          sym("while"),
          [sym("<"), sym("j"), 16n],
          [sym("storex"), sym("f64"), sym("acc"), sym("j"), 8n, 0n, [sym("f"), 0.0]],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("lim16")],
          [sym("set!"), sym("j"), 0n],
          [
            sym("while"),
            [sym("<"), sym("j"), 16n],
            [
              sym("storex"),
              sym("f64"),
              sym("acc"),
              sym("j"),
              8n,
              0n,
              [
                sym("f32->f64"),
                [
                  sym("f64->f32"),
                  [
                    sym("fadd"),
                    [
                      sym("fmul"),
                      [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4n, 0n]],
                      [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4n, 0n]]
                    ],
                    [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 0n]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
          ],
          [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 64n]],
          [sym("set!"), sym("pr"), [sym("ptr+"), sym("pr"), 64n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
        ],
        [
          sym("if"),
          [sym("<="), [sym("+"), sym("k"), 8n], sym("dim")],
          [
            sym("progn"),
            [sym("set!"), sym("j"), 0n],
            [
              sym("while"),
              [sym("<"), sym("j"), 8n],
              [
                sym("storex"),
                sym("f64"),
                sym("acc"),
                sym("j"),
                8n,
                0n,
                [
                  sym("f32->f64"),
                  [
                    sym("f64->f32"),
                    [
                      sym("fadd"),
                      [
                        sym("fmul"),
                        [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4n, 0n]],
                        [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4n, 0n]]
                      ],
                      [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 0n]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
            ],
            [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 32n]],
            [sym("set!"), sym("pr"), [sym("ptr+"), sym("pr"), 32n]],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
          ]
        ],
        [sym("set!"), sym("j"), 0n],
        [
          sym("while"),
          [sym("<"), sym("j"), 8n],
          [
            sym("storex"),
            sym("f64"),
            sym("acc"),
            sym("j"),
            8n,
            0n,
            [
              sym("f32->f64"),
              [
                sym("f64->f32"),
                [
                  sym("fadd"),
                  [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 0n],
                  [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8n, 64n]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("j"), [sym("+"), sym("j"), 1n]]
        ],
        [
          sym("set!"),
          sym("d"),
          [
            sym("fadd"),
            [
              sym("fadd"),
              [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 0n], [sym("load"), sym("f64"), sym("acc"), 32n]],
              [
                sym("fadd"),
                [sym("load"), sym("f64"), sym("acc"), 16n],
                [sym("load"), sym("f64"), sym("acc"), 48n]
              ]
            ],
            [
              sym("fadd"),
              [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 8n], [sym("load"), sym("f64"), sym("acc"), 40n]],
              [
                sym("fadd"),
                [sym("load"), sym("f64"), sym("acc"), 24n],
                [sym("load"), sym("f64"), sym("acc"), 56n]
              ]
            ]
          ]
        ],
        [
          sym("while"),
          [sym("<"), sym("k"), sym("dim")],
          [
            sym("set!"),
            sym("d"),
            [
              sym("fadd"),
              sym("d"),
              [
                sym("fmul"),
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0n]],
                [sym("f32->f64"), [sym("load"), sym("f32"), sym("pr"), 0n]]
              ]
            ]
          ],
          [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 4n]],
          [sym("set!"), sym("pr"), [sym("ptr+"), sym("pr"), 4n]],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
        ],
        [sym("ret"), sym("d")]
      ]
    ]
  ];
}

/** Compact Wasm32 64-round SHA-256 block compression loop (replaces 3.4 KiB 8x-unrolled x86-64 scalar block). */
// local
function xaBeWasmDietCompactSha256Routine(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sha256_block_scalar",
      [[sym("st"), sym("ptr")], [sym("blk"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("wbuf"), sym("ptr"), [sym("alloca"), 256n]],
          [sym("kp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_k64"]]]],
          [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
          [sym("m32"), sym("i64"), 4294967295n],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 16n],
          [
            sym("let"),
            [
              [
                sym("w"),
                sym("i64"),
                [
                  sym("shr"),
                  [sym("bswap64"), [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("bp"), sym("i"), 4n, 0n]]],
                  32n
                ]
              ]
            ],
            [sym("storex"), sym("i32"), sym("wbuf"), sym("i"), 4n, 0n, [sym("trunc"), sym("i32"), sym("w")]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), 64n],
          [
            sym("let*"),
            [
              [
                sym("w15"),
                sym("i64"),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 15n], 4n, 0n]
                ]
              ],
              [
                sym("w2"),
                sym("i64"),
                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 2n], 4n, 0n]]
              ],
              [
                sym("s0"),
                sym("i64"),
                [
                  sym("xor"),
                  [
                    sym("xor"),
                    [sym("or"), [sym("shr"), sym("w15"), 7n], [sym("and"), [sym("shl"), sym("w15"), 25n], sym("m32")]],
                    [sym("or"), [sym("shr"), sym("w15"), 18n], [sym("and"), [sym("shl"), sym("w15"), 14n], sym("m32")]]
                  ],
                  [sym("shr"), sym("w15"), 3n]
                ]
              ],
              [
                sym("s1"),
                sym("i64"),
                [
                  sym("xor"),
                  [
                    sym("xor"),
                    [sym("or"), [sym("shr"), sym("w2"), 17n], [sym("and"), [sym("shl"), sym("w2"), 15n], sym("m32")]],
                    [sym("or"), [sym("shr"), sym("w2"), 19n], [sym("and"), [sym("shl"), sym("w2"), 13n], sym("m32")]]
                  ],
                  [sym("shr"), sym("w2"), 10n]
                ]
              ],
              [
                sym("wi"),
                sym("i64"),
                [
                  sym("+"),
                  [
                    sym("+"),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 16n], 4n, 0n]
                    ],
                    sym("s0")
                  ],
                  [
                    sym("+"),
                    [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 7n], 4n, 0n]],
                    sym("s1")
                  ]
                ]
              ]
            ],
            [sym("storex"), sym("i32"), sym("wbuf"), sym("i"), 4n, 0n, [sym("trunc"), sym("i32"), sym("wi")]]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [
          sym("let"),
          [
            [sym("a"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0n]]],
            [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4n]]],
            [sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8n]]],
            [sym("d"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12n]]],
            [sym("e"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16n]]],
            [sym("f"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 20n]]],
            [sym("g"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 24n]]],
            [sym("h"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 28n]]]
          ],
          [sym("set!"), sym("i"), 0n],
          [
            sym("while"),
            [sym("<"), sym("i"), 64n],
            [
              sym("let*"),
              [
                [
                  sym("s1"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("xor"),
                      [sym("or"), [sym("shr"), sym("e"), 6n], [sym("and"), [sym("shl"), sym("e"), 26n], sym("m32")]],
                      [sym("or"), [sym("shr"), sym("e"), 11n], [sym("and"), [sym("shl"), sym("e"), 21n], sym("m32")]]
                    ],
                    [sym("or"), [sym("shr"), sym("e"), 25n], [sym("and"), [sym("shl"), sym("e"), 7n], sym("m32")]]
                  ]
                ],
                [
                  sym("ch"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [sym("and"), sym("e"), sym("f")],
                    [sym("and"), [sym("xor"), sym("e"), sym("m32")], sym("g")]
                  ]
                ],
                [
                  sym("t1"),
                  sym("i64"),
                  [
                    sym("and"),
                    [
                      sym("+"),
                      [sym("+"), [sym("+"), sym("h"), sym("s1")], sym("ch")],
                      [
                        sym("+"),
                        [sym("loadx"), sym("i64"), sym("kp"), sym("i"), 8n, 0n],
                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), sym("i"), 4n, 0n]]
                      ]
                    ],
                    sym("m32")
                  ]
                ],
                [
                  sym("s0"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("xor"),
                      [sym("or"), [sym("shr"), sym("a"), 2n], [sym("and"), [sym("shl"), sym("a"), 30n], sym("m32")]],
                      [sym("or"), [sym("shr"), sym("a"), 13n], [sym("and"), [sym("shl"), sym("a"), 19n], sym("m32")]]
                    ],
                    [sym("or"), [sym("shr"), sym("a"), 22n], [sym("and"), [sym("shl"), sym("a"), 10n], sym("m32")]]
                  ]
                ],
                [
                  sym("maj"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [sym("xor"), [sym("and"), sym("a"), sym("b")], [sym("and"), sym("a"), sym("c")]],
                    [sym("and"), sym("b"), sym("c")]
                  ]
                ],
                [sym("t2"), sym("i64"), [sym("and"), [sym("+"), sym("s0"), sym("maj")], sym("m32")]]
              ],
              [sym("set!"), sym("h"), sym("g")],
              [sym("set!"), sym("g"), sym("f")],
              [sym("set!"), sym("f"), sym("e")],
              [sym("set!"), sym("e"), [sym("and"), [sym("+"), sym("d"), sym("t1")], sym("m32")]],
              [sym("set!"), sym("d"), sym("c")],
              [sym("set!"), sym("c"), sym("b")],
              [sym("set!"), sym("b"), sym("a")],
              [sym("set!"), sym("a"), [sym("and"), [sym("+"), sym("t1"), sym("t2")], sym("m32")]]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ],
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
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            20n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 20n]], sym("f")]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            24n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 24n]], sym("g")]
            ]
          ],
          [
            sym("store"),
            sym("i32"),
            sym("st"),
            28n,
            [
              sym("trunc"),
              sym("i32"),
              [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 28n]], sym("h")]
            ]
          ]
        ],
        [sym("ret")]
      ]
    ]
  ];
}

/** Compact Wasm32 `rt_w1d_heap_down_max` and `rt_b_bytes_concat` under `--wasm-compact`. */
// local
function xaBeWasmDietCompactHeapRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_wasm_pair_lt",
      [[sym("k1"), sym("f64")], [sym("p1"), sym("f64")], [sym("k2"), sym("f64")], [sym("p2"), sym("f64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("f<"), sym("k1"), sym("k2")], [sym("ret"), 1n]],
      [sym("if"), [sym("f<"), sym("k2"), sym("k1")], [sym("ret"), 0n]],
      [
        sym("let*"),
        [
          [
            sym("a"),
            sym("i64"),
            [
              sym("select"),
              [sym("f-ord"), sym("k1"), sym("k1")],
              [sym("f64->bits"), sym("k1")],
              9223372036854775807n
            ]
          ],
          [
            sym("b"),
            sym("i64"),
            [
              sym("select"),
              [sym("f-ord"), sym("k2"), sym("k2")],
              [sym("f64->bits"), sym("k2")],
              9223372036854775807n
            ]
          ]
        ],
        [sym("set!"), sym("a"), [sym("xor"), sym("a"), [sym("shr"), [sym("sar"), sym("a"), 63n], 1n]]],
        [sym("set!"), sym("b"), [sym("xor"), sym("b"), [sym("shr"), [sym("sar"), sym("b"), 63n], 1n]]],
        [
          sym("if"),
          [sym("!="), sym("a"), sym("b")],
          [sym("ret"), [sym("select"), [sym("<"), sym("a"), sym("b")], 1n, 0n]]
        ],
        [
          sym("set!"),
          sym("a"),
          [
            sym("select"),
            [sym("f-ord"), sym("p1"), sym("p1")],
            [sym("f64->bits"), sym("p1")],
            9223372036854775807n
          ]
        ],
        [
          sym("set!"),
          sym("b"),
          [
            sym("select"),
            [sym("f-ord"), sym("p2"), sym("p2")],
            [sym("f64->bits"), sym("p2")],
            9223372036854775807n
          ]
        ],
        [sym("set!"), sym("a"), [sym("xor"), sym("a"), [sym("shr"), [sym("sar"), sym("a"), 63n], 1n]]],
        [sym("set!"), sym("b"), [sym("xor"), sym("b"), [sym("shr"), [sym("sar"), sym("b"), 63n], 1n]]],
        [
          sym("if"),
          [sym("!="), sym("a"), sym("b")],
          [sym("ret"), [sym("select"), [sym("<"), sym("a"), sym("b")], 1n, 0n]]
        ],
        [sym("set!"), sym("a"), [sym("f64->bits"), sym("k1")]],
        [sym("set!"), sym("b"), [sym("f64->bits"), sym("k2")]],
        [
          sym("if"),
          [sym("!="), sym("a"), sym("b")],
          [sym("ret"), [sym("select"), [sym("<"), sym("a"), sym("b")], 1n, 0n]]
        ],
        [
          sym("ret"),
          [sym("select"), [sym("<"), [sym("f64->bits"), sym("p1")], [sym("f64->bits"), sym("p2")]], 1n, 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_heap_down_max",
      [
        [sym("h"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("i"), sym("i64")],
        [sym("key"), sym("f64")],
        [sym("pay"), sym("f64")],
        [sym("e"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("pe"), sym("i64"), [sym("+"), sym("h"), [sym("shl"), sym("n"), 4n]]],
          [sym("dh"), sym("i64"), [sym("-"), 16n, sym("h")]],
          [sym("pj"), sym("i64"), [sym("+"), sym("h"), [sym("shl"), sym("i"), 4n]]],
          [sym("pl"), sym("i64"), [sym("+"), [sym("+"), sym("pj"), sym("pj")], sym("dh")]],
          [sym("x"), sym("f64"), sym("key")],
          [sym("y"), sym("f64"), sym("pay")],
          [sym("left"), sym("i64"), sym("e")]
        ],
        [
          sym("while"),
          [sym(">="), sym("left"), 0n],
          [
            sym("while"),
            [sym("u<"), sym("pl"), sym("pe")],
            [
              sym("let"),
              [[sym("pc"), sym("i64"), sym("pl")]],
              [
                sym("if"),
                [sym("u<"), [sym("+"), sym("pl"), 16n], sym("pe")],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("call"),
                      "rt_wasm_pair_lt",
                      [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 0n],
                      [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 8n],
                      [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 16n],
                      [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 24n]
                    ],
                    0n
                  ],
                  [sym("set!"), sym("pc"), [sym("+"), sym("pl"), 16n]]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("ck"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 0n]],
                  [sym("cp"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("call"), "rt_wasm_pair_lt", sym("x"), sym("y"), sym("ck"), sym("cp")], 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0n, sym("ck")],
                    [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8n, sym("cp")],
                    [sym("set!"), sym("pj"), sym("pc")],
                    [sym("set!"), sym("pl"), [sym("+"), [sym("+"), sym("pc"), sym("pc")], sym("dh")]]
                  ],
                  [sym("set!"), sym("pl"), sym("pe")]
                ]
              ]
            ]
          ],
          [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0n, sym("x")],
          [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8n, sym("y")],
          [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]],
          [
            sym("if"),
            [sym(">="), sym("left"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("pe"), [sym("-"), sym("pe"), 16n]],
              [sym("set!"), sym("pj"), [sym("-"), 16n, sym("dh")]],
              [sym("set!"), sym("x"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pe")], 0n]],
              [sym("set!"), sym("y"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pe")], 8n]],
              [
                sym("store"),
                sym("f64"),
                [sym("i64->ptr"), sym("pe")],
                0n,
                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0n]
              ],
              [
                sym("store"),
                sym("f64"),
                [sym("i64->ptr"), sym("pe")],
                8n,
                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8n]
              ],
              [sym("set!"), sym("pl"), [sym("+"), sym("pj"), 16n]]
            ]
          ]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_b_bytes_concat",
      [[sym("lst"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]], [sym("tot"), sym("i64"), 0n]],
        [
          sym("if"),
          [sym("=="), sym("cur"), 7n],
          [
            sym("ret"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("cur"), 7n], 1n],
          [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
        ],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n], 7n],
          [
            sym("let"),
            [
              [
                sym("hd"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hd"), 7n], 2n],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ],
            [sym("ret"), [sym("i64->val"), sym("hd")]]
          ]
        ],
        [
          sym("while"),
          [sym("!="), sym("cur"), 7n],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("cur"), 7n], 1n],
            [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [null]]]
          ],
          [
            sym("let"),
            [
              [
                sym("hd"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 8n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hd"), 7n], 2n],
              [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
            ],
            [
              sym("set!"),
              sym("tot"),
              [sym("+"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("hd"), 2n]], 8n]]
            ],
            [
              sym("if"),
              [sym("<"), sym("tot"), 0n],
              [sym("progn"), [sym("call-void"), "rt_err_str_big_val"], [sym("ret"), [null]]]
            ]
          ],
          [
            sym("set!"),
            sym("cur"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1n]], 16n]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tot"), 0n],
          [
            sym("ret"),
            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0n]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
            [sym("dp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2n], 16n]],
            [sym("c2"), sym("i64"), [sym("val->i64"), sym("lst")]]
          ],
          [
            sym("while"),
            [sym("!="), sym("c2"), 7n],
            [
              sym("let*"),
              [
                [sym("hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("c2"), 1n]], 8n]],
                [sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("hd"), 2n]], 8n]]
              ],
              [
                sym("if"),
                [sym(">"), sym("sl"), 0n],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("dp")],
                  [sym("i64->ptr"), [sym("+"), [sym("-"), sym("hd"), 2n], 16n]],
                  sym("sl")
                ]
              ],
              [sym("set!"), sym("dp"), [sym("+"), sym("dp"), sym("sl")]],
              [
                sym("set!"),
                sym("c2"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("c2"), 1n]], 16n]
              ]
            ]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ]
  ];
}

/** Build one `rt_alloc_vecK_wasm` routine form for `k` slots (`params` = `(a b ...)`). */
// local
function xaBeWasmDietMkAllocVecRt(k: unknown, params: unknown): unknown {
  const sz = al_wrap((16n + al_wrap((8n * k))));
  const hdr = (al_wrap((sz << 8n)) | 104n);
  const pds = xaBeWasmDietValParams(params, null);
  const sts = xaBeWasmDietVecStores(params, 16n, null);
  return [
    sym("routine"),
    ("rt_alloc_vec" + (al_str(k) + "_wasm")),
    pds,
    sym("->"),
    [sym("val")],
    cons(
      sym("let*"),
      cons(
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sz]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        cons(
          [sym("store"), sym("i64"), sym("pp"), 0n, hdr],
          cons(
            [sym("store"), sym("i64"), sym("pp"), 8n, k],
            xaAppendFast(sts, [[sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]])
          )
        )
      )
    )
  ];
}

/** Wrap parameter symbol list `ps` into `((p val) ...)` declarations. */
// local
function xaBeWasmDietValParams(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmDietValParams(tail(ps), cons([head(ps), sym("val")], acc));
  }
}

/** Emit `(store val pp off p)` forms for each symbol in `ps`. */
// local
function xaBeWasmDietVecStores(ps: unknown, off: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaBeWasmDietVecStores(tail(ps), al_wrap((off + 8n)), cons([sym("store"), sym("val"), sym("pp"), off, head(ps)], acc));
  }
}

/** Build deduplicated `rt_tvec_set_<tag>_wasm` + `rt_b_<tag>_vec_set` + `rt_fbip_<tag>_vec_set` routines. */
// local
function xaBeWasmDietMkTvecSet(tag: unknown, sub: unknown, errFn: unknown, convTy: unknown, convFn: unknown, stTy: unknown, stride: unknown, stExpr: unknown): unknown {
  const wnm = ("rt_tvec_set_" + (tag + "_wasm"));
  return [
    [
      sym("routine"),
      wnm,
      [
        [sym("v"), sym("val")],
        [sym("idx"), sym("val")],
        [sym("val_v"), sym("val")],
        [sym("uniq"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [
              sym("!="),
              [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n], 248n],
              sub
            ]
          ],
          [sym("tailcall"), errFn, sym("w")]
        ],
        [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7n], 0n], [sym("tailcall"), "rt_prim_oob_val"]],
        [
          sym("let"),
          [
            [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]
          ],
          [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
          [sym("if"), [sym("u>="), sym("i"), sym("n")], [sym("tailcall"), "rt_prim_oob_val"]],
          [
            sym("let*"),
            [
              [sym("cv"), convTy, [sym("call"), convFn, sym("val_v")]],
              [
                sym("c"),
                sym("val"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("uniq"), 0n],
                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                    [sym("!="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("v")], 5n]], 0n]
                  ],
                  sym("v"),
                  [sym("call"), "rt_tvec_copy_wasm", sym("v")]
                ]
              ]
            ],
            [
              sym("storex"),
              stTy,
              [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c")], 5n]],
              sym("i"),
              stride,
              16n,
              stExpr
            ],
            [sym("ret"), sym("c")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      ("rt_b_" + (tag + "_vec_set")),
      [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), wnm, sym("v"), sym("idx"), sym("val_v"), 0n]
    ],
    [
      sym("routine"),
      ("rt_fbip_" + (tag + "_vec_set")),
      [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), wnm, sym("v"), sym("idx"), sym("val_v"), 1n]
    ]
  ];
}

/** Compact Wasm32 fixed-size vec allocators and deduplicated `rt_b_*` / `rt_fbip_*` typed-vector setters under `--wasm-compact`. */
// local
function xaBeWasmDietCompactVecRoutines(): unknown {
  return xaAppendFast(
    [
      xaBeWasmDietMkAllocVecRt(1n, [sym("a")]),
      xaBeWasmDietMkAllocVecRt(2n, [sym("a"), sym("b")]),
      xaBeWasmDietMkAllocVecRt(3n, [sym("a"), sym("b"), sym("c")]),
      xaBeWasmDietMkAllocVecRt(4n, [sym("a"), sym("b"), sym("c"), sym("d")]),
      xaBeWasmDietMkAllocVecRt(5n, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e")]),
      xaBeWasmDietMkAllocVecRt(6n, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f")]),
      xaBeWasmDietMkAllocVecRt(7n, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f"), sym("g")]),
      xaBeWasmDietMkAllocVecRt(8n, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f"), sym("g"), sym("h")]),
      [
        sym("routine"),
        "rt_tvec_copy_wasm",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
          sym("let*"),
          [
            [
              sym("totb"),
              sym("i64"),
              [
                sym("shr"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]], 0n],
                8n
              ]
            ],
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
          ],
          [
            sym("memcpy"),
            [sym("i64->ptr"), sym("p")],
            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5n]],
            sym("totb")
          ],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), sym("p")],
            0n,
            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0n], -5n]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
        ]
      ]
    ],
    xaAppendFast(
      xaBeWasmDietMkTvecSet("f32", 88n, "rt_w1d_err_not_f32v_val", sym("i32"), "rt_w1d_val_to_f32_bits", sym("i32"), 4n, sym("cv")),
      xaAppendFast(
        xaBeWasmDietMkTvecSet("i32", 184n, "rt_w1d_err_not_i32v_val", sym("i64"), "rt_w1d_val_to_i32", sym("i32"), 4n, [sym("trunc"), sym("i32"), sym("cv")]),
        xaBeWasmDietMkTvecSet("u8", 248n, "rt_w1d_err_not_u8v_val", sym("i64"), "rt_w1d_val_to_u8", sym("i8"), 1n, [sym("trunc"), sym("i8"), sym("cv")])
      )
    )
  );
}

/** Compact deduplicated FBIP beam and vector-batch entrypoints (in-place when unique, copy otherwise without pulling `rt_b_*`). */
// local
function xaBeWasmDietCompactFbipBeamRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_fbip_f64_beam_reset",
      [
        [sym("s"), sym("val")],
        [sym("beam_v"), sym("val")],
        [sym("k_v"), sym("val")],
        [sym("a_v"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("=="),
          [sym("call"), "rt_w1d_beam_reset_chk", sym("s"), sym("beam_v"), sym("k_v"), sym("a_v")],
          0n
        ],
        [sym("ret"), [null]]
      ],
      [
        sym("let"),
        [
          [
            sym("c"),
            sym("val"),
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0n],
              sym("s"),
              [sym("call"), "rt_w1d_f64v_copy", sym("s")]
            ]
          ]
        ],
        [
          sym("call-void"),
          "rt_w1d_beam_reset_run",
          [sym("val->i64"), sym("c")],
          [sym("sar"), [sym("val->i64"), sym("beam_v")], 3n],
          [sym("sar"), [sym("val->i64"), sym("k_v")], 3n],
          [sym("sar"), [sym("val->i64"), sym("a_v")], 3n]
        ],
        [sym("ret"), sym("c")]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_f64_beam_merge",
      [
        [sym("s"), sym("val")],
        [sym("ko_v"), sym("val")],
        [sym("ids"), sym("val")],
        [sym("io_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("beam_v"), sym("val")],
        [sym("skip"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("=="),
          [
            sym("call"),
            "rt_w1d_beam_merge_chk",
            sym("s"),
            sym("ko_v"),
            sym("ids"),
            sym("io_v"),
            sym("cnt_v"),
            sym("beam_v"),
            sym("skip")
          ],
          0n
        ],
        [sym("ret"), [null]]
      ],
      [
        sym("let"),
        [
          [
            sym("c"),
            sym("val"),
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0n],
              sym("s"),
              [sym("call"), "rt_w1d_f64v_copy", sym("s")]
            ]
          ]
        ],
        [
          sym("call-void"),
          "rt_w1d_beam_merge_run",
          [sym("val->i64"), sym("c")],
          [sym("sar"), [sym("val->i64"), sym("ko_v")], 3n],
          [sym("val->i64"), sym("ids")],
          [sym("sar"), [sym("val->i64"), sym("io_v")], 3n],
          [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n],
          [sym("sar"), [sym("val->i64"), sym("beam_v")], 3n],
          [sym("val->i64"), sym("skip")]
        ],
        [sym("ret"), sym("c")]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_f64_beam_sort",
      [[sym("s"), sym("val")], [sym("beam_v"), sym("val")], [sym("m_v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), [sym("call"), "rt_w1d_beam_chk", sym("s"), sym("beam_v")], 0n],
        [sym("ret"), [null]]
      ],
      [
        sym("if"),
        [
          sym("or"),
          [sym("!="), [sym("and"), [sym("val->i64"), sym("m_v")], 7n], 0n],
          [sym("<"), [sym("val->i64"), sym("m_v")], 0n]
        ],
        [sym("tailcall"), "rt_prim_oob_val"]
      ],
      [
        sym("let"),
        [
          [
            sym("c"),
            sym("val"),
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0n],
              sym("s"),
              [sym("call"), "rt_w1d_f64v_copy", sym("s")]
            ]
          ]
        ],
        [
          sym("call-void"),
          "rt_w1d_beam_sort_run",
          [sym("val->i64"), sym("c")],
          [sym("sar"), [sym("val->i64"), sym("beam_v")], 3n],
          [sym("sar"), [sym("val->i64"), sym("m_v")], 3n]
        ],
        [sym("ret"), sym("c")]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_f32_beam_step",
      [
        [sym("s"), sym("val")],
        [sym("b_v"), sym("val")],
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("v"), sym("val")],
        [sym("off_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("skip"), sym("val")],
        [sym("sl_v"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("lim"),
            sym("i64"),
            [
              sym("call"),
              "rt_w1d_beam_step_chk",
              sym("s"),
              sym("b_v"),
              sym("q"),
              sym("fl"),
              sym("rs_v"),
              sym("v"),
              sym("off_v"),
              sym("cnt_v"),
              sym("skip"),
              sym("sl_v")
            ]
          ]
        ],
        [sym("if"), [sym("<"), sym("lim"), 0n], [sym("ret"), [null]]],
        [
          sym("let"),
          [
            [
              sym("c"),
              sym("val"),
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0n],
                sym("s"),
                [sym("call"), "rt_w1d_f64v_copy", sym("s")]
              ]
            ]
          ],
          [
            sym("call-void"),
            "rt_w1d_beam_step_run",
            [sym("val->i64"), sym("c")],
            [sym("sar"), [sym("val->i64"), sym("b_v")], 3n],
            [sym("val->i64"), sym("q")],
            [sym("val->i64"), sym("fl")],
            [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
            [sym("val->i64"), sym("v")],
            [sym("sar"), [sym("val->i64"), sym("off_v")], 3n],
            [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n],
            [sym("val->i64"), sym("skip")],
            [sym("sar"), [sym("val->i64"), sym("sl_v")], 3n]
          ],
          [sym("ret"), sym("c")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_f32_beam_search",
      [
        [sym("s"), sym("val")],
        [sym("b_v"), sym("val")],
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("g"), sym("val")],
        [sym("gb_v"), sym("val")],
        [sym("gs_v"), sym("val")],
        [sym("skip"), sym("val")],
        [sym("sl_v"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [
          [
            sym("lim"),
            sym("i64"),
            [
              sym("call"),
              "rt_w1d_beam_search_chk",
              sym("s"),
              sym("b_v"),
              sym("q"),
              sym("fl"),
              sym("rs_v"),
              sym("g"),
              sym("gb_v"),
              sym("gs_v"),
              sym("skip"),
              sym("sl_v")
            ]
          ]
        ],
        [sym("if"), [sym("<"), sym("lim"), 0n], [sym("ret"), [null]]],
        [
          sym("let"),
          [
            [
              sym("c"),
              sym("val"),
              [
                sym("if"),
                [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0n],
                sym("s"),
                [sym("call"), "rt_w1d_f64v_copy", sym("s")]
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("call"),
                "rt_w1d_beam_search_run",
                [sym("val->i64"), sym("c")],
                [sym("sar"), [sym("val->i64"), sym("b_v")], 3n],
                [sym("val->i64"), sym("q")],
                [sym("val->i64"), sym("fl")],
                [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
                [sym("val->i64"), sym("g")],
                [sym("sar"), [sym("val->i64"), sym("gb_v")], 3n],
                [sym("sar"), [sym("val->i64"), sym("gs_v")], 3n],
                [sym("val->i64"), sym("skip")],
                [sym("sar"), [sym("val->i64"), sym("sl_v")], 3n],
                sym("lim")
              ],
              0n
            ],
            [sym("ret"), [null]]
          ],
          [sym("ret"), sym("c")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_f32_vec_dot_batch",
      [
        [sym("q"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("ids"), sym("val")],
        [sym("off_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("out"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("=="),
          [
            sym("call"),
            "rt_w1d_f32_dots_chk",
            sym("q"),
            sym("fl"),
            sym("dim_v"),
            sym("rs_v"),
            sym("cnt_v"),
            sym("out")
          ],
          0n
        ],
        [sym("ret"), [null]]
      ],
      [
        sym("if"),
        [
          sym("=="),
          [
            sym("call"),
            "rt_w1d_f32_dot_ids_chk",
            sym("fl"),
            sym("dim_v"),
            sym("rs_v"),
            sym("ids"),
            sym("off_v"),
            sym("cnt_v")
          ],
          0n
        ],
        [sym("ret"), [null]]
      ],
      [
        sym("let"),
        [
          [
            sym("c"),
            sym("val"),
            [
              sym("if"),
              [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("out")], 0n],
              sym("out"),
              [sym("call"), "rt_w1d_f64v_copy", sym("out")]
            ]
          ]
        ],
        [
          sym("call-void"),
          "rt_w1d_f32_dots",
          [sym("+"), [sym("val->i64"), sym("q")], 11n],
          [sym("+"), [sym("val->i64"), sym("fl")], 11n],
          [sym("sar"), [sym("val->i64"), sym("dim_v")], 3n],
          [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
          [
            sym("+"),
            [sym("+"), [sym("val->i64"), sym("ids")], 11n],
            [sym("shl"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3n], 2n]
          ],
          0n,
          [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3n],
          [sym("+"), [sym("val->i64"), sym("c")], 11n]
        ],
        [sym("ret"), sym("c")]
      ]
    ],
    [
      sym("routine"),
      "rt_fbip_f32_vec_rng_select",
      [
        [sym("g"), sym("val")],
        [sym("ob_v"), sym("val")],
        [sym("mt_v"), sym("val")],
        [sym("s"), sym("val")],
        [sym("b_v"), sym("val")],
        [sym("qadd"), sym("val")],
        [sym("fl"), sym("val")],
        [sym("dim_v"), sym("val")],
        [sym("rs_v"), sym("val")],
        [sym("mc_v"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [
          sym("=="),
          [
            sym("call"),
            "rt_w1d_rng_chk",
            sym("g"),
            sym("ob_v"),
            sym("mt_v"),
            sym("s"),
            sym("b_v"),
            sym("qadd"),
            sym("fl"),
            sym("dim_v"),
            sym("rs_v"),
            sym("mc_v")
          ],
          0n
        ],
        [sym("ret"), [null]]
      ],
      [
        sym("let"),
        [
          [
            sym("c"),
            sym("val"),
            [
              sym("if"),
              [
                sym("and"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 2n],
                [sym("!="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("g")], 5n]], 0n]
              ],
              sym("g"),
              [sym("call"), "rt_tvec_copy_wasm", sym("g")]
            ]
          ]
        ],
        [
          sym("if"),
          [
            sym("=="),
            [
              sym("call"),
              "rt_w1d_rng_run",
              [sym("val->i64"), sym("c")],
              [sym("sar"), [sym("val->i64"), sym("ob_v")], 3n],
              [sym("sar"), [sym("val->i64"), sym("mt_v")], 3n],
              [sym("val->i64"), sym("s")],
              [sym("sar"), [sym("val->i64"), sym("b_v")], 3n],
              [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("val->i64"), sym("qadd")]], 3n],
              [sym("val->i64"), sym("fl")],
              [sym("sar"), [sym("val->i64"), sym("dim_v")], 3n],
              [sym("sar"), [sym("val->i64"), sym("rs_v")], 3n],
              [sym("sar"), [sym("val->i64"), sym("mc_v")], 3n]
            ],
            0n
          ],
          [sym("ret"), [null]]
        ],
        [sym("ret"), sym("c")]
      ]
    ]
  ];
}

/** Assemble all compact Wasm32 runtime overrides for raw-level overlay (pruned by closed-world `caps`). */
// local
function xaBeWasmRtDietOverridesFor(caps: unknown, rtSet: unknown, compactP: unknown): unknown {
  const usesSyms = al_bool((!((caps.get("uses-syms") ?? null) === null)));
  const usesHeap = al_bool((!((caps.get("uses-heap") ?? null) === null)));
  const hasBig = al_bool((!((caps.get("has-big") ?? null) === null)));
  const hasFlt = (
    al_bool((!((caps.get("has-f64") ?? null) === null))) ||
    (
      al_bool((!((caps.get("has-f64v") ?? null) === null))) ||
      (
        al_bool((!((caps.get("has-f32v") ?? null) === null))) ||
        al_bool((!((caps.get("has-f64s") ?? null) === null)))
      )
    )
  );
  const r0 = cons(
    [
      sym("routine"),
      "rt_restore_heap_regs",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [sym("ret")]
    ],
    cons(
      xaBeWasmDietInitTcRoutine(usesSyms, usesHeap),
      xaAppendFast(
        xaBeWasmDietGcHooks(usesSyms, rtSet),
        xaAppendFast(
          xaBeWasmDietHamtRoutines(rtSet),
          xaAppendFast(xaBeWasmDietF32DotRoutines(), xaBeWasmDietSymRoutines(true))
        )
      )
    )
  );
  const r0b = (
    al_truthy(compactP)
      ? xaAppendFast(
        xaBeWasmDietCompactSha256Routine(),
        xaAppendFast(
          xaBeWasmDietCompactHeapRoutines(),
          xaAppendFast(
            xaBeWasmDietCompactVecRoutines(),
            xaAppendFast(xaBeWasmDietCompactFbipBeamRoutines(), r0)
          )
        )
      )
      : r0
  );
  const r1 = (al_truthy(hasFlt) ? r0b : xaAppendFast(xaBeWasmDietNoF64Arith(rtSet), r0b));
  const r2 = cons(
    [
      sym("routine"),
      "rt_f64_parse_fast_raw",
      [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
    ],
    r1
  );
  const r3 = xaAppendFast(
    xaBeWasmDietFmtNumRoutines(hasBig, compactP),
    xaAppendFast(
      xaBeWasmDietStrbufI64Routines(),
      xaAppendFast(
        xaBeWasmDietCrc32cRoutines(),
        xaAppendFast(xaBeWasmDietErrorRoutines(), xaAppendFast(xaBeWasmDietHasNanRoutines(hasFlt), r2))
      )
    )
  );
  return cons(
    xaBeWasmDietPutRoutine(caps, rtSet),
    cons(
      xaBeWasmDietAtRoutine(caps, rtSet),
      cons(
        xaBeWasmDietStrRoutine(caps, rtSet),
        cons(
          xaBeWasmDietFmtInnerRoutine(caps, rtSet),
          cons(xaBeWasmDietErrI64Routine(caps), cons(xaBeWasmDietKeyCmpAtomRoutine(caps), r3))
        )
      )
    )
  );
}

/** True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists. */
// local
function xaBeWasmGenericF64HubP(nm: unknown): unknown {
  return xaBeWasmStrCase(
    nm,
    ("rt_add2"(
      "rt_sub2",
      "rt_mul2",
      "rt_div2",
      "rt_mod2",
      "rt_w1n_add_slow",
      "rt_w1n_sub_slow",
      "rt_w1n_mul_slow",
      "rt_b_f64_add",
      "rt_b_f64_sub",
      "rt_b_f64_mul",
      "rt_b_f64_div",
      "rt_w1n_f64_add_slow",
      "rt_w1n_f64_sub_slow",
      "rt_w1n_f64_mul_slow",
      "rt_w1n_f64_div_slow",
      "rt_w1d_raws_at",
      "rt_w1d_fmt_inner",
      "rt_f64_box",
      "rt_w1d_f64_box",
      "rt_ffi_box_f64",
      "rt_b_f64_vec_ref",
      "rt_b_f32_vec_ref",
      "rt_vec_ref_raw"
    ))(true),
    else_(null)
  );
}

/** True when any non-hub surviving raw routine in `ks` calls `rt_f64_box` or `rt_w1d_f64_box`. */
// local
function xaBeWasmRawHasF64ProdP(ks: unknown, bodyM: unknown, td: unknown, bcloTbl: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else {
    const nm = head(ks);
    const bh = (al_truthy(xaBeWasmGenericF64HubP(nm)) ? null : xaSbGet(nm, bodyM));
    const refs = ((bh === null) ? null : xaAirRtRawScanBody(tail(bh), td, bcloTbl, null));
    if ((al_truthy(xaAirVInListP("rt_f64_box", refs)) ||
      al_truthy(xaAirVInListP("rt_w1d_f64_box", refs)))) {
      return true;
    } else {
      return xaBeWasmRawHasF64ProdP(tail(ks), bodyM, td, bcloTbl);
    }
  }
}

/** True when any routine name in `names` is retained in shaken runtime set `rt-set`. */
// local
function xaBeWasmRtAnyP(names: unknown, rtSet: unknown): unknown {
  if ((names === null)) {
    return null;
  } else if ((!((rtSet.get(head(names)) ?? null) === null))) {
    return true;
  } else {
    return xaBeWasmRtAnyP(tail(names), rtSet);
  }
}

/** Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`. */
// local
function xaBeWasmCapOrRt(m: unknown, k: unknown, prods: unknown, rtSet: unknown): unknown {
  if (((!((m.get(k) ?? null) === null)) || al_truthy(xaBeWasmRtAnyP(prods, rtSet)))) {
    return mapPut(m, k, true);
  } else {
    return m;
  }
}

/**
 * Refine closed-world capability flags from raw shaken `visited` + `body-m` before lowering, ensuring
 * runtime-constructed BigInts, typed vectors, slices, pids, symbols, arenas, heap, and floats are never missed.
 */
// local
function xaBeWasmRefineCapsRaw(caps0: unknown, visited: unknown, bodyM: unknown, td: unknown, bcloTbl: unknown): unknown {
  const c1 = xaBeWasmCapOrRt(caps0, "has-big", [
    "rt_alloc_big",
    "rt_w1n_alloc_big_raw",
    "rt_i64_to_val",
    "rt_u64_to_val",
    "rt_w1d_i64_to_val",
    "rt_big_norm",
    "rt_cstr_to_num"
  ], visited);
  const c2 = xaBeWasmCapOrRt(c1, "has-u8v", [
    "rt_b_u8_vec_make",
    "rt_b_u8_vec_from_list",
    "rt_w1d_u8_vec_make_slow",
    "rt_b_f64_vec_mask_filter",
    "rt_b_i32_vec_mask_range",
    "rt_b_sys_fd_read_bytes",
    "rt_ffi_read_bytes"
  ], visited);
  const c3 = xaBeWasmCapOrRt(c2, "has-i32v", [
    "rt_b_i32_vec_make",
    "rt_b_i32_vec_from_list",
    "rt_w1d_i32_vec_make_slow",
    "rt_b_f64_vec_filter_sel",
    "rt_b_i32_vec_filter_range",
    "rt_b_i32_vec_filter_sel",
    "rt_b_i32_vec_pack_cond",
    "rt_b_i32_vec_add"
  ], visited);
  const c4 = xaBeWasmCapOrRt(c3, "has-i64v", [
    "rt_b_i64_vec_make",
    "rt_b_i64_vec_from_list",
    "rt_w1d_i64_vec_make_slow",
    "rt_b_i32_vec_hist",
    "rt_b_i64_vec_radix_part8",
    "rt_ffi_read_i64_vec"
  ], visited);
  const c5 = xaBeWasmCapOrRt(c4, "has-f32v", [
    "rt_b_f32_vec_make",
    "rt_b_f32_vec_from_list",
    "rt_w1d_f32_vec_make_slow",
    "rt_b_f32_vec_add",
    "rt_b_f32_vec_scale"
  ], visited);
  const c6 = xaBeWasmCapOrRt(c5, "has-f64v", [
    "rt_b_f64_vec_make",
    "rt_b_f64_vec_from_list",
    "rt_w1d_f64_vec_make_slow",
    "rt_b_i64_vec_hash_sum",
    "rt_b_i64_vec_radix_part8",
    "rt_ffi_read_f64_vec",
    "rt_b_fd_mmap_read_f64_vec"
  ], visited);
  const c7 = xaBeWasmCapOrRt(c6, "has-slice", ["rt_b_slice", "rt_w1d_slice_alloc_slow"], visited);
  const c7b = xaBeWasmCapOrRt(c7, "has-pid", ["rt_b_spawn", "rt_b_self", "rt_b_make_pid"], visited);
  const c8 = xaBeWasmCapOrRt(c7b, "uses-syms", [
    "rt_intern_buf",
    "rt_intern_buf_ptr",
    "rt_b_string_to_symbol",
    "rt_str_range_to_sym",
    "rt_init_syms_wasm"
  ], visited);
  const c9 = xaBeWasmCapOrRt(c8, "uses-arena", ["rt_arena_enter", "rt_arena_exit", "rt_arena_exit_mv", "rt_w2p_wasm_arena_unwind"], visited);
  const c10 = xaBeWasmCapOrRt(c9, "uses-heap", [
    "rt_alloc",
    "rt_alloc_slow",
    "rt_str_alloc",
    "rt_old_alloc",
    "rt_gc_run",
    "rt_b_cons",
    "rt_b_vec",
    "rt_b_map_from_pairs",
    "rt_intern_buf_ptr"
  ], visited);
  const c11 = (al_truthy((c10.get("uses-syms") ?? null)) ? mapPut(c10, "uses-heap", true) : c10);
  const hasF64 = (
    (!((c11.get("has-f64") ?? null) === null))
      ? true
      : (
        (!((c11.get("has-f64v") ?? null) === null))
          ? true
          : (
            (!((c11.get("has-f32v") ?? null) === null))
              ? true
              : (
                ((!((visited.get("rt_f64_box") ?? null) === null)) ||
                  (!((visited.get("rt_w1d_f64_box") ?? null) === null)))
                  ? xaBeWasmRawHasF64ProdP(mapKeys(visited), bodyM, td, bcloTbl)
                  : null
              )
          )
      )
  );
  if (al_truthy(hasF64)) {
    return mapPut(c11, "has-f64", true);
  } else {
    return c11;
  }
}

/** Overlay Alien-S routine forms `forms` onto `(list body-m alias-m sigs lbl-m form-m ovr-set)`. */
// local
function xaBeWasmOverlayForms(forms: unknown, st: unknown, markOvr: unknown): unknown {
  if ((forms === null)) {
    return st;
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      const hdr = xaAirRtParseRoutineHdr(f);
      const nm = nth(0n, hdr);
      const ps = nth(1n, hdr);
      const rs = nth(2n, hdr);
      const ats = nth(3n, hdr);
      const bd = nth(4n, hdr);
      const ar = (al_truthy(xaAirRtVariadicRtP(nm)) ? -1n : xaListLen(ps));
      return xaBeWasmOverlayForms(tail(forms), [
        xaSbPut(nm, bd, nth(0n, st)),
        xaAirRtShakeRegAttrAliases(ats, nm, xaSbPut(nm, nm, nth(1n, st))),
        xaSbPut(nm, rs, nth(2n, st)),
        xaAirRtRegEntryAliases(ats, ar, xaSbPut(nm, [nm, null, ar], nth(3n, st))),
        mapPut(nth(4n, st), nm, f),
        (al_truthy(markOvr) ? mapPut(nth(5n, st), nm, true) : nth(5n, st))
      ], markOvr);
    } else {
      return xaBeWasmOverlayForms(tail(forms), st, markOvr);
    }
  }
}

/** Collect exact Wasm32 runtime roots from user AIR operands `ops` (`const-p` true only for `h.const`). */
// local
function xaBeWasmRootOps(ops: unknown, dm: unknown, constP: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    const tg = xaAirVOpTag(op);
    const a1 = xaAirVOpArg1(op);
    const acc1 = ((al_truthy(constP) &&
      al_eq(tg, sym("imm-sym")) &&
      (!(al_equal(stringDowncase(al_str(a1)), "t")))) ? cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", acc)) : ((al_truthy(constP) &&
      al_eq(tg, sym("imm-i")) &&
      numberp(a1) &&
      (!f64p(a1)) &&
      (!al_truthy(xaBeA64FixnumFits(a1)))) ? cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", acc)) : (al_eq(tg, sym("imm-data")) ? (() => {
      const e = ((dm === null) ? null : (dm.get(a1) ?? null));
      const kd = ((e === null) ? "" : nth(0n, e));
      if (al_equal(kd, "symbol")) {
        return cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", acc));
      } else if (al_equal(kd, "bigint")) {
        return cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", acc));
      } else if ((al_equal(kd, "pair") || al_equal(kd, "vec") || al_equal(kd, "map"))) {
        return cons(
          "rt_b_cons",
          cons(
            "rt_b_vec",
            cons(
              "rt_w2p_alloc_vec_nil",
              cons(
                "rt_rem_slot",
                cons("rt_b_map_from_pairs", cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", acc)))
              )
            )
          )
        );
      } else {
        return acc;
      }
    })() : acc)));
    return xaBeWasmRootOps(tail(ops), dm, constP, acc1);
  }
}

/** Collect exact Wasm32 runtime roots from user AIR instructions `i..n-1` onto `acc`. */
// local
function xaBeWasmRootInsts(insts: unknown, i: unknown, n: unknown, dm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const a0 = xaBeWasmRootOps(args, dm, al_equal(op, "h.const"), acc);
    const a1 = ((al_equal(op, "call") || al_equal(op, "call.u") || al_equal(op, "call.rt")) ? (() => {
      const cn = xaAirVCalleeName(args);
      if ((stringp(cn) && al_truthy(stringEqAt(cn, 0n, "rt_")))) {
        return cons(cn, a0);
      } else {
        return a0;
      }
    })() : (al_equal(op, "l.sym.addr") ? (() => {
      const sn = al_str(xaAirVOpArg1(head(args)));
      if (al_truthy(stringEqAt(sn, 0n, "rt_"))) {
        return cons(sn, a0);
      } else {
        return a0;
      }
    })() : (al_equal(op, "l.alloc") ? cons("rt_cons_slow", cons("rt_alloc_slow", cons("rt_alloc", cons("rt_gc_run", a0)))) : (al_equal(op, "l.alloc.fill") ? cons(
      "rt_alloc_slow",
      cons("rt_alloc", cons("rt_gc_run", cons("rt_wasm_alloc_fill", cons("rt_rem_slot", a0))))
    ) : (al_equal(op, "l.store.wb") ? cons("rt_rem_slot", a0) : (al_equal(op, "h.clo.new") ? (
      (xaListLen(args) > 1n)
        ? cons("rt_alloc_clo", cons("rt_alloc_slow", cons("rt_gc_run", cons("rt_err_arity_clo", a0))))
        : cons("rt_err_arity_clo", a0)
    ) : ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call")) ? cons("rt_err_notfn", cons("rt_err_arity_clo", a0)) : ((al_equal(op, "l.sdiv") ||
      al_equal(op, "l.udiv") ||
      al_equal(op, "l.srem") ||
      al_equal(op, "l.urem")) ? cons("rt_div_zero", a0) : ((al_equal(op, "h.arena.enter") || al_equal(op, "h.arena.exit")) ? cons(
      "rt_arena_enter",
      cons(
        "rt_arena_exit",
        cons("rt_arena_exit_mv", cons("rt_arena_unwind_to_depth", cons("rt_w2p_wasm_arena_unwind", a0)))
      )
    ) : (al_equal(op, "l.bswap") ? cons("rt_wasm_bswap64", a0) : (al_equal(op, "l.mulh") ? cons("rt_wasm_mulh", a0) : (al_equal(op, "l.umulh") ? cons("rt_wasm_umulh", a0) : (al_equal(op, "l.sys") ? cons(("rt_wasm_sys_" + al_str(xaAirVOpArg1(head(args)))), a0) : ((al_equal(op, "l.fma") || al_equal(op, "v.fma")) ? cons("rt_fma_soft_f64", cons("rt_fma_soft_f32", a0)) : ((al_equal(op, "l.fmsub") || al_equal(op, "v.fmsub")) ? cons("rt_fmsub_soft_f64", cons("rt_fmsub_soft_f32", a0)) : ((al_equal(op, "l.f16.widen") || al_equal(op, "v.f16.widen")) ? cons("rt_f16_to_f32", a0) : ((al_equal(op, "l.f16.narrow") || al_equal(op, "v.f16.narrow")) ? cons("rt_f32_to_f16", a0) : a0)))))))))))))))));
    return xaBeWasmRootInsts(insts, al_wrap((i + 1n)), n, dm, a1);
  }
}

/** Collect exact Wasm32 runtime roots across blocks `bi..nb-1` of a user function (including `unreachable` -> `rt_err_type`). */
// local
function xaBeWasmRootBlks(blks: unknown, bi: unknown, nb: unknown, dm: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return acc;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const a0 = xaBeWasmRootInsts(insts, 0n, xaAirVNinsts(insts), dm, acc);
    const tm = xaAirBlkTerm(b);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    const a1 = xaBeWasmRootOps(targs, dm, null, a0);
    const rg = (
      ((!(tm === null)) && (!(xaBeWasmRetguard(xaAirTermAttrs(tm)) === null)))
        ? cons("rt_wasm_retguard", cons("rt_err_i64_val", cons("rt_err_type", a1)))
        : a1
    );
    const a2 = ((al_equal(top, "tailcall") || al_equal(top, "tailcall.u") || al_equal(top, "tailcall.rt")) ? (() => {
      const cn = xaAirVCalleeName(targs);
      if ((stringp(cn) && al_truthy(stringEqAt(cn, 0n, "rt_")))) {
        return cons(cn, rg);
      } else {
        return rg;
      }
    })() : (al_equal(top, "tailcall.clo") ? cons("rt_err_notfn", cons("rt_err_arity_clo", rg)) : (al_equal(top, "trap") ? (() => {
      const k = al_str(xaAirVOpArg1(head(targs)));
      return cons(
        (al_equal(k, "user") ? "rt_b_error" : (al_equal(k, "user_str") ? "rt_wasm_error_str" : xaAirRtTrapLabel(k))),
        rg
      );
    })() : (al_equal(top, "unreachable") ? cons("rt_err_type", rg) : rg))));
    return xaBeWasmRootBlks(blks, al_wrap((bi + 1n)), nb, dm, a2);
  }
}

/** Collect exact Wasm32 runtime roots across all user functions `fns`. */
// local
function xaBeWasmRootFns(fns: unknown, dm: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const blks = xaAirFnBlocks(head(fns));
    return xaBeWasmRootFns(tail(fns), dm, xaBeWasmRootBlks(blks, 0n, xaAirVNblks(blks), dm, acc));
  }
}

/**
 * True when `s` is a built-in Wasm32 backend intrinsic or unconditionally emitted Wasm static data cell (safe on the
 * zero-portable fast path without overlaying `xa-be-wasm-rt-diet-overrides-for`).
 */
// local
function xaBeWasmFastBuiltinP(s: unknown): unknown {
  return (
    al_equal(s, "rt_wasm_memory_size") ||
    (
      al_equal(s, "rt_wasm_memory_grow") ||
      (
        al_equal(s, "rt_wasm_host_write") ||
        (
          al_equal(s, "rt_wasm_host_read") ||
          (
            al_equal(s, "rt_wasm_host_exit") ||
            (
              al_equal(s, "rt_wasm_clock_ns") ||
              (
                al_equal(s, "rt_wasm_wall_ns") ||
                (
                  al_equal(s, "rt_wasm_stack_trap") ||
                  (
                    al_equal(s, "rt_wasm_oob_trap") ||
                    (
                      al_equal(s, "rt_wasm_sync_memlim") ||
                      (
                        al_equal(s, "rt_wasm_host_return") ||
                        (
                          al_equal(s, "rt_wasm_reset_state") ||
                          (
                            al_equal(s, "rt_wasm_restore_state") ||
                            (
                              al_equal(s, "rt_wasm_image_end") ||
                              (
                                al_equal(s, "rt_wasm_mmap_base") ||
                                (
                                  al_equal(s, "rt_wasm_mm_brk") ||
                                  (
                                    al_equal(s, "rt_wasm_mm_free") ||
                                    (
                                      al_equal(s, "rt_wasm_ffi_base") ||
                                      (
                                        al_equal(s, "rt_wasm_ffi_extent") ||
                                        (
                                          al_equal(s, "rt_wasm_ffi_free_head") ||
                                          (
                                            al_equal(s, "rt_wasm_ffi_limit") ||
                                            (
                                              al_equal(s, "rt_wasm_msg_oob") ||
                                              (
                                                al_equal(s, "rt_wasm_msg_stk") ||
                                                (
                                                  al_equal(s, "rt_wasm_sp_nl") ||
                                                  (
                                                    al_equal(s, "rt_wasm_tail_argv") ||
                                                    (
                                                      al_equal(s, "rt_wasm_scratch_cells") ||
                                                      (
                                                        al_equal(s, "rt_wasm_static_str_t") ||
                                                        (
                                                          al_equal(s, "rt_wasm_static_sym_t") ||
                                                          (
                                                            al_equal(s, "rt_semi_size") ||
                                                            (
                                                              al_equal(s, "rt_hash_seed") ||
                                                              (
                                                                al_equal(s, "rt_val_empty_str") ||
                                                                (al_equal(s, "rt_str_empty") || (al_equal(s, "rt_val_t") || al_equal(s, "rt_main_stk_limit")))
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  );
}

/** True when every symbol in `ks` is either in `own-alias` or a built-in Wasm32 intrinsic/static data cell. */
// local
function xaBeWasmAllFastOkP(ks: unknown, ownAlias: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else {
    const s = head(ks);
    if ((al_truthy(xaSbHasP(s, ownAlias)) || al_truthy(xaBeWasmFastBuiltinP(s)))) {
      return xaBeWasmAllFastOkP(tail(ks), ownAlias);
    } else {
      return null;
    }
  }
}

/** Filter routine forms in `forms` to those visited in `vis` and matching `want-ovr` membership in `ovr-set`. */
// local
function xaBeWasmPickForms(forms: unknown, vis: unknown, ovrSet: unknown, wantOvr: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && al_equal(xaAirRtKwStr(head(f)), "routine"))) {
      const nm = xaAirRtRoutineName(f);
      const keep = (
        al_bool((!((vis.get(nm) ?? null) === null))) &&
        al_eq(al_bool((!((ovrSet.get(nm) ?? null) === null))), wantOvr)
      );
      return xaBeWasmPickForms(tail(forms), vis, ovrSet, wantOvr, (al_truthy(keep) ? cons(f, acc) : acc));
    } else {
      return xaBeWasmPickForms(tail(forms), vis, ovrSet, wantOvr, acc);
    }
  }
}

/** Collect visited own/override forms from `form-m` in deterministic order `names` (deduplicated via `seen`). */
// local
function xaBeWasmPickOwn(names: unknown, vis: unknown, formM: unknown, seen: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    if ((((vis.get(nm) ?? null) === null) || (!((seen.get(nm) ?? null) === null)))) {
      return xaBeWasmPickOwn(tail(names), vis, formM, seen, acc);
    } else {
      const f = (formM.get(nm) ?? null);
      return xaBeWasmPickOwn(tail(names), vis, formM, mapPut(seen, nm, true), ((f === null) ? acc : cons(f, acc)));
    }
  }
}

/** True when every key in `ks` is mapped to a non-nil value in `m2`. */
// local
function xaBeWasmMapKeysInP(ks: unknown, m2: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (((m2.get(head(ks)) ?? null) === null)) {
    return null;
  } else {
    return xaBeWasmMapKeysInP(tail(ks), m2);
  }
}

/** True when maps `m1` and `m2` contain the exact same key set (used for monotonic fixpoint convergence). */
// local
function xaBeWasmMapEqP(m1: unknown, m2: unknown): unknown {
  return ((al_len(m1) === al_len(m2)) ? xaBeWasmMapKeysInP(mapKeys(m1), m2) : null);
}

/** Compute exact raw-shaking roots for one fixpoint iteration given base `roots`, current `caps`, and previous `vis`. */
// local
function xaBeWasmRtIterRoots(roots: unknown, caps: unknown, vis: unknown): unknown {
  const w0 = (
    al_truthy((caps.get("uses-heap") ?? null))
      ? xaAppendFast(["rt_gc_run", "rt_alloc_slow", "rt_rem_slot", "rt_wasm_alloc_fill"], roots)
      : roots
  );
  const w1 = (
    al_truthy((caps.get("uses-arena") ?? null))
      ? xaAppendFast(["rt_arena_unwind_to_depth", "rt_w2p_wasm_arena_unwind"], w0)
      : w0
  );
  const w2 = (
    al_truthy((caps.get("uses-syms") ?? null))
      ? cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", w1))
      : w1
  );
  const w3 = (
    al_truthy((caps.get("has-big") ?? null))
      ? cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", w2))
      : w2
  );
  const w4 = (
    ((!(vis === null)) && al_truthy((vis.get("rt_call_clo") ?? null)))
      ? cons("rt_err_notfn", w3)
      : w3
  );
  if (((!(vis === null)) && al_truthy((vis.get("rt_call_clo_vec") ?? null)))) {
    return cons("rt_err_notfn", cons("rt_err_not_vec", cons("rt_prim_oob", w4)));
  } else {
    return w4;
  }
}

/** True when S-expr `x` is a kind-64 / code-22 test `(== sub 64)`, `(== kind 64)`, or `(== code 22)`. */
// local
function xaBeWasmEbTestP(x: unknown): unknown {
  return (
    pairp(x) &&
    (
      al_eq(head(x), sym("==")) &&
      (
        pairp(tail(x)) &&
        (
          pairp(tail(tail(x))) &&
          (
            al_bool((tail(tail(tail(x))) === null)) &&
            (
              ((al_eq(nth(1n, x), sym("sub")) || al_eq(nth(1n, x), sym("kind"))) && al_equal(nth(2n, x), 64n)) ||
              (al_eq(nth(1n, x), sym("code")) && al_equal(nth(2n, x), 22n))
            )
          )
        )
      )
    )
  );
}

/**
 * Strip kind-64 / code-22 arms and revert GC bitmasks in one Alien-S expression when `has-ext-bytes` is false.
 * Uses explicit continuation stack so Stage-0 compliance holds (zero non-tail direct self-recursion).
 */
// local
function xaBeWasmStripEbExpr(expr: unknown): unknown {
  return xaBeWasmStripEbStep(expr, null);
}

/** Continuation trampoline for `xa-be-wasm-strip-eb-expr`. */
// local
function xaBeWasmStripEbStep(x: unknown, k: unknown): unknown {
  if (al_equal(x, 38306088n)) {
    return xaBeWasmStripEbCont(38305832n, k);
  } else if (al_equal(x, 577282360n)) {
    return xaBeWasmStripEbCont(577282104n, k);
  } else if (al_equal(x, 577282362n)) {
    return xaBeWasmStripEbCont(577282106n, k);
  } else if ((!pairp(x))) {
    return xaBeWasmStripEbCont(x, k);
  } else if ((al_eq(head(x), sym("if")) &&
    pairp(tail(x)) &&
    al_truthy(xaBeWasmEbTestP(nth(1n, x))) &&
    (tail(tail(tail(x))) === null))) {
    return xaBeWasmStripEbCont([sym("progn")], k);
  } else {
    return xaBeWasmStripEbList(x, null, al_eq(head(x), sym("or")), k);
  }
}

/** Strip elements of list `xs`, dropping `(== sub 64)` from `(or ...)` forms. */
// local
function xaBeWasmStripEbList(xs: unknown, acc: unknown, orP: unknown, k: unknown): unknown {
  if ((xs === null)) {
    return xaBeWasmStripEbCont(reverse(acc), k);
  } else if ((al_truthy(orP) && al_truthy(xaBeWasmEbTestP(head(xs))))) {
    return xaBeWasmStripEbList(tail(xs), acc, orP, k);
  } else {
    return xaBeWasmStripEbStep(head(xs), cons([acc, tail(xs), orP], k));
  }
}

/** Apply one continuation frame of `xa-be-wasm-strip-eb-step`. */
// local
function xaBeWasmStripEbCont(v: unknown, k: unknown): unknown {
  if ((k === null)) {
    return v;
  } else {
    const fr = head(k);
    return xaBeWasmStripEbList(nth(1n, fr), cons(v, nth(0n, fr)), nth(2n, fr), tail(k));
  }
}

/** Collect routine forms matching `nms` from `forms` into a name -> form map for zero-bloat Wasm32 pruning. */
// local
function xaBeWasmEbCollectForms(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    return xaBeWasmEbCollectForms(tail(forms), (
      (pairp(f) &&
        al_equal(xaAirRtKwStr(head(f)), "routine") &&
        pairp(tail(f)) &&
        stringp(nth(1n, f)) &&
        al_truthy(xaBeWasmHasStrP([
          "rt_type_name",
          "rt_w1d_hash_d",
          "rt_wasm_retguard",
          "rt_gc_scan_obj",
          "rt_w1s_gc_scan_major_loop",
          "rt_w1s_gc_scan_minor_loop",
          "rt_w1s_arena_evac_val",
          "rt_w1s_evac_slots",
          "rt_w1s_remset_ptr_obj_p",
          "rt_w1s_gc_scan_obj_2gen",
          "rt_w1s_gc_scan_obj_minor"
        ], nth(1n, f))))
        ? mapPut(acc, nth(1n, f), f)
        : acc
    ));
  }
}

/** Produce stripped Wasm32 overrides for shared routines containing kind-64 / code-22 arms when `has-ext-bytes` is nil. */
// local
function xaBeWasmEbZeroBloatOverrides(caps: unknown, ebFmap: unknown, stBase: unknown): unknown {
  if (al_truthy((caps.get("has-ext-bytes") ?? null))) {
    return null;
  } else {
    return xaBeWasmEbZbLoop([
      "rt_type_name",
      "rt_w1d_hash_d",
      "rt_wasm_retguard",
      "rt_gc_scan_obj",
      "rt_w1s_gc_scan_major_loop",
      "rt_w1s_gc_scan_minor_loop",
      "rt_w1s_arena_evac_val",
      "rt_w1s_evac_slots",
      "rt_w1s_remset_ptr_obj_p",
      "rt_w1s_gc_scan_obj_2gen",
      "rt_w1s_gc_scan_obj_minor"
    ], ebFmap, nth(4n, stBase), null);
  }
}

/** Lookup and strip each named routine in `nms` from `ovrmap` (preferred) or `base-fmap`, prepending to `acc`. */
// local
function xaBeWasmEbZbLoop(nms: unknown, baseFmap: unknown, ovrmap: unknown, acc: unknown): unknown {
  if ((nms === null)) {
    return acc;
  } else {
    const nm = head(nms);
    const f0 = (ovrmap.get(nm) ?? null);
    const f = ((f0 === null) ? (baseFmap.get(nm) ?? null) : f0);
    return xaBeWasmEbZbLoop(tail(nms), baseFmap, ovrmap, ((f === null) ? acc : cons(xaBeWasmStripEbExpr(f), acc)));
  }
}

/** Run monotonic capability-refinement and raw runtime shaking to a genuine fixpoint (fails closed if `rem` exhausts). */
// local
function xaBeWasmRtFixpoint(rem: unknown, caps: unknown, vis: unknown, st0: unknown, rtFullSet: unknown, ownBase: unknown, baseRoots: unknown, td: unknown, bcloTbl: unknown, compactP: unknown, ebFmap: unknown): unknown {
  const ovrs0 = xaAppendFast(
    ownBase,
    xaAppendFast(xaBeWasmRtOverrideRoutines(), xaBeWasmRtDietOverridesFor(caps, rtFullSet, compactP))
  );
  const stPre = xaBeWasmOverlayForms(ovrs0, st0, true);
  const zb = xaBeWasmEbZeroBloatOverrides(caps, ebFmap, stPre);
  const st = ((zb === null) ? stPre : xaBeWasmOverlayForms(zb, stPre, true));
  const w = xaBeWasmRtIterRoots(baseRoots, caps, vis);
  const visNext = xaAirRtRawWorklistIndexed(w, new Map(), nth(1n, st), nth(0n, st), td, bcloTbl, null);
  const capsNext = xaBeWasmRefineCapsRaw(caps, visNext, nth(0n, st), td, bcloTbl);
  if (((!(vis === null)) &&
    al_truthy(xaBeWasmMapEqP(caps, capsNext)) &&
    al_truthy(xaBeWasmMapEqP(vis, visNext)))) {
    return [capsNext, visNext, st];
  } else if ((rem <= 1n)) {
    throw new Error("xa-be-wasm: runtime capability/shaking fixpoint did not converge");
  } else {
    return xaBeWasmRtFixpoint(al_wrap((rem - 1n)), capsNext, visNext, st0, rtFullSet, ownBase, baseRoots, td, bcloTbl, compactP, ebFmap);
  }
}

/** True when string `s` appears in string list `xs` (Stage-0 tail-recursive). */
// local
function xaBeWasmHasStrP(xs: unknown, s: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), s)) {
    return true;
  } else {
    return xaBeWasmHasStrP(tail(xs), s);
  }
}

/**
 * Build Wasm32 runtime functions and data in a single pre-lowering pass with a zero-portable fast path.
 * Returns `(list rfns own-fns rt-dm rt-lbl-map rt-mod-data caps bclo-refs1)`.
 */
export function xaBeWasmBuildRt(td: unknown, lmod: unknown, cmod: unknown, dm: unknown, bcloFlbls: unknown, bcloRefs0: unknown, exps: unknown, exts: unknown, caps0: unknown): unknown {
  const bcloTbl = xaAirRtBcloTable();
  const r0 = xaBeWasmRootFns(xaAirModFuncs(lmod), dm, xaAppendFast(bcloFlbls, ["rt_init_main_tc", "rt_wasm_ffi_alloc", "rt_wasm_ffi_free"]));
  const r1 = (pairp(bcloFlbls) ? cons("rt_err_arity_clo", r0) : r0);
  const r2 = (
    pairp(exps)
      ? xaAppendFast(
        [
          "rt_ffi_i64_to_val",
          "rt_ffi_u64_to_val",
          "rt_ffi_bool_to_val",
          "rt_ffi_box_f64",
          "rt_ffi_cstr_to_val",
          "rt_ffi_val_to_i64",
          "rt_ffi_val_to_u64",
          "rt_ffi_val_to_i32",
          "rt_ffi_val_to_u32",
          "rt_ffi_val_to_bool",
          "rt_ffi_val_to_f64",
          "rt_ffi_val_to_f32",
          "rt_ffi_cleanup_unwind"
        ],
        r1
      )
      : r1
  );
  const r3a = (
    (pairp(exts) || al_truthy((caps0.get("uses-ffi-cleanup") ?? null)))
      ? cons("rt_ffi_cleanup_unwind", r2)
      : r2
  );
  const r3 = (
    (al_truthy(xaBeWasmHasStrP(r0, "rt_ffi_handle_take")) ||
      al_truthy(xaBeWasmHasStrP(r0, "rt_ffi_handle_new")))
      ? cons("rt_ffi_handle_poison_busy", r3a)
      : r3a
  );
  const r4 = (
    al_truthy((caps0.get("uses-arena") ?? null))
      ? xaAppendFast(
        [
          "rt_arena_unwind_to_depth",
          "rt_w2p_wasm_arena_unwind",
          "rt_arena_enter",
          "rt_arena_exit",
          "rt_arena_exit_mv"
        ],
        r3
      )
      : r3
  );
  const r5 = (
    al_truthy((caps0.get("uses-syms") ?? null))
      ? cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", r4))
      : r4
  );
  const r6 = (
    al_truthy((caps0.get("has-big") ?? null))
      ? cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", r5))
      : r5
  );
  const ownBase = xaAppendFast(
    xaBeWasmRtSysRoutines(),
    xaAppendFast(xaBeWasmRtHelperRoutines(), xaBeWasmRtFfiRoutines())
  );
  const fastTry = (
    al_bool(((caps0.get("uses-heap") ?? null) === null)) &&
    (
      al_bool(((caps0.get("uses-syms") ?? null) === null)) &&
      (
        al_bool(((caps0.get("uses-arena") ?? null) === null)) &&
        (
          al_bool(((caps0.get("uses-ffi-cleanup") ?? null) === null)) &&
          (al_bool((exps === null)) && (al_bool((exts === null)) && al_bool((bcloFlbls === null))))
        )
      )
    )
  );
  const fastForms = (
    al_truthy(fastTry)
      ? cons(
        xaBeWasmDietInitTcRoutine(null, null),
        cons(
          [
            sym("routine"),
            "rt_restore_heap_regs",
            null,
            sym("->"),
            null,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
          ],
          cons(
            [
              sym("routine"),
              "rt_sb_stack_err",
              null,
              sym("->"),
              null,
              [sym("attrs"), sym("noguard"), sym("noreturn")],
              [sym("call-void"), "rt_wasm_stack_trap"],
              [sym("ret")]
            ],
            ownBase
          )
        )
      )
      : null
  );
  const fst = (
    al_truthy(fastTry)
      ? xaBeWasmOverlayForms(fastForms, [new Map(), new Map(), xaBeWasmIntrinsicSigs(xaAirRtDefaultSigs()), new Map(), new Map(), new Map()], true)
      : null
  );
  const fvis = (
    al_truthy(fastTry)
      ? xaAirRtRawWorklistIndexed(r6, new Map(), nth(1n, fst), nth(0n, fst), td, bcloTbl, null)
      : null
  );
  if ((al_truthy(fastTry) && al_truthy(xaBeWasmAllFastOkP(mapKeys(fvis), nth(1n, fst))))) {
    const ofrms = xaBeWasmPickOwn(mapKeys(nth(5n, fst)), fvis, nth(4n, fst), new Map(), null);
    const ofns = xaAirRtLowerRoutines(ofrms, td, nth(2n, fst));
    return [null, ofns, new Map(), new Map(), null, caps0, bcloRefs0];
  } else {
    return xaBeWasmBuildRtGeneral(td, cmod, r6, ownBase, bcloRefs0, bcloTbl, caps0);
  }
}

/** General single-pass Wasm32 runtime builder when at least one portable runtime routine is reachable. */
// local
function xaBeWasmBuildRtGeneral(td: unknown, cmod: unknown, roots: unknown, ownBase: unknown, bcloRefs0: unknown, bcloTbl: unknown, caps0: unknown): unknown {
  const wo = nth(8n, td);
  const compactP = (al_bool((!(wo === null))) && al_bool((!((wo.get("compact") ?? null) === null))));
  const forms = xaAirRtFullMergedFormsFor(td);
  const maps = xaAirRtRawBuildMapsAndLbls(
    forms,
    new Map(),
    new Map(),
    xaBeWasmIntrinsicSigs(xaAirRtDefaultSigs()),
    null,
    new Map()
  );
  const st0 = [nth(0n, maps), nth(1n, maps), nth(2n, maps), nth(4n, maps), new Map(), new Map()];
  const rtFullSet = nth(0n, maps);
  const sysRoots = [
    "rt_sb_stack_err",
    "rt_wasm_sys_mmap",
    "rt_wasm_sys_munmap",
    "rt_wasm_sys_write",
    "rt_wasm_sys_read",
    "rt_wasm_sys_exit_group",
    "rt_wasm_sys_exit",
    "rt_wasm_sys_clock_gettime",
    "rt_wasm_bswap64",
    "rt_wasm_umulh",
    "rt_wasm_mulh"
  ];
  const baseRoots = xaAppendFast(sysRoots, roots);
  const ebFmap = xaBeWasmEbCollectForms(forms, new Map());
  const fp = xaBeWasmRtFixpoint(16n, caps0, null, st0, rtFullSet, ownBase, baseRoots, td, bcloTbl, compactP, ebFmap);
  const caps = nth(0n, fp);
  const vis = nth(1n, fp);
  const st = nth(2n, fp);
  const dr = xaAirRtSplitModItems(forms, null, null);
  const rtModData = xaAirRtRawLiveData(head(dr), vis, null);
  const rfnsRaw = xaBeWasmPickForms(tail(dr), vis, nth(5n, st), null, null);
  const ownRaw = xaBeWasmPickOwn(mapKeys(nth(5n, st)), vis, nth(4n, st), new Map(), null);
  const rfns = xaAirRtLowerRoutines(rfnsRaw, td, nth(2n, st));
  const ownFns = xaAirRtLowerRoutines(ownRaw, td, nth(2n, st));
  const rtMod = xaAirMkMod("xa_rt_full", rtModData, xaAppendFast(rfns, ownFns), ["privileged"]);
  const bcloRefs1 = xaAirM4bMergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod));
  const rtDm = xaAirBuildDataMapLoop(rtModData, new Map());
  const rtLblMap = xaAirRtAddTrampLbls(nth(3n, st));
  return [rfns, ownFns, rtDm, rtLblMap, rtModData, caps, bcloRefs1];
}

/** Return the first missing runtime dependency name for stub `nm` in `mc`, or nil when all required helpers exist. */
export function xaBeWasmStubMissingDep(nm: unknown, mc: unknown): unknown {
  return xaBeWasmStrCase(
    nm,
    "rt_gc_entry"(((xaBeWasmFnInfo("rt_gc_run", mc) === null) ? "rt_gc_run" : null)),
    "rt_call_clo"(((xaBeWasmFnInfo("rt_err_notfn", mc) === null) ? "rt_err_notfn" : null)),
    "rt_call_clo_vec"(((xaBeWasmFnInfo("rt_err_notfn", mc) === null) ? "rt_err_notfn" : ((xaBeWasmFnInfo("rt_err_not_vec", mc) === null) ? "rt_err_not_vec" : ((xaBeWasmFnInfo("rt_prim_oob", mc) === null) ? "rt_prim_oob" : null)))),
    "__wasm_alloc_hdr"(((xaBeWasmFnInfo("rt_alloc_slow", mc) === null) ? "rt_alloc_slow" : null)),
    ("__wasm_sdiv"("__wasm_udiv", "__wasm_srem", "__wasm_urem"))(((xaBeWasmFnInfo("rt_div_zero", mc) === null) ? "rt_div_zero" : null)),
    else_(null)
  );
}

/** Fail closed at build time if any reachable stub in `live-seen` is missing a required runtime dependency. */
export function xaBeWasmVerifyLiveStubs(specs: unknown, liveSeen: unknown, mc: unknown): unknown {
  if ((specs === null)) {
    return true;
  } else {
    const nm = nth(0n, head(specs));
    const idx = xaBeWasmFidx(nm, mc);
    const dep = (((liveSeen.get(idx) ?? null) === null) ? null : xaBeWasmStubMissingDep(nm, mc));
    if ((!(dep === null))) {
      throw new Error(("xa-be-wasm: reachable stub " + nm + " missing required runtime helper " + dep));
    } else {
      return xaBeWasmVerifyLiveStubs(tail(specs), liveSeen, mc);
    }
  }
}

/** True when runtime builtin `nm` always returns a tagged string (tag 2). */
// local
function xaBeWasmStrRtP(nm: unknown): unknown {
  return xaBeWasmStrCase(
    nm,
    ("rt_b_str"(
      "rt_str_append2",
      "rt_b_string_append",
      "rt_b_string_join",
      "rt_b_substring",
      "rt_b_string_downcase",
      "rt_b_symbol_to_string",
      "rt_b_number_to_string",
      "rt_b_format_sexp",
      "rt_b_f64_to_str",
      "rt_b_slice_to_string",
      "rt_b_strbuf_to_str",
      "rt_b_bytes_concat",
      "rt_b_read_file",
      "rt_b_mmap_file",
      "rt_wasm_print_str_fd"
    ))(true),
    else_(null)
  );
}

/** True when `fn` mentions any `rt_b_print`, `rt_b_print_err`, `rt_b_str`, or single-arg `trap user`. */
// local
function xaBeWasmFnHasPsP(blks: unknown, bi: unknown, nb: unknown): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const tm = xaAirBlkTerm(b);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    const tn = (al_equal(top, "tailcall.rt") ? xaAirVCalleeName(targs) : null);
    const isUerr = (
      al_equal(top, "trap") &&
      (al_bool((xaListLen(targs) === 2n)) && al_equal(al_str(xaAirVOpArg1(head(targs))), "user"))
    );
    if ((al_equal(tn, "rt_b_print") ||
      al_equal(tn, "rt_b_print_err") ||
      al_equal(tn, "rt_b_str") ||
      al_truthy(isUerr) ||
      al_truthy(xaBeWasmInstsHasPsP(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)))))) {
      return true;
    } else {
      return xaBeWasmFnHasPsP(blks, al_wrap((bi + 1n)), nb);
    }
  }
}

/** Helper for `xa-be-wasm-fn-has-ps-p` over block instructions `i..n-1`. */
// local
function xaBeWasmInstsHasPsP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const cn = (al_equal(al_str(xaAirInstOp(ins)), "call.rt") ? xaAirVCalleeName(xaAirInstArgs(ins)) : null);
    if ((al_equal(cn, "rt_b_print") || al_equal(cn, "rt_b_print_err") || al_equal(cn, "rt_b_str"))) {
      return true;
    } else {
      return xaBeWasmInstsHasPsP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Collect direct string-typed and fixnum-typed SSA defs across instructions `i..n-1` into `(cons sm fm)`. */
// local
function xaBeWasmSfInsts(insts: unknown, i: unknown, n: unknown, dm: unknown, sm: unknown, fm: unknown): unknown {
  if ((i >= n)) {
    return cons(sm, fm);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    if (((ds === null) || pairp(tail(ds)))) {
      return xaBeWasmSfInsts(insts, al_wrap((i + 1n)), n, dm, sm, fm);
    } else {
      const dn = xaAirVDstName(head(ds));
      const op = al_str(xaAirInstOp(ins));
      const args = xaAirInstArgs(ins);
      const fk = xaAirH2lExtractFactKind(xaAirInstFacts(ins));
      const isS = (
        al_equal(fk, "string")
          ? true
          : al_or(
            (
              al_equal(op, "h.const")
                ? (
                  pairp(args)
                    ? (
                      al_eq(xaAirVOpTag(head(args)), sym("imm-str"))
                        ? true
                        : (
                          al_eq(xaAirVOpTag(head(args)), sym("imm-data"))
                            ? (() => {
                              const e = ((dm === null) ? null : (dm.get(xaAirVOpArg1(head(args))) ?? null));
                              return (pairp(e) && al_equal(nth(0n, e), "string"));
                            })()
                            : null
                        )
                    )
                    : null
                )
                : null
            ),
            () => (
              (al_equal(op, "l.tag") &&
                pairp(tail(args)) &&
                al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
                al_equal(xaAirVOpArg1(nth(1n, args)), 2n))
                ? true
                : (al_equal(op, "call.rt") ? xaBeWasmStrRtP(xaAirVCalleeName(args)) : null)
            )
          )
      );
      const isF = (
        al_equal(fk, "fix")
          ? true
          : (
            al_equal(op, "l.fix.word")
              ? true
              : (
                al_equal(op, "h.const")
                  ? (
                    pairp(args)
                      ? (
                        al_eq(xaAirVOpTag(head(args)), sym("imm-i"))
                          ? (
                            numberp(xaAirVOpArg1(head(args)))
                              ? ((!f64p(xaAirVOpArg1(head(args)))) ? xaBeA64FixnumFits(xaAirVOpArg1(head(args))) : null)
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
          )
      );
      return xaBeWasmSfInsts(insts, al_wrap((i + 1n)), n, dm, (al_truthy(isS) ? mapPut(sm, dn, true) : sm), (al_truthy(isF) ? mapPut(fm, dn, true) : fm));
    }
  }
}

/** Collect `(blk-ref name args)` nodes from an operand worklist `stk` onto `acc` (100% tail-recursive). */
// local
function xaBeWasmCollectBrefs(stk: unknown, acc: unknown): unknown {
  if ((!pairp(stk))) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((!pairp(x))) {
      return xaBeWasmCollectBrefs(rem, acc);
    } else if (al_eq(head(x), sym("blk-ref"))) {
      return xaBeWasmCollectBrefs(rem, cons(x, acc));
    } else if (al_eq(head(x), sym("var"))) {
      return xaBeWasmCollectBrefs(rem, acc);
    } else if (symbolp(head(x))) {
      return xaBeWasmCollectBrefs(cons(tail(x), rem), acc);
    } else {
      return xaBeWasmCollectBrefs(cons(head(x), cons(tail(x), rem)), acc);
    }
  }
}

/** Collect `(blk-ref ...)` nodes from block instructions `i..n-1` (covers `h.catch.enter` handler edges). */
// local
function xaBeWasmInstBrefs(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    return xaBeWasmInstBrefs(insts, al_wrap((i + 1n)), n, xaBeWasmCollectBrefs(xaAirInstArgs(ins), acc));
  }
}

/** Collect direct `(sm fm)` facts and per-block outgoing `(blk-ref ...)` edges (instructions + terminators). */
// local
function xaBeWasmSfBlks(blks: unknown, bi: unknown, nb: unknown, dm: unknown, sm: unknown, fm: unknown, bmap: unknown, rawEdges: unknown): unknown {
  if ((bi >= nb)) {
    return [sm, fm, bmap, rawEdges];
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    const insts = xaAirBlkInsts(b);
    const ni = xaAirVNinsts(insts);
    const sf = xaBeWasmSfInsts(insts, 0n, ni, dm, sm, fm);
    const tm = xaAirBlkTerm(b);
    const eb0 = xaBeWasmInstBrefs(insts, 0n, ni, null);
    const ebs = ((tm === null) ? eb0 : xaBeWasmCollectBrefs(xaAirTermArgs(tm), eb0));
    return xaBeWasmSfBlks(blks, al_wrap((bi + 1n)), nb, dm, head(sf), tail(sf), mapPut(bmap, bn, b), mapPut(rawEdges, bn, ebs));
  }
}

/** Prepend target block names of block-refs `brs` onto worklist `wl`. */
// local
function xaBeWasmPushBrefTgts(brs: unknown, wl: unknown): unknown {
  if ((brs === null)) {
    return wl;
  } else {
    return xaBeWasmPushBrefTgts(tail(brs), cons(nth(1n, head(brs)), wl));
  }
}

/** Compute the exact set of block names reachable from entry worklist `wl` over `raw-edges`. */
// local
function xaBeWasmCfgReach(wl: unknown, reach: unknown, rawEdges: unknown): unknown {
  if ((wl === null)) {
    return reach;
  } else if ((!((reach.get(head(wl)) ?? null) === null))) {
    return xaBeWasmCfgReach(tail(wl), reach, rawEdges);
  } else {
    const bn = head(wl);
    return xaBeWasmCfgReach(xaBeWasmPushBrefTgts((rawEdges.get(bn) ?? null), tail(wl)), mapPut(reach, bn, true), rawEdges);
  }
}

/** Record reachable outgoing edges `brs` from `src-bn` into `(list in-cnt rpreds rincs)` (counting multiplicity). */
// local
function xaBeWasmAddReachEdges(brs: unknown, srcBn: unknown, inCnt: unknown, rpreds: unknown, rincs: unknown): unknown {
  if ((brs === null)) {
    return [inCnt, rpreds, rincs];
  } else {
    const br = head(brs);
    const tn = nth(1n, br);
    const as = nth(2n, br);
    const c = (inCnt.get(tn) ?? null);
    return xaBeWasmAddReachEdges(tail(brs), srcBn, mapPut(inCnt, tn, ((c === null) ? 1n : al_wrap((c + 1n)))), mapPut(rpreds, tn, cons(srcBn, (rpreds.get(tn) ?? null))), ((as === null) ? rincs : mapPut(rincs, tn, cons(cons(srcBn, as), (rincs.get(tn) ?? null)))));
  }
}

/** Build `(list in-cnt rpreds rincs)` restricted to edges leaving reachable blocks in `reach`. */
// local
function xaBeWasmBuildReachCfg(blks: unknown, bi: unknown, nb: unknown, reach: unknown, rawEdges: unknown, inCnt: unknown, rpreds: unknown, rincs: unknown): unknown {
  if ((bi >= nb)) {
    return [inCnt, rpreds, rincs];
  } else {
    const bn = xaAirBlkName(xaAirVBlkAt(blks, bi));
    if (((reach.get(bn) ?? null) === null)) {
      return xaBeWasmBuildReachCfg(blks, al_wrap((bi + 1n)), nb, reach, rawEdges, inCnt, rpreds, rincs);
    } else {
      const st = xaBeWasmAddReachEdges((rawEdges.get(bn) ?? null), bn, inCnt, rpreds, rincs);
      return xaBeWasmBuildReachCfg(blks, al_wrap((bi + 1n)), nb, reach, rawEdges, nth(0n, st), nth(1n, st), nth(2n, st));
    }
  }
}

/** Scan block instructions for `(l.eq (l.and (l.val.bits v) 7) 2)` tag-2 guard on `cond-nm`; return `v` or nil. */
// local
function xaBeWasmBlkTag2Var(insts: unknown, i: unknown, n: unknown, condNm: unknown, bm: unknown, am: unknown, em: unknown): unknown {
  if ((i >= n)) {
    return (em.get(condNm) ?? null);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const dn = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const bm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.val.bits") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")))
        ? mapPut(bm, dn, xaAirVOpArg1(head(args)))
        : bm
    );
    const am1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.and") &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, args)), 7n) &&
        al_truthy((bm1.get(xaAirVOpArg1(head(args))) ?? null)))
        ? mapPut(am, dn, (bm1.get(xaAirVOpArg1(head(args))) ?? null))
        : am
    );
    const em1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.eq") &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, args)), 2n) &&
        al_truthy((am1.get(xaAirVOpArg1(head(args))) ?? null)))
        ? mapPut(em, dn, (am1.get(xaAirVOpArg1(head(args))) ?? null))
        : em
    );
    return xaBeWasmBlkTag2Var(insts, al_wrap((i + 1n)), n, condNm, bm1, am1, em1);
  }
}

/**
 * Attach tag-2 guard var `gv` strictly to single-predecessor true-branch targets (`in-cnt[tn] == 1`, `tn != entry`,
 * `tn != g`, `tn != fn-blk`), never to the guard block `g` itself or any block before it.
 */
// local
function xaBeWasmSeedGuards(blks: unknown, bi: unknown, nb: unknown, entry: unknown, reach: unknown, inCnt: unknown, sg: unknown): unknown {
  if ((bi >= nb)) {
    return sg;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    if (((reach.get(bn) ?? null) === null)) {
      return xaBeWasmSeedGuards(blks, al_wrap((bi + 1n)), nb, entry, reach, inCnt, sg);
    } else {
      const tm = xaAirBlkTerm(b);
      const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
      const targs = ((tm === null) ? null : xaAirTermArgs(tm));
      const sg1 = (
        (al_equal(top, "br") &&
          (xaListLen(targs) >= 3n) &&
          al_eq(xaAirVOpTag(head(targs)), sym("var")) &&
          al_eq(head(nth(1n, targs)), sym("blk-ref")) &&
          al_eq(head(nth(2n, targs)), sym("blk-ref")))
          ? (() => {
            const tn = nth(1n, nth(1n, targs));
            const fn = nth(1n, nth(2n, targs));
            const ic = (() => {
              const v = (inCnt.get(tn) ?? null);
              if ((v === null)) {
                return 0n;
              } else {
                return v;
              }
            })();
            if (((!(al_equal(tn, entry))) && (!(al_equal(tn, bn))) && (!(al_equal(tn, fn))) && (ic === 1n))) {
              const gv = xaBeWasmBlkTag2Var(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)), xaAirVOpArg1(head(targs)), new Map(), new Map(), new Map());
              if ((gv === null)) {
                return sg;
              } else {
                return mapPut(sg, tn, gv);
              }
            } else {
              return sg;
            }
          })()
          : sg
      );
      return xaBeWasmSeedGuards(blks, al_wrap((bi + 1n)), nb, entry, reach, inCnt, sg1);
    }
  }
}

/** Intersect key sets of map `m1` (keys `ks`) and map `m2` into `acc`. */
// local
function xaBeWasmMapInter(ks: unknown, m2: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    return xaBeWasmMapInter(tail(ks), m2, (((m2.get(k) ?? null) === null) ? acc : mapPut(acc, k, true)));
  }
}

/** Intersect predecessor guard maps across `preds` in `eff` (missing entry = `'top`). */
// local
function xaBeWasmPredInter(preds: unknown, eff: unknown, acc: unknown): unknown {
  if ((preds === null)) {
    return acc;
  } else {
    const pv = (eff.get(head(preds)) ?? null);
    if ((pv === null)) {
      return xaBeWasmPredInter(tail(preds), eff, acc);
    } else if (al_eq(acc, sym("top"))) {
      return xaBeWasmPredInter(tail(preds), eff, pv);
    } else {
      return xaBeWasmPredInter(tail(preds), eff, xaBeWasmMapInter(mapKeys(acc), pv, new Map()));
    }
  }
}

/** One forward must-analysis pass computing per-block guard-proven string vars `eff` (intersection of preds union seed). */
// local
function xaBeWasmEffPass(blks: unknown, bi: unknown, nb: unknown, entry: unknown, reach: unknown, rpreds: unknown, sg: unknown, eff: unknown, changed: unknown): unknown {
  if ((bi >= nb)) {
    return cons(eff, changed);
  } else {
    const bn = xaAirBlkName(xaAirVBlkAt(blks, bi));
    if ((al_equal(bn, entry) || ((reach.get(bn) ?? null) === null))) {
      return xaBeWasmEffPass(blks, al_wrap((bi + 1n)), nb, entry, reach, rpreds, sg, eff, changed);
    } else {
      const inter = xaBeWasmPredInter((rpreds.get(bn) ?? null), eff, sym("top"));
      if (al_eq(inter, sym("top"))) {
        return xaBeWasmEffPass(blks, al_wrap((bi + 1n)), nb, entry, reach, rpreds, sg, eff, changed);
      } else {
        const gv = (sg.get(bn) ?? null);
        const nxt = ((gv === null) ? inter : mapPut(inter, gv, true));
        const old = (eff.get(bn) ?? null);
        const diff = (al_bool((old === null)) || al_bool((!(al_truthy(xaBeWasmMapEqP(old, nxt))))));
        return xaBeWasmEffPass(blks, al_wrap((bi + 1n)), nb, entry, reach, rpreds, sg, (al_truthy(diff) ? mapPut(eff, bn, nxt) : eff), (al_truthy(changed) ? changed : diff));
      }
    }
  }
}

/** Iterate forward must-analysis to fixed point, returning `eff` mapping each reachable block to its guarded string vars. */
// local
function xaBeWasmEffLoop(blks: unknown, nb: unknown, entry: unknown, reach: unknown, rpreds: unknown, sg: unknown, eff: unknown): unknown {
  const pr = xaBeWasmEffPass(blks, 0n, nb, entry, reach, rpreds, sg, eff, null);
  if (al_truthy(tail(pr))) {
    return xaBeWasmEffLoop(blks, nb, entry, reach, rpreds, sg, head(pr));
  } else {
    return head(pr);
  }
}

/** Compute flow-sensitive per-block guarded string-var maps `eff` (empty map when no tag-2 guards exist). */
// local
function xaBeWasmComputeEff(blks: unknown, nb: unknown, entry: unknown, reach: unknown, rpreds: unknown, sg: unknown): unknown {
  if ((al_len(sg) === 0n)) {
    return new Map();
  } else {
    return xaBeWasmEffLoop(blks, nb, entry, reach, rpreds, sg, mapPut(new Map(), entry, new Map()));
  }
}

/** Look up guard-proven string map for block `bn` (nil when absent or unreachable). */
// local
function xaBeWasmBlkGm(bn: unknown, eff: unknown): unknown {
  const v = (eff.get(bn) ?? null);
  if (mapp(v)) {
    return v;
  } else {
    return null;
  }
}

/** True when SSA var `v` is proven a string either unconditionally (`sm`) or on entry to the current block (`gm`). */
// local
function xaBeWasmIsStrVarP(v: unknown, sm: unknown, gm: unknown): unknown {
  return (
    al_bool((!((sm.get(v) ?? null) === null))) ||
    (al_bool((!(gm === null))) && al_bool((!((gm.get(v) ?? null) === null))))
  );
}

/** True when every reachable incoming `(pred . args)` edge in `iedges` passes a string-proven var at index `k`. */
// local
function xaBeWasmAllIncStrP(iedges: unknown, k: unknown, sm: unknown, eff: unknown): unknown {
  if ((iedges === null)) {
    return true;
  } else if (al_truthy((() => {
    const ie = head(iedges);
    const op = nth(k, tail(ie));
    return (
      pairp(op)
        ? (
          al_eq(xaAirVOpTag(op), sym("var"))
            ? xaBeWasmIsStrVarP(xaAirVOpArg1(op), sm, xaBeWasmBlkGm(head(ie), eff))
            : null
        )
        : null
    );
  })())) {
    return xaBeWasmAllIncStrP(tail(iedges), k, sm, eff);
  } else {
    return null;
  }
}

/** Check block parameters `ps` from index `k` against reachable incoming `iedges` and add all-string params to `sm`. */
// local
function xaBeWasmBparamLoop(ps: unknown, k: unknown, iedges: unknown, sm: unknown, eff: unknown): unknown {
  if ((ps === null)) {
    return sm;
  } else {
    const pn = xaAirVParamName(head(ps));
    return xaBeWasmBparamLoop(tail(ps), al_wrap((k + 1n)), iedges, (
      (((sm.get(pn) ?? null) === null) && al_truthy(xaBeWasmAllIncStrP(iedges, k, sm, eff)))
        ? mapPut(sm, pn, true)
        : sm
    ), eff);
  }
}

/** One pass marking block parameters of reachable non-entry, non-handler blocks whose every incoming edge carries a proven string. */
// local
function xaBeWasmBparamPass(blks: unknown, bi: unknown, nb: unknown, reach: unknown, inCnt: unknown, rincs: unknown, eff: unknown, sm: unknown): unknown {
  if ((bi >= nb)) {
    return sm;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    const ps = xaAirBlkParams(b);
    const ic = (inCnt.get(bn) ?? null);
    const iedges = (
      ((bi === 0n) ||
        (ps === null) ||
        ((reach.get(bn) ?? null) === null) ||
        (ic === null) ||
        al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler")))
        ? null
        : (() => {
          const es = (rincs.get(bn) ?? null);
          if (((!(es === null)) && (xaListLen(es) === ic))) {
            return es;
          } else {
            return null;
          }
        })()
    );
    return xaBeWasmBparamPass(blks, al_wrap((bi + 1n)), nb, reach, inCnt, rincs, eff, ((iedges === null) ? sm : xaBeWasmBparamLoop(ps, 0n, iedges, sm, eff)));
  }
}

/** Propagate string-proven block parameters across reachable blocks to fixed point. */
// local
function xaBeWasmBparamStrs(blks: unknown, nb: unknown, reach: unknown, inCnt: unknown, rincs: unknown, eff: unknown, sm: unknown): unknown {
  const sm1 = xaBeWasmBparamPass(blks, 0n, nb, reach, inCnt, rincs, eff, sm);
  if ((al_len(sm1) > al_len(sm))) {
    return xaBeWasmBparamStrs(blks, nb, reach, inCnt, rincs, eff, sm1);
  } else {
    return sm1;
  }
}

/** True when every operand in `ops` is a var proven string in `(sm, gm)`. */
// local
function xaBeWasmAllStrOpsP(ops: unknown, sm: unknown, gm: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("var")) &&
    al_truthy(xaBeWasmIsStrVarP(xaAirVOpArg1(head(ops)), sm, gm)))) {
    return xaBeWasmAllStrOpsP(tail(ops), sm, gm);
  } else {
    return null;
  }
}

/** Emit prefix `rt_wasm_print_str_sp` calls for `ops[0..len-2]` onto reversed `acc`, returning `(cons last-op acc)`. */
// local
function xaBeWasmEmitPrintSpPfx(fd: unknown, ops: unknown, src: unknown, attrs: unknown, acc: unknown): unknown {
  if ((tail(ops) === null)) {
    return cons(head(ops), acc);
  } else {
    return xaBeWasmEmitPrintSpPfx(fd, tail(ops), src, attrs, cons(
      xaAirMkInst(
        null,
        "call.rt",
        [[sym("imm-sym"), "rt_wasm_print_str_sp"], [sym("imm-i"), fd], head(ops)],
        null,
        src,
        attrs
      ),
      acc
    ));
  }
}

/**
 * Detect a tag-0 fixnum guard `((l.and (l.val.bits x) 7) == 0)` or `(!= 0)` in block `insts` for `cond-nm`.
 * Returns `(cons var eq-p)` (`eq-p` true when `cond-nm` true implies fixnum, false when `cond-nm` false implies fixnum).
 */
// local
function xaBeWasmBlkTag0Var(insts: unknown, i: unknown, n: unknown, condNm: unknown, bm: unknown, am: unknown, em: unknown): unknown {
  if ((i >= n)) {
    return (em.get(condNm) ?? null);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const dn = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const bm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.val.bits") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")))
        ? mapPut(bm, dn, xaAirVOpArg1(head(args)))
        : bm
    );
    const am1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.and") &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, args)), 7n) &&
        al_truthy((bm1.get(xaAirVOpArg1(head(args))) ?? null)))
        ? mapPut(am, dn, (bm1.get(xaAirVOpArg1(head(args))) ?? null))
        : am
    );
    const em1 = (
      (al_truthy(dn) &&
        (al_equal(op, "l.eq") || al_equal(op, "l.ne")) &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, args)), 0n) &&
        al_truthy((am1.get(xaAirVOpArg1(head(args))) ?? null)))
        ? mapPut(em, dn, cons((am1.get(xaAirVOpArg1(head(args))) ?? null), al_equal(op, "l.eq")))
        : em
    );
    return xaBeWasmBlkTag0Var(insts, al_wrap((i + 1n)), n, condNm, bm1, am1, em1);
  }
}

/** Attach tag-0 fixnum guard vars strictly to single-predecessor guarded targets (`in-cnt[t] == 1`). */
// local
function xaBeWasmSeedFixGuards(blks: unknown, bi: unknown, nb: unknown, entry: unknown, reach: unknown, inCnt: unknown, fg: unknown): unknown {
  if ((bi >= nb)) {
    return fg;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    if (((reach.get(bn) ?? null) === null)) {
      return xaBeWasmSeedFixGuards(blks, al_wrap((bi + 1n)), nb, entry, reach, inCnt, fg);
    } else {
      const tm = xaAirBlkTerm(b);
      const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
      const targs = ((tm === null) ? null : xaAirTermArgs(tm));
      const fg1 = (
        (al_equal(top, "br") &&
          (xaListLen(targs) >= 3n) &&
          al_eq(xaAirVOpTag(head(targs)), sym("var")) &&
          al_eq(head(nth(1n, targs)), sym("blk-ref")) &&
          al_eq(head(nth(2n, targs)), sym("blk-ref")))
          ? (() => {
            const gv = xaBeWasmBlkTag0Var(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)), xaAirVOpArg1(head(targs)), new Map(), new Map(), new Map());
            if ((gv === null)) {
              return fg;
            } else {
              const tgt = nth(1n, (al_truthy(tail(gv)) ? nth(1n, targs) : nth(2n, targs)));
              const oth = nth(1n, (al_truthy(tail(gv)) ? nth(2n, targs) : nth(1n, targs)));
              const ic = (() => {
                const v = (inCnt.get(tgt) ?? null);
                if ((v === null)) {
                  return 0n;
                } else {
                  return v;
                }
              })();
              if (((!(al_equal(tgt, entry))) && (!(al_equal(tgt, bn))) && (!(al_equal(tgt, oth))) && (ic === 1n))) {
                return mapPut(fg, tgt, head(gv));
              } else {
                return fg;
              }
            }
          })()
          : fg
      );
      return xaBeWasmSeedFixGuards(blks, al_wrap((bi + 1n)), nb, entry, reach, inCnt, fg1);
    }
  }
}

/** Rewrite string-proven `rt_b_print`/`rt_b_print_err` and string/fixnum `rt_b_str` calls in block instructions `i..n-1`. */
// local
function xaBeWasmSpecInsts(insts: unknown, i: unknown, n: unknown, sm: unknown, gm: unknown, fm: unknown, fgm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const nm = (al_equal(op, "call.rt") ? xaAirVCalleeName(args) : null);
    const cargs = ((nm === null) ? null : tail(args));
    const src = xaAirInstSrc(ins);
    const at = xaAirInstAttrs(ins);
    if ((al_equal(nm, "rt_b_str") &&
      (xaListLen(cargs) === 1n) &&
      al_truthy(xaBeWasmAllStrOpsP(cargs, sm, gm)))) {
      return xaBeWasmSpecInsts(insts, al_wrap((i + 1n)), n, sm, gm, fm, fgm, cons(xaAirMkInst(xaAirInstDsts(ins), "h.refine", cargs, xaAirInstFacts(ins), src, at), acc));
    } else if ((al_equal(nm, "rt_b_str") &&
      (xaListLen(cargs) === 1n) &&
      al_eq(xaAirVOpTag(head(cargs)), sym("var")) &&
      (al_truthy((fm.get(xaAirVOpArg1(head(cargs))) ?? null)) ||
        ((!(fgm === null)) && al_truthy((fgm.get(xaAirVOpArg1(head(cargs))) ?? null)))))) {
      return xaBeWasmSpecInsts(insts, al_wrap((i + 1n)), n, sm, gm, fm, fgm, cons(
        xaAirMkInst(
          xaAirInstDsts(ins),
          "call.rt",
          cons([sym("imm-sym"), "rt_b_number_to_string"], cargs),
          xaAirInstFacts(ins),
          src,
          at
        ),
        acc
      ));
    } else if (((al_equal(nm, "rt_b_print") || al_equal(nm, "rt_b_print_err")) &&
      al_truthy(xaBeWasmAllStrOpsP(cargs, sm, gm)))) {
      const fd = (al_equal(nm, "rt_b_print") ? 1n : 2n);
      if ((cargs === null)) {
        return xaBeWasmSpecInsts(insts, al_wrap((i + 1n)), n, sm, gm, fm, fgm, cons(
          xaAirMkInst(
            xaAirInstDsts(ins),
            "call.rt",
            [[sym("imm-sym"), "rt_wasm_print_nl_fd"], [sym("imm-i"), fd]],
            xaAirInstFacts(ins),
            src,
            at
          ),
          acc
        ));
      } else {
        const pr = xaBeWasmEmitPrintSpPfx(fd, cargs, src, at, acc);
        return xaBeWasmSpecInsts(insts, al_wrap((i + 1n)), n, sm, gm, fm, fgm, cons(
          xaAirMkInst(
            xaAirInstDsts(ins),
            "call.rt",
            [[sym("imm-sym"), "rt_wasm_print_str_fd"], [sym("imm-i"), fd], head(pr)],
            xaAirInstFacts(ins),
            src,
            at
          ),
          tail(pr)
        ));
      }
    } else {
      return xaBeWasmSpecInsts(insts, al_wrap((i + 1n)), n, sm, gm, fm, fgm, cons(ins, acc));
    }
  }
}

/** Rewrite all blocks of one function for flow-sensitive string-print and string/fixnum-`str` specialization. */
// local
function xaBeWasmSpecBlks(blks: unknown, bi: unknown, nb: unknown, reach: unknown, eff: unknown, feff: unknown, sm: unknown, fm: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    const gm = (((reach.get(bn) ?? null) === null) ? null : xaBeWasmBlkGm(bn, eff));
    const fgm = (((reach.get(bn) ?? null) === null) ? null : xaBeWasmBlkGm(bn, feff));
    const insts = xaAirBlkInsts(b);
    const irev = xaBeWasmSpecInsts(insts, 0n, xaAirVNinsts(insts), sm, gm, fm, fgm, null);
    const tm = xaAirBlkTerm(b);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    const tnm = (al_equal(top, "tailcall.rt") ? xaAirVCalleeName(targs) : null);
    const tcargs = ((tnm === null) ? null : tail(targs));
    const tat = ((tm === null) ? null : xaAirTermAttrs(tm));
    const tsrc = ((tm === null) ? null : xaAirTermSrc(tm));
    const pair = ((al_equal(top, "trap") &&
      (xaListLen(targs) === 2n) &&
      al_equal(al_str(xaAirVOpArg1(head(targs))), "user") &&
      al_truthy(xaBeWasmAllStrOpsP(tail(targs), sm, gm))) ? cons(irev, xaAirMkTerm("trap", [[sym("imm-sym"), "user_str"], nth(1n, targs)], tsrc, tat)) : ((al_equal(tnm, "rt_b_str") &&
      (xaListLen(tcargs) === 1n) &&
      al_eq(xaAirVOpTag(head(tcargs)), sym("var")) &&
      (al_truthy((fm.get(xaAirVOpArg1(head(tcargs))) ?? null)) ||
        ((!(fgm === null)) && al_truthy((fgm.get(xaAirVOpArg1(head(tcargs))) ?? null))))) ? cons(
      irev,
      xaAirMkTerm("tailcall.rt", cons([sym("imm-sym"), "rt_b_number_to_string"], tcargs), tsrc, tat)
    ) : (((al_equal(tnm, "rt_b_print") || al_equal(tnm, "rt_b_print_err")) &&
      al_truthy(xaBeWasmAllStrOpsP(tcargs, sm, gm))) ? (() => {
      const fd = (al_equal(tnm, "rt_b_print") ? 1n : 2n);
      if ((tcargs === null)) {
        return cons(
          irev,
          xaAirMkTerm("tailcall.rt", [[sym("imm-sym"), "rt_wasm_print_nl_fd"], [sym("imm-i"), fd]], tsrc, tat)
        );
      } else {
        const pr = xaBeWasmEmitPrintSpPfx(fd, tcargs, tsrc, null, irev);
        return cons(
          tail(pr),
          xaAirMkTerm(
            "tailcall.rt",
            [[sym("imm-sym"), "rt_wasm_print_str_fd"], [sym("imm-i"), fd], head(pr)],
            tsrc,
            tat
          )
        );
      }
    })() : cons(irev, tm))));
    return xaBeWasmSpecBlks(blks, al_wrap((bi + 1n)), nb, reach, eff, feff, sm, fm, cons(
      xaAirMkBlk(
        xaAirBlkId(b),
        bn,
        xaAirBlkParams(b),
        xaAirListToVec(reverse(head(pair))),
        tail(pair),
        xaAirBlkAttrs(b)
      ),
      acc
    ));
  }
}

/** Seed `sm` and `fm` from proven closed-world parameter facts (`(kind string)` and `"fix"`) on `ps`. */
// local
function xaBeWasmSfSeedParams(ps: unknown, sm: unknown, fm: unknown): unknown {
  if ((ps === null)) {
    return cons(sm, fm);
  } else {
    const p = head(ps);
    const pn = xaAirVParamName(p);
    const fs = xaAirVParamFacts(p);
    const kf = xaAirVGetFact(fs, "kind");
    const isS = (pairp(kf) && al_equal(al_str(tail(kf)), "string"));
    const isF = xaAirVHasFactP(fs, "fix");
    return xaBeWasmSfSeedParams(tail(ps), (al_truthy(isS) ? mapPut(sm, pn, true) : sm), (al_truthy(isF) ? mapPut(fm, pn, true) : fm));
  }
}

/** Apply flow-sensitive string-print and string/fixnum-`str` specialization across function list `fns`. */
// local
function xaBeWasmSpecPrintFns(fns: unknown, dm: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const blks = xaAirFnBlocks(fn);
    const nb = xaAirVNblks(blks);
    return xaBeWasmSpecPrintFns(tail(fns), dm, cons(
      (
        ((nb <= 0n) || (!(al_truthy(xaBeWasmFnHasPsP(blks, 0n, nb)))))
          ? fn
          : (() => {
            const entry = xaAirBlkName(xaAirVBlkAt(blks, 0n));
            const p0 = xaBeWasmSfSeedParams(xaAirFnParams(fn), new Map(), new Map());
            const p1 = xaBeWasmSfSeedParams(xaAirBlkParams(xaAirVBlkAt(blks, 0n)), head(p0), tail(p0));
            const st = xaBeWasmSfBlks(blks, 0n, nb, dm, head(p1), tail(p1), new Map(), new Map());
            const reach = xaBeWasmCfgReach([entry], new Map(), nth(3n, st));
            const rcfg = xaBeWasmBuildReachCfg(blks, 0n, nb, reach, nth(3n, st), new Map(), new Map(), new Map());
            const sg = xaBeWasmSeedGuards(blks, 0n, nb, entry, reach, nth(0n, rcfg), new Map());
            const eff = xaBeWasmComputeEff(blks, nb, entry, reach, nth(1n, rcfg), sg);
            const fg = xaBeWasmSeedFixGuards(blks, 0n, nb, entry, reach, nth(0n, rcfg), new Map());
            const feff = xaBeWasmComputeEff(blks, nb, entry, reach, nth(1n, rcfg), fg);
            const sm = xaBeWasmBparamStrs(blks, nb, reach, nth(0n, rcfg), nth(2n, rcfg), eff, nth(0n, st));
            return xaAirMkFn(
              xaAirFnName(fn),
              xaAirFnParams(fn),
              xaAirFnRets(fn),
              xaAirFnEffects(fn),
              xaAirFnCaps(fn),
              xaBeWasmSpecBlks(blks, 0n, nb, reach, eff, feff, sm, nth(1n, st), null),
              xaAirFnValtbl(fn),
              xaAirFnValord(fn),
              xaAirFnBlkidx(fn),
              xaAirFnAttrs(fn)
            );
          })()
      ),
      acc
    ));
  }
}

/** Specialize statically-proven all-string `rt_b_print`/`rt_b_print_err` and fixnum `rt_b_str` calls in user `lmod`. */
export function xaBeWasmSpecPrintMod(lmod: unknown, dm: unknown): unknown {
  return xaAirMkMod(
    xaAirModName(lmod),
    xaAirModData(lmod),
    xaBeWasmSpecPrintFns(xaAirModFuncs(lmod), dm, null),
    xaAirModAttrs(lmod)
  );
}

/** True when `fn` mentions any `rt_b_f64` direct call or tail call. */
// local
function xaBeWasmFnHasF64P(blks: unknown, bi: unknown, nb: unknown): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const tm = xaAirBlkTerm(b);
    const tn = (
      ((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "tailcall.rt"))
        ? xaAirVCalleeName(xaAirTermArgs(tm))
        : null
    );
    if ((al_equal(tn, "rt_b_f64") ||
      al_truthy(xaBeWasmInstsHasF64P(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)))))) {
      return true;
    } else {
      return xaBeWasmFnHasF64P(blks, al_wrap((bi + 1n)), nb);
    }
  }
}

/** Helper for `xa-be-wasm-fn-has-f64-p` over block instructions `i..n-1`. */
// local
function xaBeWasmInstsHasF64P(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const cn = (al_equal(al_str(xaAirInstOp(ins)), "call.rt") ? xaAirVCalleeName(xaAirInstArgs(ins)) : null);
    if (al_equal(cn, "rt_b_f64")) {
      return true;
    } else {
      return xaBeWasmInstsHasF64P(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** True when a normalized or raw type descriptor denotes a non-string numeric type (`i64`/`int`/`f64`/`num`). */
// local
function xaBeWasmNumTyP(t0: unknown): unknown {
  if (al_equal(t0, 1n)) {
    return true;
  } else if (stringp(t0)) {
    return xaStrIn(stringDowncase(t0), "i64", "int", "integer", "f64", "float", "num", "fix", "fixnum");
  } else if ((symbolp(t0) && (!(t0 === null)))) {
    return xaStrIn(stringDowncase(al_str(t0)), "i64", "int", "integer", "f64", "float", "num", "fix", "fixnum");
  } else {
    return null;
  }
}

/** Collect AIR parameter names declared as `(vec T)` with numeric `T` under `--strict-types`. */
// local
function xaBeWasmNumVecParamsLoop(aps: unknown, rts: unknown, acc: unknown): unknown {
  if (((aps === null) || (rts === null))) {
    return acc;
  } else {
    const ap = xaAirVParamName(head(aps));
    const rt = head(rts);
    const isNv = (
      pairp(rt)
        ? (
          pairp(tail(rt))
            ? (
              (tail(tail(rt)) === null)
                ? (
                  symbolp(head(rt))
                    ? (al_equal(stringDowncase(al_str(head(rt))), "vec") ? xaBeWasmNumTyP(nth(1n, rt)) : null)
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    return xaBeWasmNumVecParamsLoop(tail(aps), tail(rts), (al_truthy(isNv) ? mapPut(acc, ap, true) : acc));
  }
}

/** Return map of parameter names in `fn` statically declared `(vec <num>)` under `--strict-types`. */
// local
function xaBeWasmNumVecParams(fn: unknown, cmod: unknown): unknown {
  const tt = ((cmod === null) ? null : xaCmodTyptbl(cmod));
  const st0 = ((tt === null) ? null : head(tail(tt)));
  const grec = (
    ((!(st0 === null)) && al_truthy(xaCmodStrictTypesP(cmod)))
      ? xaSbGetVal((" ?gfn:" + stringDowncase(xaAirFnName(fn))), st0)
      : null
  );
  if ((pairp(grec) && pairp(head(grec)))) {
    return xaBeWasmNumVecParamsLoop(xaAirFnParams(fn), head(grec), new Map());
  } else {
    return new Map();
  }
}

/** Look up ADT variant field-type list for tagged fixnum `tag-w` (`tagk = tag-w >> 3`) in `st0`, else nil. */
// local
function xaBeWasmAdtFtypes(tagW: unknown, st0: unknown): unknown {
  if (((st0 === null) || (!((tagW & 7n) === 0n)))) {
    return null;
  } else {
    const tagk = (tagW >> 3n);
    const dstr = xaSbGetVal(("datatag:" + al_str(tagk)), st0);
    if ((dstr === null)) {
      return null;
    } else {
      const dhit = xaSbGetVal(("data:" + al_sub(dstr, 7n, al_len(dstr))), st0);
      if ((dhit === null)) {
        return null;
      } else {
        const idx = al_wrap((tagk - head(dhit)));
        const vmeta = nth(1n, dhit);
        if (((idx >= 0n) && (idx < xaListLen(vmeta)))) {
          return nth(3n, nth(idx, vmeta));
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Collect `(val -> src-vec)` map for `l.load (imm-type "val") src 11` (plain-vec slot 0) and `l.load (imm-type "val") src 3`
 * (record slot 0; excludes `(len v)` which is `l.load (imm-type "i64") src 3`), plus `(val -> imm-i)` map.
 */
// local
function xaBeWasmCollectTagLoadsInsts(insts: unknown, i: unknown, n: unknown, lm: unknown, km: unknown): unknown {
  if ((i >= n)) {
    return cons(lm, km);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    if (((ds === null) || pairp(tail(ds)))) {
      return xaBeWasmCollectTagLoadsInsts(insts, al_wrap((i + 1n)), n, lm, km);
    } else {
      const dn = xaAirVDstName(head(ds));
      const op = al_str(xaAirInstOp(ins));
      const args = xaAirInstArgs(ins);
      const lm1 = (
        (al_equal(op, "l.load") &&
          (xaListLen(args) >= 3n) &&
          al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-type")) &&
          al_equal(xaAirVOpArg1(nth(0n, args)), "val") &&
          al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
          al_eq(xaAirVOpTag(nth(2n, args)), sym("imm-i")) &&
          al_truthy((() => {
            const off = xaAirVOpArg1(nth(2n, args));
            return (al_equal(off, 11n) || al_equal(off, 3n));
          })()))
          ? mapPut(lm, dn, xaAirVOpArg1(nth(1n, args)))
          : lm
      );
      const km1 = (
        (al_equal(op, "h.const") &&
          pairp(args) &&
          al_eq(xaAirVOpTag(head(args)), sym("imm-i")) &&
          numberp(xaAirVOpArg1(head(args))) &&
          (!f64p(xaAirVOpArg1(head(args)))))
          ? mapPut(km, dn, xaAirVOpArg1(head(args)))
          : km
      );
      return xaBeWasmCollectTagLoadsInsts(insts, al_wrap((i + 1n)), n, lm1, km1);
    }
  }
}

/** Collect slot-0 load map `lm` and integer constant map `km` across all reachable blocks. */
// local
function xaBeWasmCollectTagLoadsBlks(blks: unknown, bi: unknown, nb: unknown, reach: unknown, lm: unknown, km: unknown): unknown {
  if ((bi >= nb)) {
    return cons(lm, km);
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const pr = (
      ((reach.get(xaAirBlkName(b)) ?? null) === null)
        ? cons(lm, km)
        : xaBeWasmCollectTagLoadsInsts(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)), lm, km)
    );
    return xaBeWasmCollectTagLoadsBlks(blks, al_wrap((bi + 1n)), nb, reach, head(pr), tail(pr));
  }
}

/** Return common source var `src` if every incoming edge in `iedges` passes a slot-0 load of `src` at index `k`, else nil. */
// local
function xaBeWasmCommonTagSrc(iedges: unknown, k: unknown, lm: unknown, acc: unknown): unknown {
  if ((iedges === null)) {
    return acc;
  } else {
    const op = nth(k, tail(head(iedges)));
    const src = ((pairp(op) && al_eq(xaAirVOpTag(op), sym("var"))) ? (lm.get(xaAirVOpArg1(op)) ?? null) : null);
    if ((src === null)) {
      return null;
    } else if ((acc === null)) {
      return xaBeWasmCommonTagSrc(tail(iedges), k, lm, src);
    } else if (al_equal(acc, src)) {
      return xaBeWasmCommonTagSrc(tail(iedges), k, lm, acc);
    } else {
      return null;
    }
  }
}

/** Extend slot-0 load map `lm` with block parameters of non-handler blocks whose every incoming edge carries a slot-0 load of the same var. */
// local
function xaBeWasmBparamTagLoads(blks: unknown, bi: unknown, nb: unknown, reach: unknown, inCnt: unknown, rincs: unknown, lm: unknown): unknown {
  if ((bi >= nb)) {
    return lm;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    const ps = xaAirBlkParams(b);
    const ic = (inCnt.get(bn) ?? null);
    const iedges = (
      ((bi === 0n) ||
        (ps === null) ||
        ((reach.get(bn) ?? null) === null) ||
        (ic === null) ||
        al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler")))
        ? null
        : (() => {
          const es = (rincs.get(bn) ?? null);
          if (((!(es === null)) && (xaListLen(es) === ic))) {
            return es;
          } else {
            return null;
          }
        })()
    );
    const lm1 = (
      ((!(iedges === null)) && (tail(ps) === null))
        ? (() => {
          const src = xaBeWasmCommonTagSrc(iedges, 0n, lm, null);
          if ((src === null)) {
            return lm;
          } else {
            return mapPut(lm, xaAirVParamName(head(ps)), src);
          }
        })()
        : lm
    );
    return xaBeWasmBparamTagLoads(blks, al_wrap((bi + 1n)), nb, reach, inCnt, rincs, lm1);
  }
}

/**
 * Scan block instructions for tag-0 fixnum guard (`(l.eq (l.and (l.val.bits v) 7) 0)`) or ADT variant tag check
 * (`(l.eq (l.val.bits tag_v) tag-w)` where `tag_v` is a slot-0 load of `sv` in `lm`), returning `(cons 'fix v)` or
 * `(cons 'adt (cons sv ftypes))` or nil.
 */
// local
function xaBeWasmBlkNumGuard(insts: unknown, i: unknown, n: unknown, condNm: unknown, st0: unknown, lm: unknown, bm: unknown, am: unknown, em: unknown): unknown {
  if ((i >= n)) {
    return (em.get(condNm) ?? null);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    const dn = ((pairp(ds) && (tail(ds) === null)) ? xaAirVDstName(head(ds)) : null);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const bm1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.val.bits") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")))
        ? mapPut(bm, dn, xaAirVOpArg1(head(args)))
        : bm
    );
    const am1 = (
      (al_truthy(dn) &&
        al_equal(op, "l.and") &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
        al_equal(xaAirVOpArg1(nth(1n, args)), 7n) &&
        al_truthy((bm1.get(xaAirVOpArg1(head(args))) ?? null)))
        ? mapPut(am, dn, (bm1.get(xaAirVOpArg1(head(args))) ?? null))
        : am
    );
    const em1 = ((al_truthy(dn) &&
      al_equal(op, "l.eq") &&
      pairp(tail(args)) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(nth(1n, args)), 0n) &&
      al_truthy((am1.get(xaAirVOpArg1(head(args))) ?? null))) ? mapPut(em, dn, cons(sym("fix"), (am1.get(xaAirVOpArg1(head(args))) ?? null))) : ((al_truthy(dn) &&
      (!(st0 === null)) &&
      al_equal(op, "l.eq") &&
      pairp(tail(args)) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
      al_truthy((() => {
        const bv = (bm1.get(xaAirVOpArg1(head(args))) ?? null);
        return (al_bool((!(bv === null))) && al_bool((!((lm.get(bv) ?? null) === null))));
      })())) ? (() => {
      const bv = (bm1.get(xaAirVOpArg1(head(args))) ?? null);
      const sv = (lm.get(bv) ?? null);
      const fts = xaBeWasmAdtFtypes(xaAirVOpArg1(nth(1n, args)), st0);
      if ((fts === null)) {
        return em;
      } else {
        return mapPut(em, dn, cons(sym("adt"), cons(sv, fts)));
      }
    })() : em));
    return xaBeWasmBlkNumGuard(insts, al_wrap((i + 1n)), n, condNm, st0, lm, bm1, am1, em1);
  }
}

/** Scan block instructions for a `call.rt rt_b_fx_eq/lt/gt/le/ge` whose argument `v` is proven fixnum on normal return. */
// local
function xaBeWasmBlkFxcallVar(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const cn = (al_equal(op, "call.rt") ? xaAirVCalleeName(args) : null);
    if (((!(cn === null)) &&
      al_truthy(xaStrIn(cn, "rt_b_fx_eq", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge")) &&
      (xaListLen(args) >= 2n) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("var")))) {
      return xaAirVOpArg1(nth(1n, args));
    } else {
      return xaBeWasmBlkFxcallVar(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Seed single-predecessor successor `sn` with fixnum var `fxv` if not entry/self and not already guarded. */
// local
function xaBeWasmSeedSuccFx(fg: unknown, sn: unknown, entry: unknown, bn: unknown, inCnt: unknown, fxv: unknown): unknown {
  if (((fxv === null) ||
    al_equal(sn, entry) ||
    al_equal(sn, bn) ||
    (!((fg.get(sn) ?? null) === null)))) {
    return fg;
  } else {
    const ic = (() => {
      const v = (inCnt.get(sn) ?? null);
      if ((v === null)) {
        return 0n;
      } else {
        return v;
      }
    })();
    if ((ic === 1n)) {
      return mapPut(fg, sn, fxv);
    } else {
      return fg;
    }
  }
}

/**
 * Seed single-predecessor true-branch targets with tag-0 fixnum guards (`fg`) and ADT variant guards (`ag`),
 * plus single-predecessor successors of blocks calling trapping `rt_b_fx_*` comparisons (never the block entry itself).
 */
// local
function xaBeWasmSeedNumGuards(blks: unknown, bi: unknown, nb: unknown, entry: unknown, reach: unknown, inCnt: unknown, st0: unknown, lm: unknown, fg: unknown, ag: unknown): unknown {
  if ((bi >= nb)) {
    return cons(fg, ag);
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    if (((reach.get(bn) ?? null) === null)) {
      return xaBeWasmSeedNumGuards(blks, al_wrap((bi + 1n)), nb, entry, reach, inCnt, st0, lm, fg, ag);
    } else {
      const insts = xaAirBlkInsts(b);
      const ni = xaAirVNinsts(insts);
      const fxv = xaBeWasmBlkFxcallVar(insts, 0n, ni);
      const tm = xaAirBlkTerm(b);
      const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
      const targs = ((tm === null) ? null : xaAirTermArgs(tm));
      const res = ((al_equal(top, "br") &&
        (xaListLen(targs) >= 3n) &&
        al_eq(xaAirVOpTag(head(targs)), sym("var")) &&
        al_eq(head(nth(1n, targs)), sym("blk-ref")) &&
        al_eq(head(nth(2n, targs)), sym("blk-ref"))) ? (() => {
        const tn = nth(1n, nth(1n, targs));
        const fn = nth(1n, nth(2n, targs));
        const ic = (() => {
          const v = (inCnt.get(tn) ?? null);
          if ((v === null)) {
            return 0n;
          } else {
            return v;
          }
        })();
        const pr0 = (
          ((!(al_equal(tn, entry))) && (!(al_equal(tn, bn))) && (!(al_equal(tn, fn))) && (ic === 1n))
            ? (() => {
              const g = xaBeWasmBlkNumGuard(insts, 0n, ni, xaAirVOpArg1(head(targs)), st0, lm, new Map(), new Map(), new Map());
              if ((g === null)) {
                return cons(fg, ag);
              } else if (al_eq(head(g), sym("fix"))) {
                return cons(mapPut(fg, tn, tail(g)), ag);
              } else {
                return cons(fg, mapPut(ag, tn, tail(g)));
              }
            })()
            : cons(fg, ag)
        );
        const fg1 = xaBeWasmSeedSuccFx(head(pr0), tn, entry, bn, inCnt, fxv);
        const fg2 = xaBeWasmSeedSuccFx(fg1, fn, entry, bn, inCnt, fxv);
        return cons(fg2, tail(pr0));
      })() : ((al_equal(top, "jmp") && pairp(targs) && al_eq(head(head(targs)), sym("blk-ref"))) ? cons(xaBeWasmSeedSuccFx(fg, nth(1n, head(targs)), entry, bn, inCnt, fxv), ag) : cons(fg, ag)));
      return xaBeWasmSeedNumGuards(blks, al_wrap((bi + 1n)), nb, entry, reach, inCnt, st0, lm, head(res), tail(res));
    }
  }
}

/** Collect numeric-proven SSA defs in block `bn` (given `nvp`, `km`, and dominating ADT variant guard map `agm`) into `nm`. */
// local
function xaBeWasmNmInsts(insts: unknown, i: unknown, n: unknown, nvp: unknown, km: unknown, agm: unknown, nm: unknown): unknown {
  if ((i >= n)) {
    return cons(nm, nvp);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    if (((ds === null) || pairp(tail(ds)))) {
      return xaBeWasmNmInsts(insts, al_wrap((i + 1n)), n, nvp, km, agm, nm);
    } else {
      const dn = xaAirVDstName(head(ds));
      const op = al_str(xaAirInstOp(ins));
      const args = xaAirInstArgs(ins);
      const nvp1 = (
        (al_equal(op, "h.refine") &&
          pairp(args) &&
          al_eq(xaAirVOpTag(head(args)), sym("var")) &&
          (!((nvp.get(xaAirVOpArg1(head(args))) ?? null) === null)))
          ? mapPut(nvp, dn, true)
          : nvp
      );
      const fk = xaAirH2lExtractFactKind(xaAirInstFacts(ins));
      const isN = (
        al_equal(fk, "fix")
          ? true
          : (
            al_equal(fk, "bigint")
              ? true
              : (
                al_equal(fk, "f64")
                  ? true
                  : (
                    al_equal(op, "l.fix.word")
                      ? true
                      : al_or(
                        (
                          al_equal(op, "l.load")
                            ? (
                              (xaListLen(args) >= 3n)
                                ? (
                                  al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))
                                    ? (
                                      al_eq(xaAirVOpTag(nth(2n, args)), sym("imm-i"))
                                        ? (() => {
                                          const srcv = xaAirVOpArg1(nth(1n, args));
                                          const off = xaAirVOpArg1(nth(2n, args));
                                          return (
                                            ((!((nvp1.get(srcv) ?? null) === null)) && (off >= 3n))
                                              ? true
                                              : (
                                                (!(agm === null))
                                                  ? (
                                                    (!((agm.get(srcv) ?? null) === null))
                                                      ? (
                                                        (off >= 19n)
                                                          ? (
                                                            ((al_wrap((off - 19n)) & 7n) === 0n)
                                                              ? (() => {
                                                                const fts = (agm.get(srcv) ?? null);
                                                                const k = (al_wrap((off - 19n)) >> 3n);
                                                                return ((k >= 0n) ? ((k < xaListLen(fts)) ? xaBeWasmNumTyP(nth(k, fts)) : null) : null);
                                                              })()
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                          );
                                        })()
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        ),
                        () => (
                          (al_equal(op, "l.loadx") &&
                            (xaListLen(args) >= 2n) &&
                            al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
                            (!((nvp1.get(xaAirVOpArg1(nth(1n, args))) ?? null) === null)))
                            ? true
                            : (
                              al_equal(op, "call.rt")
                                ? (
                                  (xaListLen(args) >= 3n)
                                    ? (
                                      al_equal(xaAirVCalleeName(args), "rt_b_vec_ref")
                                        ? (
                                          al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))
                                            ? (() => {
                                              const srcv = xaAirVOpArg1(nth(1n, args));
                                              return (
                                                (!((nvp1.get(srcv) ?? null) === null))
                                                  ? true
                                                  : (
                                                    (!(agm === null))
                                                      ? (
                                                        (!((agm.get(srcv) ?? null) === null))
                                                          ? (
                                                            al_eq(xaAirVOpTag(nth(2n, args)), sym("var"))
                                                              ? (() => {
                                                                const iv = (km.get(xaAirVOpArg1(nth(2n, args))) ?? null);
                                                                return (
                                                                  numberp(iv)
                                                                    ? (
                                                                      (iv >= 1n)
                                                                        ? (() => {
                                                                          const fts = (agm.get(srcv) ?? null);
                                                                          const k = al_wrap((iv - 1n));
                                                                          return ((k < xaListLen(fts)) ? xaBeWasmNumTyP(nth(k, fts)) : null);
                                                                        })()
                                                                        : null
                                                                    )
                                                                    : null
                                                                );
                                                              })()
                                                              : null
                                                          )
                                                          : null
                                                      )
                                                      : null
                                                  )
                                              );
                                            })()
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                        )
                      )
                  )
              )
          )
      );
      return xaBeWasmNmInsts(insts, al_wrap((i + 1n)), n, nvp1, km, agm, (al_truthy(isN) ? mapPut(nm, dn, true) : nm));
    }
  }
}

/** True when every key in `ks` maps to an `equal` value in `m1` and `m2` (value-aware map equality for ADT fact maps). */
// local
function xaBeWasmAgMapValsEqP(ks: unknown, m1: unknown, m2: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (al_equal((m1.get(head(ks)) ?? null), (m2.get(head(ks)) ?? null))) {
    return xaBeWasmAgMapValsEqP(tail(ks), m1, m2);
  } else {
    return null;
  }
}

/** True when two ADT variant maps have identical keys and equal field-type lists. */
// local
function xaBeWasmAgMapEqP(m1: unknown, m2: unknown): unknown {
  return ((al_len(m1) === al_len(m2)) ? xaBeWasmAgMapValsEqP(mapKeys(m1), m1, m2) : null);
}

/** Intersect two dominating ADT variant maps `m1` and `m2`, retaining a key ONLY when both agree on the exact field-type list. */
// local
function xaBeWasmAgInter(ks: unknown, m1: unknown, m2: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    const v1 = (m1.get(k) ?? null);
    const v2 = (m2.get(k) ?? null);
    return xaBeWasmAgInter(tail(ks), m1, m2, (((!(v2 === null)) && al_equal(v1, v2)) ? mapPut(acc, k, v1) : acc));
  }
}

/** Intersect predecessor ADT maps across `preds` in `eff` (missing entry = `'top`). */
// local
function xaBeWasmAgPredInter(preds: unknown, eff: unknown, acc: unknown): unknown {
  if ((preds === null)) {
    return acc;
  } else {
    const pv = (eff.get(head(preds)) ?? null);
    if ((pv === null)) {
      return xaBeWasmAgPredInter(tail(preds), eff, acc);
    } else if (al_eq(acc, sym("top"))) {
      return xaBeWasmAgPredInter(tail(preds), eff, pv);
    } else {
      return xaBeWasmAgPredInter(tail(preds), eff, xaBeWasmAgInter(mapKeys(acc), acc, pv, new Map()));
    }
  }
}

/** One forward pass for per-block dominating ADT variant maps. */
// local
function xaBeWasmAgPass(blks: unknown, bi: unknown, nb: unknown, entry: unknown, reach: unknown, rpreds: unknown, ag: unknown, eff: unknown, changed: unknown): unknown {
  if ((bi >= nb)) {
    return cons(eff, changed);
  } else {
    const bn = xaAirBlkName(xaAirVBlkAt(blks, bi));
    if ((al_equal(bn, entry) || ((reach.get(bn) ?? null) === null))) {
      return xaBeWasmAgPass(blks, al_wrap((bi + 1n)), nb, entry, reach, rpreds, ag, eff, changed);
    } else {
      const inter = xaBeWasmAgPredInter((rpreds.get(bn) ?? null), eff, sym("top"));
      if (al_eq(inter, sym("top"))) {
        return xaBeWasmAgPass(blks, al_wrap((bi + 1n)), nb, entry, reach, rpreds, ag, eff, changed);
      } else {
        const gv = (ag.get(bn) ?? null);
        const nxt = ((gv === null) ? inter : mapPut(inter, head(gv), tail(gv)));
        const old = (eff.get(bn) ?? null);
        const diff = (al_bool((old === null)) || al_bool((!(al_truthy(xaBeWasmAgMapEqP(old, nxt))))));
        return xaBeWasmAgPass(blks, al_wrap((bi + 1n)), nb, entry, reach, rpreds, ag, (al_truthy(diff) ? mapPut(eff, bn, nxt) : eff), (al_truthy(changed) ? changed : diff));
      }
    }
  }
}

/** Iterate ADT variant must-analysis to fixed point. */
// local
function xaBeWasmAgLoop(blks: unknown, nb: unknown, entry: unknown, reach: unknown, rpreds: unknown, ag: unknown, eff: unknown): unknown {
  const pr = xaBeWasmAgPass(blks, 0n, nb, entry, reach, rpreds, ag, eff, null);
  if (al_truthy(tail(pr))) {
    return xaBeWasmAgLoop(blks, nb, entry, reach, rpreds, ag, head(pr));
  } else {
    return head(pr);
  }
}

/** Collect numeric-proven SSA defs across all reachable blocks into `nm`. */
// local
function xaBeWasmNmBlks(blks: unknown, bi: unknown, nb: unknown, reach: unknown, nvp: unknown, km: unknown, agEff: unknown, nm: unknown): unknown {
  if ((bi >= nb)) {
    return nm;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    const pr = (
      ((reach.get(bn) ?? null) === null)
        ? cons(nm, nvp)
        : xaBeWasmNmInsts(xaAirBlkInsts(b), 0n, xaAirVNinsts(xaAirBlkInsts(b)), nvp, km, xaBeWasmBlkGm(bn, agEff), nm)
    );
    return xaBeWasmNmBlks(blks, al_wrap((bi + 1n)), nb, reach, tail(pr), km, agEff, head(pr));
  }
}

/**
 * Rewrite `call.rt rt_b_f64 v` -> `call.rt rt_wasm_f64_from_num v` in instructions `i..n-1` when `v` is proven numeric.
 * Adds trapping `rt_b_fx_*` fixnum facts to `fgm` strictly AFTER visiting the call so earlier `(f64 x)` never sees them.
 * Returns `(cons rev-insts fgm-out)`.
 */
// local
function xaBeWasmSpecF64Insts(insts: unknown, i: unknown, n: unknown, nm: unknown, fgm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, fgm);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const cn = (al_equal(op, "call.rt") ? xaAirVCalleeName(args) : null);
    const cargs = ((cn === null) ? null : tail(args));
    const fgm1 = (
      ((!(cn === null)) &&
        al_truthy(xaStrIn(cn, "rt_b_fx_eq", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge")) &&
        pairp(cargs) &&
        al_eq(xaAirVOpTag(head(cargs)), sym("var")))
        ? mapPut(((fgm === null) ? new Map() : fgm), xaAirVOpArg1(head(cargs)), true)
        : fgm
    );
    if ((al_equal(cn, "rt_b_f64") &&
      (xaListLen(cargs) === 1n) &&
      al_eq(xaAirVOpTag(head(cargs)), sym("var")) &&
      al_truthy(xaBeWasmIsStrVarP(xaAirVOpArg1(head(cargs)), nm, fgm)))) {
      return xaBeWasmSpecF64Insts(insts, al_wrap((i + 1n)), n, nm, fgm1, cons(
        xaAirMkInst(
          xaAirInstDsts(ins),
          "call.rt",
          cons([sym("imm-sym"), "rt_wasm_f64_from_num"], cargs),
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          xaAirInstAttrs(ins)
        ),
        acc
      ));
    } else {
      return xaBeWasmSpecF64Insts(insts, al_wrap((i + 1n)), n, nm, fgm1, cons(ins, acc));
    }
  }
}

/** Rewrite all blocks of one function for numeric `(f64 x)` specialization. */
// local
function xaBeWasmSpecF64Blks(blks: unknown, bi: unknown, nb: unknown, reach: unknown, fgEff: unknown, nm: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    const fgm = (((reach.get(bn) ?? null) === null) ? null : xaBeWasmBlkGm(bn, fgEff));
    const insts = xaAirBlkInsts(b);
    const pr = xaBeWasmSpecF64Insts(insts, 0n, xaAirVNinsts(insts), nm, fgm, null);
    const irev = head(pr);
    const fgmOut = tail(pr);
    const tm = xaAirBlkTerm(b);
    const top = ((tm === null) ? "" : al_str(xaAirTermOp(tm)));
    const targs = ((tm === null) ? null : xaAirTermArgs(tm));
    const tnm = (al_equal(top, "tailcall.rt") ? xaAirVCalleeName(targs) : null);
    const tcargs = ((tnm === null) ? null : tail(targs));
    const tm1 = (
      (al_equal(tnm, "rt_b_f64") &&
        (xaListLen(tcargs) === 1n) &&
        al_eq(xaAirVOpTag(head(tcargs)), sym("var")) &&
        al_truthy(xaBeWasmIsStrVarP(xaAirVOpArg1(head(tcargs)), nm, fgmOut)))
        ? xaAirMkTerm(
          "tailcall.rt",
          cons([sym("imm-sym"), "rt_wasm_f64_from_num"], tcargs),
          xaAirTermSrc(tm),
          xaAirTermAttrs(tm)
        )
        : tm
    );
    return xaBeWasmSpecF64Blks(blks, al_wrap((bi + 1n)), nb, reach, fgEff, nm, cons(
      xaAirMkBlk(
        xaAirBlkId(b),
        bn,
        xaAirBlkParams(b),
        xaAirListToVec(reverse(irev)),
        tm1,
        xaAirBlkAttrs(b)
      ),
      acc
    ));
  }
}

/** True when every reachable incoming `(pred . args)` edge passes a var in `nvp` (or `pn` itself on a back-edge). */
// local
function xaBeWasmAllIncNvpP(iedges: unknown, k: unknown, pn: unknown, nvp: unknown): unknown {
  if ((iedges === null)) {
    return true;
  } else if (al_truthy((() => {
    const op = nth(k, tail(head(iedges)));
    return (
      pairp(op)
        ? (
          al_eq(xaAirVOpTag(op), sym("var"))
            ? (() => {
              const vn = xaAirVOpArg1(op);
              return (al_equal(vn, pn) || al_bool((!((nvp.get(vn) ?? null) === null))));
            })()
            : null
        )
        : null
    );
  })())) {
    return xaBeWasmAllIncNvpP(tail(iedges), k, pn, nvp);
  } else {
    return null;
  }
}

/** Check block parameters `ps` from index `k` against incoming edges and add invariant `nvp` params (handles self-loops). */
// local
function xaBeWasmBparamNvpLoop(ps: unknown, k: unknown, iedges: unknown, nvp: unknown): unknown {
  if ((ps === null)) {
    return nvp;
  } else {
    const pn = xaAirVParamName(head(ps));
    return xaBeWasmBparamNvpLoop(tail(ps), al_wrap((k + 1n)), iedges, (
      (((nvp.get(pn) ?? null) === null) && al_truthy(xaBeWasmAllIncNvpP(iedges, k, pn, nvp)))
        ? mapPut(nvp, pn, true)
        : nvp
    ));
  }
}

/** One pass propagating loop-invariant `(vec <num>)` block params across reachable non-handler blocks. */
// local
function xaBeWasmBparamNvpPass(blks: unknown, bi: unknown, nb: unknown, reach: unknown, inCnt: unknown, rincs: unknown, nvp: unknown): unknown {
  if ((bi >= nb)) {
    return nvp;
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const bn = xaAirBlkName(b);
    const ps = xaAirBlkParams(b);
    const ic = (inCnt.get(bn) ?? null);
    const iedges = (
      ((bi === 0n) ||
        (ps === null) ||
        ((reach.get(bn) ?? null) === null) ||
        (ic === null) ||
        al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "handler")))
        ? null
        : (() => {
          const es = (rincs.get(bn) ?? null);
          if (((!(es === null)) && (xaListLen(es) === ic))) {
            return es;
          } else {
            return null;
          }
        })()
    );
    return xaBeWasmBparamNvpPass(blks, al_wrap((bi + 1n)), nb, reach, inCnt, rincs, ((iedges === null) ? nvp : xaBeWasmBparamNvpLoop(ps, 0n, iedges, nvp)));
  }
}

/** Propagate `(vec <num>)` block params to fixed point (including tail-recursive loop headers). */
// local
function xaBeWasmBparamNvps(blks: unknown, nb: unknown, reach: unknown, inCnt: unknown, rincs: unknown, nvp: unknown): unknown {
  const nvp1 = xaBeWasmBparamNvpPass(blks, 0n, nb, reach, inCnt, rincs, nvp);
  if ((al_len(nvp1) > al_len(nvp))) {
    return xaBeWasmBparamNvps(blks, nb, reach, inCnt, rincs, nvp1);
  } else {
    return nvp1;
  }
}

/** Apply flow-sensitive numeric `(f64 x)` specialization across function list `fns`. */
// local
function xaBeWasmSpecF64Fns(fns: unknown, cmod: unknown, st0: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const blks = xaAirFnBlocks(fn);
    const nb = xaAirVNblks(blks);
    return xaBeWasmSpecF64Fns(tail(fns), cmod, st0, cons(
      (
        ((nb <= 0n) || (!(al_truthy(xaBeWasmFnHasF64P(blks, 0n, nb)))))
          ? fn
          : (() => {
            const entry = xaAirBlkName(xaAirVBlkAt(blks, 0n));
            const st = xaBeWasmSfBlks(blks, 0n, nb, null, new Map(), new Map(), new Map(), new Map());
            const reach = xaBeWasmCfgReach([entry], new Map(), nth(3n, st));
            const rcfg = xaBeWasmBuildReachCfg(blks, 0n, nb, reach, nth(3n, st), new Map(), new Map(), new Map());
            const tl = xaBeWasmCollectTagLoadsBlks(blks, 0n, nb, reach, new Map(), new Map());
            const lm = xaBeWasmBparamTagLoads(blks, 0n, nb, reach, nth(0n, rcfg), nth(2n, rcfg), head(tl));
            const km = tail(tl);
            const gs = xaBeWasmSeedNumGuards(blks, 0n, nb, entry, reach, nth(0n, rcfg), st0, lm, new Map(), new Map());
            const fgEff = xaBeWasmComputeEff(blks, nb, entry, reach, nth(1n, rcfg), head(gs));
            const agEff = (
              (al_len(tail(gs)) === 0n)
                ? new Map()
                : xaBeWasmAgLoop(blks, nb, entry, reach, nth(1n, rcfg), tail(gs), mapPut(new Map(), entry, new Map()))
            );
            const nvp0 = xaBeWasmNumVecParams(fn, cmod);
            const nvp = (
              (al_len(nvp0) === 0n)
                ? nvp0
                : xaBeWasmBparamNvps(blks, nb, reach, nth(0n, rcfg), nth(2n, rcfg), nvp0)
            );
            const nm0 = xaBeWasmNmBlks(blks, 0n, nb, reach, nvp, km, agEff, nth(1n, st));
            const nm = xaBeWasmBparamStrs(blks, nb, reach, nth(0n, rcfg), nth(2n, rcfg), fgEff, nm0);
            return xaAirMkFn(
              xaAirFnName(fn),
              xaAirFnParams(fn),
              xaAirFnRets(fn),
              xaAirFnEffects(fn),
              xaAirFnCaps(fn),
              xaBeWasmSpecF64Blks(blks, 0n, nb, reach, fgEff, nm, null),
              xaAirFnValtbl(fn),
              xaAirFnValord(fn),
              xaAirFnBlkidx(fn),
              xaAirFnAttrs(fn)
            );
          })()
      ),
      acc
    ));
  }
}

/** Scan `insts[i..n-1]` collecting non-negative `h.const (i k)` defs in `icm` and `sub == 104` checks in `s104m`. */
// local
function xaBeWasmDmScanInsts(insts: unknown, i: unknown, n: unknown, icm: unknown, s104m: unknown): unknown {
  if ((i >= n)) {
    return cons(icm, s104m);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const dn = xaBeWasmGdDst(ins);
    const a = xaAirInstArgs(ins);
    const icm1 = (
      (al_truthy(dn) &&
        al_equal(op, "h.const") &&
        (xaListLen(a) === 1n) &&
        al_eq(xaAirVOpTag(head(a)), sym("imm-i")) &&
        numberp(xaAirVOpArg1(head(a))) &&
        (xaAirVOpArg1(head(a)) >= 0n))
        ? mapPut(icm, dn, xaAirVOpArg1(head(a)))
        : icm
    );
    const s104m1 = (
      ((i >= 2n) &&
        al_truthy(dn) &&
        al_equal(op, "l.eq") &&
        (xaListLen(a) === 2n) &&
        al_eq(xaAirVOpTag(nth(0n, a)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(1n, a)), 104n))
        ? (() => {
          const p1 = xaAirVInstAt(insts, al_wrap((i - 1n)));
          const p0 = xaAirVInstAt(insts, al_wrap((i - 2n)));
          const a1 = xaAirInstArgs(p1);
          const a0 = xaAirInstArgs(p0);
          if ((al_equal(al_str(xaAirInstOp(p1)), "l.and") &&
            al_equal(xaBeWasmGdDst(p1), xaAirVOpArg1(nth(0n, a))) &&
            al_equal(xaAirVOpArg1(nth(1n, a1)), 248n) &&
            al_equal(al_str(xaAirInstOp(p0)), "l.load") &&
            al_equal(xaBeWasmGdDst(p0), xaAirVOpArg1(nth(0n, a1))) &&
            al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
            al_eq(xaAirVOpTag(nth(1n, a0)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(2n, a0)), -5n))) {
            return mapPut(s104m, dn, xaAirVOpArg1(nth(1n, a0)));
          } else {
            return s104m;
          }
        })()
        : s104m
    );
    return xaBeWasmDmScanInsts(insts, al_wrap((i + 1n)), n, icm1, s104m1);
  }
}

/** Collect `(icm . s104m)` across blocks `blks[bi..nb-1]`. */
// local
function xaBeWasmDmScanBlks(blks: unknown, bi: unknown, nb: unknown, icm: unknown, s104m: unknown): unknown {
  if ((bi >= nb)) {
    return cons(icm, s104m);
  } else {
    const is = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    const r = xaBeWasmDmScanInsts(is, 0n, xaAirVNinsts(is), icm, s104m);
    return xaBeWasmDmScanBlks(blks, al_wrap((bi + 1n)), nb, head(r), tail(r));
  }
}

/** Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j`; return `t` when both arms match with no escaping defs. */
// local
function xaBeWasmDmVeclenArmsP(b104: unknown, braw: unknown, v: unknown, hv: unknown, j: unknown, uc: unknown): unknown {
  if (((b104 === null) ||
    (braw === null) ||
    pairp(xaAirBlkParams(b104)) ||
    pairp(xaAirBlkParams(braw)) ||
    (!(xaAirVNinsts(xaAirBlkInsts(b104)) === 3n)) ||
    (!(xaAirVNinsts(xaAirBlkInsts(braw)) === 3n)))) {
    return null;
  } else {
    const is1 = xaAirBlkInsts(b104);
    const tm1 = xaAirBlkTerm(b104);
    const is2 = xaAirBlkInsts(braw);
    const tm2 = xaAirBlkTerm(braw);
    const p0 = xaAirVInstAt(is1, 0n);
    const p1 = xaAirVInstAt(is1, 1n);
    const p2 = xaAirVInstAt(is1, 2n);
    const q0 = xaAirVInstAt(is2, 0n);
    const q1 = xaAirVInstAt(is2, 1n);
    const q2 = xaAirVInstAt(is2, 2n);
    const d0 = xaBeWasmGdDst(p0);
    const d1 = xaBeWasmGdDst(p1);
    const d2 = xaBeWasmGdDst(p2);
    const e0 = xaBeWasmGdDst(q0);
    const e1 = xaBeWasmGdDst(q1);
    const e2 = xaBeWasmGdDst(q2);
    return (
      al_truthy(d0)
        ? (
          al_truthy(d1)
            ? (
              al_truthy(d2)
                ? (
                  al_truthy(e0)
                    ? (
                      al_truthy(e1)
                        ? (
                          al_truthy(e2)
                            ? (
                              al_equal((uc.get(d0) ?? null), 1n) &&
                              (
                                al_equal((uc.get(d1) ?? null), 1n) &&
                                (
                                  al_equal((uc.get(d2) ?? null), 1n) &&
                                  (
                                    al_equal((uc.get(e0) ?? null), 1n) &&
                                    (
                                      al_equal((uc.get(e1) ?? null), 1n) &&
                                      (
                                        al_equal((uc.get(e2) ?? null), 1n) &&
                                        (
                                          al_equal(al_str(xaAirInstOp(p0)), "l.load") &&
                                          (
                                            al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(p0))), "i64") &&
                                            (
                                              al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(p0))), v) &&
                                              (
                                                al_equal(xaAirVOpArg1(nth(2n, xaAirInstArgs(p0))), 3n) &&
                                                (
                                                  al_equal(al_str(xaAirInstOp(p1)), "l.shl") &&
                                                  (
                                                    al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(p1))), d0) &&
                                                    (
                                                      al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(p1))), 3n) &&
                                                      (
                                                        al_equal(al_str(xaAirInstOp(p2)), "l.fix.word") &&
                                                        (
                                                          al_equal(xaAirVOpArg1(head(xaAirInstArgs(p2))), d1) &&
                                                          (
                                                            al_equal(al_str(xaAirTermOp(tm1)), "jump") &&
                                                            (
                                                              al_equal(nth(1n, head(xaAirTermArgs(tm1))), j) &&
                                                              (
                                                                al_equal(xaAirVOpArg1(head(nth(2n, head(xaAirTermArgs(tm1))))), d2) &&
                                                                (
                                                                  al_equal(al_str(xaAirInstOp(q0)), "l.shr") &&
                                                                  (
                                                                    al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(q0))), hv) &&
                                                                    (
                                                                      al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(q0))), 8n) &&
                                                                      (
                                                                        al_equal(al_str(xaAirInstOp(q1)), "l.sub") &&
                                                                        (
                                                                          al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(q1))), e0) &&
                                                                          (
                                                                            al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(q1))), 8n) &&
                                                                            (
                                                                              al_equal(al_str(xaAirInstOp(q2)), "l.fix.word") &&
                                                                              (
                                                                                al_equal(xaAirVOpArg1(head(xaAirInstArgs(q2))), e1) &&
                                                                                (
                                                                                  al_equal(al_str(xaAirTermOp(tm2)), "jump") &&
                                                                                  (
                                                                                    al_equal(nth(1n, head(xaAirTermArgs(tm2))), j) &&
                                                                                    al_equal(xaAirVOpArg1(head(nth(2n, head(xaAirTermArgs(tm2))))), e2)
                                                                                  )
                                                                                )
                                                                              )
                                                                            )
                                                                          )
                                                                        )
                                                                      )
                                                                    )
                                                                  )
                                                                )
                                                              )
                                                            )
                                                          )
                                                        )
                                                      )
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Verify `bw -> bcap -> bst -> jump j sb` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil. */
// local
function xaBeWasmDmSbpushBody(bwNm: unknown, bcNm: unknown, sb: unknown, j: unknown, bmap: unknown, uc: unknown): unknown {
  const bw = (bmap.get(bwNm) ?? null);
  const wni = (((bw === null) || pairp(xaAirBlkParams(bw))) ? -1n : xaAirVNinsts(xaAirBlkInsts(bw)));
  if ((((wni === 3n) || (wni === 4n)) &&
    al_equal(al_str(xaAirTermOp(xaAirBlkTerm(bw))), "br") &&
    al_equal(nth(1n, nth(2n, xaAirTermArgs(xaAirBlkTerm(bw)))), bcNm))) {
    const wis = xaAirBlkInsts(bw);
    const w2 = xaAirVInstAt(wis, al_wrap((wni - 2n)));
    const bcapNm = nth(1n, nth(1n, xaAirTermArgs(xaAirBlkTerm(bw))));
    const bc = (bmap.get(bcapNm) ?? null);
    const cni = (((bc === null) || pairp(xaAirBlkParams(bc))) ? -1n : xaAirVNinsts(xaAirBlkInsts(bc)));
    if ((al_equal(al_str(xaAirInstOp(w2)), "call.rt") &&
      al_equal(al_str(xaAirVOpArg1(head(xaAirInstArgs(w2)))), "rt_w1d_vec_writable") &&
      al_equal((uc.get(xaBeWasmGdDst(xaAirVInstAt(wis, 0n))) ?? null), 1n) &&
      al_equal((uc.get(xaBeWasmGdDst(w2)) ?? null), 1n) &&
      al_equal((uc.get(xaBeWasmGdDst(xaAirVInstAt(wis, al_wrap((wni - 1n))))) ?? null), 1n) &&
      ((wni === 3n) || al_equal((uc.get(xaBeWasmGdDst(xaAirVInstAt(wis, 1n))) ?? null), 1n)) &&
      ((cni === 3n) || (cni === 4n)) &&
      al_equal(al_str(xaAirTermOp(xaAirBlkTerm(bc))), "br") &&
      al_equal(nth(1n, nth(2n, xaAirTermArgs(xaAirBlkTerm(bc)))), bcNm))) {
      const cis = xaAirBlkInsts(bc);
      const u0 = (uc.get(xaBeWasmGdDst(xaAirVInstAt(cis, 0n))) ?? null);
      const bst = (bmap.get(nth(1n, nth(1n, xaAirTermArgs(xaAirBlkTerm(bc))))) ?? null);
      if (((al_equal(u0, 2n) || al_equal(u0, 3n)) &&
        al_equal((uc.get(xaBeWasmGdDst(xaAirVInstAt(cis, 1n))) ?? null), 1n) &&
        al_equal((uc.get(xaBeWasmGdDst(xaAirVInstAt(cis, al_wrap((cni - 1n))))) ?? null), 1n) &&
        ((cni === 3n) || al_equal((uc.get(xaBeWasmGdDst(xaAirVInstAt(cis, 2n))) ?? null), 1n)) &&
        (!(bst === null)) &&
        (xaAirBlkParams(bst) === null) &&
        al_equal(al_str(xaAirTermOp(xaAirBlkTerm(bst))), "jump") &&
        al_equal(nth(1n, head(xaAirTermArgs(xaAirBlkTerm(bst)))), j) &&
        al_equal(xaAirVOpArg1(head(nth(2n, head(xaAirTermArgs(xaAirBlkTerm(bst)))))), sb))) {
        return bcapNm;
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when `rnm` is one of the 4 FBIP strbuf scalar push runtime helpers. */
// local
function xaBeWasmDmSbpushRtP(rnm: unknown): unknown {
  return (
    al_equal(rnm, "rt_fbip_strbuf_push_byte") ||
    (
      al_equal(rnm, "rt_fbip_strbuf_push_u16") ||
      (al_equal(rnm, "rt_fbip_strbuf_push_u32") || al_equal(rnm, "rt_fbip_strbuf_push_u64"))
    )
  );
}

/** Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf 0; br pwfb bcap)` strbuf-push diamond. */
// local
function xaBeWasmDmMatchSbpush(insts: unknown, ni: unknown, t1: unknown, f1: unknown, bmap: unknown, uc: unknown): unknown {
  const rtj = xaBeWasmDmRtJump((bmap.get(f1) ?? null));
  const rnm = ((rtj === null) ? "" : nth(0n, rtj));
  if (((ni >= 2n) &&
    (!(rtj === null)) &&
    al_truthy(xaBeWasmDmSbpushRtP(rnm)) &&
    (xaListLen(nth(1n, rtj)) === 2n) &&
    al_eq(xaAirVOpTag(head(nth(1n, rtj))), sym("var")) &&
    al_truthy((() => {
      const i0 = xaAirVInstAt(insts, al_wrap((ni - 2n)));
      const i1 = xaAirVInstAt(insts, al_wrap((ni - 1n)));
      const sv = xaBeWasmGdDst(i0);
      const cv = xaBeWasmGdDst(i1);
      return (
        al_truthy(sv)
          ? (
            al_truthy(cv)
              ? (
                al_equal((uc.get(sv) ?? null), 1n) &&
                (
                  al_equal((uc.get(cv) ?? null), 1n) &&
                  (
                    al_equal(al_str(xaAirInstOp(i0)), "l.tc.load") &&
                    (
                      al_equal(al_str(xaAirVOpArg1(nth(1n, xaAirInstArgs(i0)))), "sandbox") &&
                      (
                        al_equal(al_str(xaAirInstOp(i1)), "l.ne") &&
                        (
                          al_equal(xaAirVOpArg1(nth(0n, xaAirInstArgs(i1))), sv) &&
                          (
                            al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(i1))), 2n) &&
                            al_bool((!(xaBeWasmDmSbpushBody(t1, f1, xaAirVOpArg1(head(nth(1n, rtj))), nth(2n, rtj), bmap, uc) === null)))
                          )
                        )
                      )
                    )
                  )
                )
              )
              : null
          )
          : null
      );
    })()))) {
    return cons(2n, rtj);
  } else if (((ni >= 1n) &&
    al_truthy((() => {
      const i0 = xaAirVInstAt(insts, al_wrap((ni - 1n)));
      const pv = xaBeWasmGdDst(i0);
      const pwfb = (bmap.get(t1) ?? null);
      return (
        al_truthy(pv)
          ? (
            al_equal((uc.get(pv) ?? null), 1n) &&
            (
              al_equal(al_str(xaAirInstOp(i0)), "l.eq") &&
              (
                al_equal(xaAirVOpArg1(nth(1n, xaAirInstArgs(i0))), 0n) &&
                (
                  al_bool((!(pwfb === null))) &&
                  (
                    al_bool((xaAirBlkParams(pwfb) === null)) &&
                    (
                      al_bool((xaAirVNinsts(xaAirBlkInsts(pwfb)) === 2n)) &&
                      al_equal(al_str(xaAirTermOp(xaAirBlkTerm(pwfb))), "br")
                    )
                  )
                )
              )
            )
          )
          : null
      );
    })()))) {
    const pwfb = (bmap.get(t1) ?? null);
    const pta = xaAirTermArgs(xaAirBlkTerm(pwfb));
    const p0 = xaAirVInstAt(xaAirBlkInsts(pwfb), 0n);
    const p1 = xaAirVInstAt(xaAirBlkInsts(pwfb), 1n);
    const rtj2 = xaBeWasmDmRtJump((bmap.get(nth(1n, nth(2n, pta))) ?? null));
    if (((!(rtj2 === null)) &&
      al_truthy(xaBeWasmDmSbpushRtP(nth(0n, rtj2))) &&
      (xaListLen(nth(1n, rtj2)) === 2n) &&
      al_eq(xaAirVOpTag(head(nth(1n, rtj2))), sym("var")) &&
      al_equal(al_str(xaAirInstOp(p0)), "l.tc.load") &&
      al_equal(al_str(xaAirVOpArg1(nth(1n, xaAirInstArgs(p0)))), "sandbox") &&
      al_equal(al_str(xaAirInstOp(p1)), "l.ne") &&
      al_equal(xaBeWasmDmSbpushBody(nth(1n, nth(1n, pta)), nth(1n, nth(2n, pta)), xaAirVOpArg1(head(nth(1n, rtj2))), nth(2n, rtj2), bmap, uc), f1))) {
      return cons(1n, rtj2);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil. */
// local
function xaBeWasmDmMatchTag5Vec(v: unknown, bsubNm: unknown, bcNm: unknown, bmap: unknown, uc: unknown, icm: unknown): unknown {
  const rtj = xaBeWasmDmRtJump((bmap.get(bcNm) ?? null));
  const rnm = ((rtj === null) ? "" : nth(0n, rtj));
  const ra = ((rtj === null) ? null : nth(1n, rtj));
  const j = ((rtj === null) ? null : nth(2n, rtj));
  const bsub = (bmap.get(bsubNm) ?? null);
  if (((rtj === null) ||
    (!(nth(3n, rtj) === null)) ||
    (bsub === null) ||
    pairp(xaAirBlkParams(bsub)) ||
    (!(xaAirVNinsts(xaAirBlkInsts(bsub)) === 3n)) ||
    (!(al_equal(al_str(xaAirTermOp(xaAirBlkTerm(bsub))), "br"))) ||
    (!pairp(ra)) ||
    (!(al_equal(xaAirVOpArg1(head(ra)), v))))) {
    return null;
  } else {
    const is = xaAirBlkInsts(bsub);
    const ta = xaAirTermArgs(xaAirBlkTerm(bsub));
    const i0 = xaAirVInstAt(is, 0n);
    const i1 = xaAirVInstAt(is, 1n);
    const i2 = xaAirVInstAt(is, 2n);
    const hv = xaBeWasmGdDst(i0);
    const sv = xaBeWasmGdDst(i1);
    const c1 = xaBeWasmGdDst(i2);
    const a0 = xaAirInstArgs(i0);
    const a1 = xaAirInstArgs(i1);
    const a2 = xaAirInstArgs(i2);
    const okHdr = (
      al_truthy(hv)
        ? (
          al_truthy(sv)
            ? (
              al_truthy(c1)
                ? (
                  al_equal((uc.get(c1) ?? null), 1n) &&
                  (
                    al_equal(al_str(xaAirInstOp(i0)), "l.load") &&
                    (
                      al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
                      (
                        al_equal(xaAirVOpArg1(nth(1n, a0)), v) &&
                        (
                          al_equal(xaAirVOpArg1(nth(2n, a0)), -5n) &&
                          (
                            al_equal(al_str(xaAirInstOp(i1)), "l.and") &&
                            (
                              al_equal(xaAirVOpArg1(nth(0n, a1)), hv) &&
                              (
                                al_equal(xaAirVOpArg1(nth(1n, a1)), 248n) &&
                                (
                                  al_equal(al_str(xaAirInstOp(i2)), "l.eq") &&
                                  (
                                    al_equal(xaAirVOpArg1(nth(0n, a2)), sv) &&
                                    (al_equal(xaAirVOpArg1(nth(1n, a2)), 104n) && al_equal(xaAirVOpArg1(nth(0n, ta)), c1))
                                  )
                                )
                              )
                            )
                          )
                        )
                      )
                    )
                  )
                )
                : null
            )
            : null
        )
        : null
    );
    const t1 = (al_truthy(okHdr) ? nth(1n, nth(1n, ta)) : null);
    const f1 = (al_truthy(okHdr) ? nth(1n, nth(2n, ta)) : null);
    if ((!al_truthy(okHdr))) {
      return null;
    } else if ((al_equal(rnm, "rt_b_vec_len") &&
      (xaListLen(ra) === 1n) &&
      al_equal((uc.get(hv) ?? null), 2n) &&
      al_equal((uc.get(sv) ?? null), 3n))) {
      const b120 = (bmap.get(f1) ?? null);
      if (((!(b120 === null)) &&
        (xaAirVNinsts(xaAirBlkInsts(b120)) === 1n) &&
        al_equal(al_str(xaAirTermOp(xaAirBlkTerm(b120))), "br"))) {
        const ta2 = xaAirTermArgs(xaAirBlkTerm(b120));
        const brawNm = nth(1n, nth(1n, ta2));
        const b152 = (bmap.get(nth(1n, nth(2n, ta2))) ?? null);
        if (((!(b152 === null)) &&
          (xaAirVNinsts(xaAirBlkInsts(b152)) === 1n) &&
          al_equal(al_str(xaAirTermOp(xaAirBlkTerm(b152))), "br") &&
          al_equal(nth(1n, nth(1n, xaAirTermArgs(xaAirBlkTerm(b152)))), brawNm) &&
          al_equal(nth(1n, nth(2n, xaAirTermArgs(xaAirBlkTerm(b152)))), bcNm) &&
          al_truthy(xaBeWasmDmVeclenArmsP((bmap.get(t1) ?? null), (bmap.get(brawNm) ?? null), v, hv, j, uc)))) {
          return rtj;
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if ((al_equal(rnm, "rt_b_vec_ref") &&
      (xaListLen(ra) === 2n) &&
      al_eq(xaAirVOpTag(nth(1n, ra)), sym("var")))) {
      const k = (icm.get(xaAirVOpArg1(nth(1n, ra))) ?? null);
      const bt = (bmap.get(t1) ?? null);
      const lj0 = ((k === null) ? null : xaBeWasmDmLoadJump(bt));
      const bdOk = (
        (!(k === null))
          ? (
            (lj0 === null)
              ? (
                (!(bt === null))
                  ? (
                    (xaAirBlkParams(bt) === null)
                      ? (
                        (xaAirVNinsts(xaAirBlkInsts(bt)) === 2n)
                          ? (
                            al_equal(al_str(xaAirTermOp(xaAirBlkTerm(bt))), "br")
                              ? (() => {
                                const bta = xaAirTermArgs(xaAirBlkTerm(bt));
                                const lj1 = xaBeWasmDmLoadJump((bmap.get(nth(1n, nth(1n, bta))) ?? null));
                                const eb = (bmap.get(nth(1n, nth(2n, bta))) ?? null);
                                return (
                                  al_bool((!(lj1 === null))) &&
                                  (
                                    al_equal(nth(0n, lj1), v) &&
                                    (
                                      al_equal(nth(1n, lj1), al_wrap((11n + al_wrap((8n * k))))) &&
                                      (
                                        al_equal(nth(2n, lj1), j) &&
                                        (
                                          al_bool((!(eb === null))) &&
                                          (
                                            al_bool((xaAirVNinsts(xaAirBlkInsts(eb)) === 0n)) &&
                                            (
                                              al_equal(al_str(xaAirTermOp(xaAirBlkTerm(eb))), "trap") &&
                                              al_equal(al_str(xaAirVOpArg1(head(xaAirTermArgs(xaAirBlkTerm(eb))))), "bounds")
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                );
                              })()
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      const tOk = (
        al_truthy(bdOk)
          ? bdOk
          : (
            al_bool((!(lj0 === null))) &&
            (
              al_equal(nth(0n, lj0), v) &&
              (al_equal(nth(1n, lj0), al_wrap((11n + al_wrap((8n * k))))) && al_equal(nth(2n, lj0), j))
            )
          )
      );
      if (((k === null) || (!al_truthy(tOk)))) {
        return null;
      } else if ((al_equal(f1, bcNm) && al_equal((uc.get(hv) ?? null), 1n) && al_equal((uc.get(sv) ?? null), 1n))) {
        if ((k === 1n)) {
          return ["rt_wasm_vref1", [head(ra)], j, null];
        } else {
          return rtj;
        }
      } else if (((k === 0n) && al_equal((uc.get(hv) ?? null), 1n) && al_equal((uc.get(sv) ?? null), 3n))) {
        const b120 = (bmap.get(f1) ?? null);
        if (((!(b120 === null)) &&
          (xaAirVNinsts(xaAirBlkInsts(b120)) === 1n) &&
          al_equal(al_str(xaAirTermOp(xaAirBlkTerm(b120))), "br"))) {
          const ta2 = xaAirTermArgs(xaAirBlkTerm(b120));
          const brawNm = nth(1n, nth(1n, ta2));
          const b152 = (bmap.get(nth(1n, nth(2n, ta2))) ?? null);
          const ljr = xaBeWasmDmLoadJump((bmap.get(brawNm) ?? null));
          if (((!(ljr === null)) &&
            al_equal(nth(0n, ljr), v) &&
            al_equal(nth(1n, ljr), 3n) &&
            al_equal(nth(2n, ljr), j) &&
            (!(b152 === null)) &&
            (xaAirVNinsts(xaAirBlkInsts(b152)) === 1n) &&
            al_equal(al_str(xaAirTermOp(xaAirBlkTerm(b152))), "br") &&
            al_equal(nth(1n, nth(1n, xaAirTermArgs(xaAirBlkTerm(b152)))), brawNm) &&
            al_equal(nth(1n, nth(2n, xaAirTermArgs(xaAirBlkTerm(b152)))), bcNm))) {
            return rtj;
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`. */
// local
function xaBeWasmDmMkBlk(b: unknown, p0: unknown, rv: unknown, rnm: unknown, args: unknown, j: unknown, ex: unknown, tsrc: unknown): unknown {
  const p1 = cons(xaAirMkInst([[rv, "val"]], "call.rt", cons([sym("imm-sym"), rnm], args), null, tsrc, null), p0);
  return xaAirMkBlk(
    xaAirBlkId(b),
    xaAirBlkName(b),
    xaAirBlkParams(b),
    xaAirListToVec(reverse(p1)),
    xaAirMkTerm("jump", [[sym("blk-ref"), j, cons([sym("var"), rv], ex)]], tsrc, null),
    xaAirBlkAttrs(b)
  );
}

/** Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds. */
// local
function xaBeWasmDmPass1(blks: unknown, bi: unknown, nb: unknown, bmap: unknown, uc: unknown, icm: unknown, s104m: unknown, vt: unknown, nid: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return [xaAirListToVec(reverse(acc)), vt, nid];
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const ni = xaAirVNinsts(insts);
    const tm = xaAirBlkTerm(b);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    const brOk = (
      al_bool((xaListLen(ta) === 3n)) &&
      (
        al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
        (al_bool((nth(2n, nth(1n, ta)) === null)) && al_bool((nth(2n, nth(2n, ta)) === null)))
      )
    );
    const cn = (al_truthy(brOk) ? xaAirVOpArg1(nth(0n, ta)) : null);
    const t1 = (al_truthy(brOk) ? nth(1n, nth(1n, ta)) : null);
    const f1 = (al_truthy(brOk) ? nth(1n, nth(2n, ta)) : null);
    const tsrc = ((tm === null) ? null : xaAirTermSrc(tm));
    const sbm = (al_truthy(brOk) ? xaBeWasmDmMatchSbpush(insts, ni, t1, f1, bmap, uc) : null);
    const tt = ((al_truthy(brOk) && (sbm === null)) ? xaBeWasmGdTagTail(insts, ni) : null);
    const t5m = (
      ((!(tt === null)) && al_equal(nth(3n, tt), cn) && (nth(4n, tt) === 5n))
        ? xaBeWasmDmMatchTag5Vec(nth(0n, tt), t1, f1, bmap, uc, icm)
        : null
    );
    const lj1 = (
      (al_truthy(brOk) && (sbm === null) && (t5m === null))
        ? xaBeWasmDmLoadJump((bmap.get(t1) ?? null))
        : null
    );
    const rtj = ((!(lj1 === null)) ? xaBeWasmDmRtJump((bmap.get(f1) ?? null)) : null);
    const lj2 = (((!(lj1 === null)) && (rtj === null)) ? xaBeWasmDmLoadJump((bmap.get(f1) ?? null)) : null);
    const rv = ("__wdm_" + al_str(nid));
    if ((!(sbm === null))) {
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, al_wrap((ni - nth(0n, sbm))), null), rv, nth(1n, sbm), nth(2n, sbm), nth(3n, sbm), nth(4n, sbm), tsrc),
        acc
      ));
    } else if ((!(t5m === null))) {
      const p0 = xaBeWasmGdKeepTail(
        insts,
        ni,
        nth(1n, tt),
        nth(2n, tt),
        nth(3n, tt),
        uc,
        xaBeWasmGdPrefixRev(insts, 0n, al_wrap((ni - 3n)), null)
      );
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(xaBeWasmDmMkBlk(b, p0, rv, nth(0n, t5m), nth(1n, t5m), nth(2n, t5m), null, tsrc), acc));
    } else if (((!(lj1 === null)) &&
      (!(rtj === null)) &&
      (nth(3n, rtj) === null) &&
      al_equal(nth(0n, rtj), "rt_b_vec_ref") &&
      (xaListLen(nth(1n, rtj)) === 2n) &&
      al_equal(xaAirVOpArg1(head(nth(1n, rtj))), nth(0n, lj1)) &&
      al_equal(nth(2n, rtj), nth(2n, lj1)) &&
      al_eq(xaAirVOpTag(nth(1n, nth(1n, rtj))), sym("var")) &&
      al_truthy((() => {
        const k = (icm.get(xaAirVOpArg1(nth(1n, nth(1n, rtj)))) ?? null);
        return (
          al_bool((!(k === null))) &&
          (al_bool((k >= 1n)) && al_equal(nth(1n, lj1), al_wrap((11n + al_wrap((8n * k))))))
        );
      })()))) {
      const k = (icm.get(xaAirVOpArg1(nth(1n, nth(1n, rtj)))) ?? null);
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, ni, null), rv, ((k === 1n) ? "rt_wasm_vref1" : "rt_b_vec_ref"), ((k === 1n) ? [head(nth(1n, rtj))] : nth(1n, rtj)), nth(2n, lj1), null, tsrc),
        acc
      ));
    } else if (((!(lj1 === null)) &&
      (!(lj2 === null)) &&
      al_equal(nth(0n, lj1), (s104m.get(cn) ?? null)) &&
      al_equal(nth(0n, lj2), nth(0n, lj1)) &&
      al_equal(nth(2n, lj1), nth(2n, lj2)) &&
      al_equal(nth(1n, lj1), 11n) &&
      al_equal(nth(1n, lj2), 3n))) {
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, ni, null), rv, "rt_wasm_vref0", [[sym("var"), nth(0n, lj1)]], nth(2n, lj1), null, tsrc),
        acc
      ));
    } else {
      return xaBeWasmDmPass1(blks, al_wrap((bi + 1n)), nb, bmap, uc, icm, s104m, vt, nid, cons(b, acc));
    }
  }
}

/** Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no remaining external uses. */
// local
function xaBeWasmDmPass2(blks: unknown, bi: unknown, nb: unknown, bmap: unknown, uc: unknown, vt: unknown, nid: unknown, acc: unknown): unknown {
  if ((bi >= nb)) {
    return [xaAirListToVec(reverse(acc)), vt, nid];
  } else {
    const b = xaAirVBlkAt(blks, bi);
    const insts = xaAirBlkInsts(b);
    const ni = xaAirVNinsts(insts);
    const tm = xaAirBlkTerm(b);
    const ta = (((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "br")) ? xaAirTermArgs(tm) : null);
    const hit = (
      ((ni >= 3n) &&
        (xaListLen(ta) === 3n) &&
        al_eq(xaAirVOpTag(nth(0n, ta)), sym("var")) &&
        (nth(2n, nth(1n, ta)) === null) &&
        (nth(2n, nth(2n, ta)) === null))
        ? (() => {
          const i0 = xaAirVInstAt(insts, al_wrap((ni - 3n)));
          const i1 = xaAirVInstAt(insts, al_wrap((ni - 2n)));
          const i2 = xaAirVInstAt(insts, al_wrap((ni - 1n)));
          const hv = xaBeWasmGdDst(i0);
          const sv = xaBeWasmGdDst(i1);
          const c1 = xaBeWasmGdDst(i2);
          const a0 = xaAirInstArgs(i0);
          const a1 = xaAirInstArgs(i1);
          const a2 = xaAirInstArgs(i2);
          const b104 = (bmap.get(nth(1n, nth(1n, ta))) ?? null);
          const braw = (bmap.get(nth(1n, nth(2n, ta))) ?? null);
          const j = (
            ((!(b104 === null)) &&
              (!(xaAirBlkTerm(b104) === null)) &&
              al_equal(al_str(xaAirTermOp(xaAirBlkTerm(b104))), "jump"))
              ? nth(1n, head(xaAirTermArgs(xaAirBlkTerm(b104))))
              : null
          );
          if ((al_truthy(hv) &&
            al_truthy(sv) &&
            al_truthy(c1) &&
            al_truthy(j) &&
            al_equal(xaAirVOpArg1(nth(0n, ta)), c1) &&
            al_equal((uc.get(hv) ?? null), 2n) &&
            al_equal((uc.get(sv) ?? null), 1n) &&
            al_equal((uc.get(c1) ?? null), 1n) &&
            al_equal(al_str(xaAirInstOp(i0)), "l.load") &&
            al_equal(xaAirVOpArg1(nth(0n, a0)), "i64") &&
            al_eq(xaAirVOpTag(nth(1n, a0)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(2n, a0)), -5n) &&
            al_equal(al_str(xaAirInstOp(i1)), "l.and") &&
            al_equal(xaAirVOpArg1(nth(0n, a1)), hv) &&
            al_equal(xaAirVOpArg1(nth(1n, a1)), 248n) &&
            al_equal(al_str(xaAirInstOp(i2)), "l.eq") &&
            al_equal(xaAirVOpArg1(nth(0n, a2)), sv) &&
            al_equal(xaAirVOpArg1(nth(1n, a2)), 104n) &&
            al_truthy(xaBeWasmDmVeclenArmsP(b104, braw, xaAirVOpArg1(nth(1n, a0)), hv, j, uc)))) {
            return cons(xaAirVOpArg1(nth(1n, a0)), j);
          } else {
            return null;
          }
        })()
        : null
    );
    if ((!(hit === null))) {
      const rv = ("__wdm_" + al_str(nid));
      return xaBeWasmDmPass2(blks, al_wrap((bi + 1n)), nb, bmap, uc, mapPut(vt, rv, [rv, "val", null]), al_wrap((nid + 1n)), cons(
        xaBeWasmDmMkBlk(b, xaBeWasmGdPrefixRev(insts, 0n, al_wrap((ni - 3n)), null), rv, "rt_b_vec_len", [[sym("var"), head(hit)]], tail(hit), null, xaAirTermSrc(tm)),
        acc
      ));
    } else {
      return xaBeWasmDmPass2(blks, al_wrap((bi + 1n)), nb, bmap, uc, vt, nid, cons(b, acc));
    }
  }
}

/** Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`. */
// local
function xaBeWasmDietDiamondsFns(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    const fn = head(fns);
    const blks0 = xaAirFnBlocks(fn);
    const nb = xaAirVNblks(blks0);
    return xaBeWasmDietDiamondsFns(tail(fns), cons(
      (
        (nb <= 1n)
          ? fn
          : (() => {
            const sc0 = xaBeWasmGdScanBlks(blks0, 0n, nb, new Map(), new Map());
            const dm0 = xaBeWasmDmScanBlks(blks0, 0n, nb, new Map(), new Map());
            const vt0 = (() => {
              const v = xaAirFnValtbl(fn);
              if ((v === null)) {
                return new Map();
              } else {
                return v;
              }
            })();
            const r1 = xaBeWasmDmPass1(blks0, 0n, nb, head(sc0), tail(sc0), head(dm0), tail(dm0), vt0, 0n, null);
            const sc1 = xaBeWasmGdScanBlks(nth(0n, r1), 0n, nb, new Map(), new Map());
            const r2 = xaBeWasmDmPass2(nth(0n, r1), 0n, nb, head(sc1), tail(sc1), nth(1n, r1), nth(2n, r1), null);
            return xaAirMkFn(
              xaAirFnName(fn),
              xaAirFnParams(fn),
              xaAirFnRets(fn),
              xaAirFnEffects(fn),
              xaAirFnCaps(fn),
              nth(0n, r2),
              nth(1n, r2),
              xaAirFnValord(fn),
              xaAirFnBlkidx(fn),
              xaAirFnAttrs(fn)
            );
          })()
      ),
      acc
    ));
  }
}

/** Apply flow-sensitive numeric `(f64 x)` specialization (and `--wasm-compact` diamond/guard/alloc outlining) across `lmod`. */
export function xaBeWasmSpecF64Mod(lmod: unknown, cmod: unknown, td: unknown): unknown {
  const tt = ((cmod === null) ? null : xaCmodTyptbl(cmod));
  const st0 = (((!(tt === null)) && al_truthy(xaCmodStrictTypesP(cmod))) ? head(tail(tt)) : null);
  const m1 = xaAirMkMod(
    xaAirModName(lmod),
    xaAirModData(lmod),
    xaBeWasmSpecF64Fns(xaAirModFuncs(lmod), cmod, st0, null),
    xaAirModAttrs(lmod)
  );
  const wo = ((td === null) ? null : nth(8n, td));
  if (((!(wo === null)) && (!((wo.get("compact") ?? null) === null)))) {
    const m2 = xaAirMkMod(
      xaAirModName(m1),
      xaAirModData(m1),
      xaBeWasmDietDiamondsFns(xaAirModFuncs(m1), null),
      xaAirModAttrs(m1)
    );
    return xaBeWasmDietGuardsMod(m2, xaAirBuildDataMapLoop(xaAirModData(m2), new Map()));
  } else {
    return m1;
  }
}

