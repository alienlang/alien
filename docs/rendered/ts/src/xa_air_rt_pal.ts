// [Alien pure view (ts) | 19 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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

/** Return the canonical PAL open-flag bit for the named flag (for cross-target translation). */
export function xaPalOpenFlagBit(name: unknown): unknown {
  if (al_equal(name, "rdonly")) {
    return 0n;
  } else if (al_equal(name, "wronly")) {
    return 1n;
  } else if (al_equal(name, "rdwr")) {
    return 2n;
  } else if (al_equal(name, "creat")) {
    return 4n;
  } else if (al_equal(name, "trunc")) {
    return 8n;
  } else if (al_equal(name, "append")) {
    return 16n;
  } else if (al_equal(name, "nonblock")) {
    return 32n;
  } else if (al_equal(name, "cloexec")) {
    return 64n;
  } else if (al_equal(name, "nofollow")) {
    return 128n;
  } else if (al_equal(name, "directory")) {
    return 256n;
  } else if (al_equal(name, "excl")) {
    return 512n;
  } else {
    return -1n;
  }
}

/** Build a list of n zero bytes tail-recursively for static zero-initialized AIR data buffers. */
export function xaAirRtPalZeros(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaAirRtPalZeros((n - 1n), cons(0n, acc));
  }
}

/** Tail-recursively flatten a list of routine lists into one list in declaration order. */
export function xaAirRtPalConcatRev(groups: unknown, acc: unknown): unknown {
  if ((groups === null)) {
    return acc;
  } else {
    return xaAirRtPalConcatRev(tail(groups), xaRevPrepend(head(groups), acc));
  }
}

/** Flatten PAL routine groups preserving declaration order. */
export function xaAirRtPalConcat(groups: unknown): unknown {
  return reverse(xaAirRtPalConcatRev(groups, null));
}

/**
 * Return static AIR data declarations for tracked perm slabs, --lib lifecycle and library-thread state, the Darwin
 * futex table, and FFI errors. Static zero-libc ELF builds never reference (or emit) the non-string PAL globals.
 */
export function xaAirRtPalData(): unknown {
  return [
    [sym("data"), "rt_perm_chunk_head", "raw", 0n],
    [sym("data"), "rt_lib_lifecycle_lock", "raw", 0n],
    [sym("data"), "rt_lib_init_state", "raw", 0n],
    [sym("data"), "rt_lib_err_active", "raw", 0n],
    [sym("data"), "rt_lib_init_owner", "raw", 0n],
    [sym("data"), "rt_lib_tc_count", "raw", 0n],
    [sym("data"), "rt_lib_tc_key", "raw", 0n],
    [sym("data"), "rt_lib_thr_live", "raw", 0n],
    [sym("data"), "rt_lib_stopping", "raw", 0n],
    [sym("data"), "rt_pool_stop", "raw", 0n],
    [sym("data"), "rt_lib_orphan_msgs", "raw", 0n],
    [sym("data"), "rt_has_fsgsbase", "raw", 0n],
    [sym("data"), "rt_lib_pool_thr", "bytes", xaAirRtPalZeros(128n, null)],
    [sym("data"), "rt_lib_init_errbuf", "bytes", xaAirRtPalZeros(256n, null)],
    [sym("data"), "rt_pal_futex_table", "bytes", xaAirRtPalZeros(8192n, null)],
    [sym("data"), "rt_d_sym_t", "string", "t"],
    [sym("data"), "rt_d_ffi_generic_err", "string", "Alien runtime error"],
    [sym("data"), "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"],
    [sym("data"), "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"],
    [sym("data"), "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"],
    [sym("data"), "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"],
    [sym("data"), "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"],
    [sym("data"), "rt_d_ffi_not_u8v_or_str", "string", "FFI: expected u8-vec or str\n"],
    [sym("data"), "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"],
    [sym("data"), "rt_d_lib_init_fail", "string", "alien_lib_init: initialization failed"],
    [
      sym("data"),
      "rt_d_lib_init_reent",
      "string",
      "alien_lib_init: re-entrant call during library initialization"
    ],
    [sym("data"), "rt_d_lib_attach_fail", "string", "alien_lib: thread TC attach failed"],
    [sym("data"), "rt_d_lib_stopping_msg", "string", "alien_lib: library is shutting down"],
    [sym("data"), "rt_d_lib_shutdown_msg", "string", "alien_lib: library has been shut down"]
  ];
}

/**
 * Collect every C symbol named by a call-ext form inside one PAL form tree (explicit worklist, zero recursion).
 * Untyped forms carry the symbol at index 1, the `-ty` variants at index 2 after the return type.
 */
export function xaAirRtPalExtNamesLoop(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const f = head(stk);
    const rest = tail(stk);
    if ((pairp(f) && symbolp(head(f)))) {
      const hd = al_str(head(f));
      const extP = (al_bool((al_len(hd) >= 8n)) && (al_equal(al_sub(hd, 0n, 8n), "call-ext") && pairp(tail(f))));
      const nm = ((!al_truthy(extP)) ? null : (stringp(nth(1n, f)) ? nth(1n, f) : ((pairp(tail(tail(f))) && stringp(nth(2n, f))) ? nth(2n, f) : null)));
      const acc2 = ((stringp(nm) && (xaAirRtPalStrInP(nm, acc) === null)) ? cons(nm, acc) : acc);
      return xaAirRtPalExtNamesLoop(xaRevPrepend(tail(f), rest), acc2);
    } else if (pairp(f)) {
      return xaAirRtPalExtNamesLoop(xaRevPrepend(f, rest), acc);
    } else {
      return xaAirRtPalExtNamesLoop(rest, acc);
    }
  }
}

/** Test whether string s occurs in the string list xs. */
export function xaAirRtPalStrInP(s: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaAirRtPalStrInP(s, tail(xs));
  }
}

/**
 * Return the deduplicated libc/libSystem symbols the runtime itself imports (every PAL call-ext target): the
 * complete set of legitimate non-user external references of a relocatable object, also reserved from export-c.
 */
export function xaAirRtPalImportNames(): unknown {
  return xaAirRtPalExtNamesLoop(xaAirRtPalRoutines(), null);
}

/** Return PAL flag translation, 4-class error normalization, and memory management routines. */
export function xaAirRtPalCoreRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_pal_init_fsgsbase",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("x86-64-linux"),
          [
            sym("let"),
            [[sym("hw2"), sym("i64"), [sym("call-ext-raw"), "getauxval", 0n, 26n]]],
            [
              sym("store-rel"),
              sym("i64"),
              [sym("i64->ptr"), [sym("sym-addr"), "rt_has_fsgsbase"]],
              0n,
              [sym("if"), [sym("!="), [sym("and"), sym("hw2"), 2n], 0n], 1n, 0n]
            ],
            [sym("ret")]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_map_open_flags",
      [[sym("pal_flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("out"), sym("i64"), [sym("and"), sym("pal_flags"), 3n]]],
        [
          sym("impl"),
          [
            sym("apple"),
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 4n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 512n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 8n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 1024n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 16n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 8n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 32n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 4n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 64n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 16777216n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 128n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 256n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 256n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 1048576n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 512n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 2048n]]
            ]
          ],
          [
            sym("aarch64"),
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 4n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 64n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 8n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 512n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 16n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 1024n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 32n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 2048n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 64n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 524288n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 128n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 32768n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 256n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 16384n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 512n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 128n]]
            ]
          ],
          [
            sym("portable"),
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 4n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 64n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 8n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 512n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 16n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 1024n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 32n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 2048n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 64n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 524288n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 128n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 131072n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 256n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 65536n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("pal_flags"), 512n], 0n],
              [sym("set!"), sym("out"), [sym("or"), sym("out"), 128n]]
            ]
          ]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_map_os_errno",
      [[sym("e"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [sym("if"), [sym("<="), sym("e"), 0n], [sym("ret"), 22n]],
          [sym("if"), [sym("=="), sym("e"), 11n], [sym("ret"), 35n]],
          [sym("if"), [sym("<"), sym("e"), 35n], [sym("ret"), sym("e")]],
          [sym("if"), [sym("=="), sym("e"), 35n], [sym("ret"), 11n]],
          [sym("if"), [sym("=="), sym("e"), 36n], [sym("ret"), 115n]],
          [sym("if"), [sym("=="), sym("e"), 37n], [sym("ret"), 114n]],
          [sym("if"), [sym("=="), sym("e"), 38n], [sym("ret"), 88n]],
          [sym("if"), [sym("=="), sym("e"), 39n], [sym("ret"), 89n]],
          [sym("if"), [sym("=="), sym("e"), 40n], [sym("ret"), 90n]],
          [sym("if"), [sym("=="), sym("e"), 41n], [sym("ret"), 91n]],
          [sym("if"), [sym("=="), sym("e"), 42n], [sym("ret"), 92n]],
          [sym("if"), [sym("=="), sym("e"), 43n], [sym("ret"), 93n]],
          [sym("if"), [sym("=="), sym("e"), 44n], [sym("ret"), 94n]],
          [sym("if"), [sym("=="), sym("e"), 45n], [sym("ret"), 95n]],
          [sym("if"), [sym("=="), sym("e"), 47n], [sym("ret"), 97n]],
          [sym("if"), [sym("=="), sym("e"), 48n], [sym("ret"), 98n]],
          [sym("if"), [sym("=="), sym("e"), 49n], [sym("ret"), 99n]],
          [sym("if"), [sym("=="), sym("e"), 50n], [sym("ret"), 100n]],
          [sym("if"), [sym("=="), sym("e"), 51n], [sym("ret"), 101n]],
          [sym("if"), [sym("=="), sym("e"), 52n], [sym("ret"), 102n]],
          [sym("if"), [sym("=="), sym("e"), 53n], [sym("ret"), 103n]],
          [sym("if"), [sym("=="), sym("e"), 54n], [sym("ret"), 104n]],
          [sym("if"), [sym("=="), sym("e"), 55n], [sym("ret"), 105n]],
          [sym("if"), [sym("=="), sym("e"), 56n], [sym("ret"), 106n]],
          [sym("if"), [sym("=="), sym("e"), 57n], [sym("ret"), 107n]],
          [sym("if"), [sym("=="), sym("e"), 58n], [sym("ret"), 108n]],
          [sym("if"), [sym("=="), sym("e"), 59n], [sym("ret"), 109n]],
          [sym("if"), [sym("=="), sym("e"), 60n], [sym("ret"), 110n]],
          [sym("if"), [sym("=="), sym("e"), 61n], [sym("ret"), 111n]],
          [sym("if"), [sym("=="), sym("e"), 62n], [sym("ret"), 40n]],
          [sym("if"), [sym("=="), sym("e"), 63n], [sym("ret"), 36n]],
          [sym("if"), [sym("=="), sym("e"), 64n], [sym("ret"), 112n]],
          [sym("if"), [sym("=="), sym("e"), 65n], [sym("ret"), 113n]],
          [sym("if"), [sym("=="), sym("e"), 66n], [sym("ret"), 39n]],
          [sym("if"), [sym("=="), sym("e"), 69n], [sym("ret"), 122n]],
          [sym("if"), [sym("=="), sym("e"), 70n], [sym("ret"), 116n]],
          [sym("if"), [sym("=="), sym("e"), 77n], [sym("ret"), 37n]],
          [sym("if"), [sym("=="), sym("e"), 78n], [sym("ret"), 38n]],
          [sym("if"), [sym("=="), sym("e"), 84n], [sym("ret"), 75n]],
          [sym("if"), [sym("=="), sym("e"), 89n], [sym("ret"), 125n]],
          [sym("if"), [sym("=="), sym("e"), 90n], [sym("ret"), 43n]],
          [sym("if"), [sym("=="), sym("e"), 91n], [sym("ret"), 42n]],
          [sym("if"), [sym("=="), sym("e"), 92n], [sym("ret"), 84n]],
          [sym("if"), [sym("=="), sym("e"), 94n], [sym("ret"), 74n]],
          [sym("if"), [sym("=="), sym("e"), 96n], [sym("ret"), 61n]],
          [sym("if"), [sym("=="), sym("e"), 100n], [sym("ret"), 71n]],
          [sym("if"), [sym("=="), sym("e"), 101n], [sym("ret"), 62n]],
          [sym("if"), [sym("=="), sym("e"), 102n], [sym("ret"), 95n]],
          [sym("ret"), 5n]
        ],
        [sym("portable"), [sym("ret"), [sym("if"), [sym("<="), sym("e"), 0n], 22n, sym("e")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_neg_errno",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__error", 0n]]],
            [sym("if"), [sym("=="), sym("ep"), 0n], [sym("ret"), -22n]],
            [
              sym("let"),
              [
                [
                  sym("e"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0n]]
                ]
              ],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
          ]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__errno", 0n]]],
            [sym("if"), [sym("=="), sym("ep"), 0n], [sym("ret"), -22n]],
            [
              sym("let"),
              [
                [
                  sym("e"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0n]]
                ]
              ],
              [sym("ret"), [sym("-"), 0n, [sym("if"), [sym("<="), sym("e"), 0n], 22n, sym("e")]]]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), -22n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_neg_errno_raw",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__error", 0n]]],
            [sym("if"), [sym("=="), sym("ep"), 0n], [sym("ret"), -22n]],
            [
              sym("let"),
              [
                [
                  sym("e"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0n]]
                ]
              ],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
          ]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__errno", 0n]]],
            [sym("if"), [sym("=="), sym("ep"), 0n], [sym("ret"), -22n]],
            [
              sym("let"),
              [
                [
                  sym("e"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0n]]
                ]
              ],
              [sym("ret"), [sym("-"), 0n, [sym("if"), [sym("<="), sym("e"), 0n], 22n, sym("e")]]]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), -22n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mmap_anon",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0n, 0n, sym("sz"), 3n, 4098n, -1n, 0n]]],
            [sym("if"), [sym("=="), sym("m"), -1n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("m")]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("sz"), 3n, 34n, -1n, 0n]]],
            [sym("ret"), sym("m")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mmap_anon_raw",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0n, 0n, sym("sz"), 3n, 4098n, -1n, 0n]]],
            [sym("if"), [sym("=="), sym("m"), -1n], [sym("tailcall"), "rt_pal_neg_errno_raw"]],
            [sym("ret"), sym("m")]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0n, sym("sz"), 3n, 34n, -1n, 0n]]],
            [sym("ret"), sym("m")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_munmap",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "munmap", 0n, sym("addr"), sym("sz")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("munmap"), sym("addr"), sym("sz")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_munmap_raw",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "munmap", 0n, sym("addr"), sym("sz")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno_raw"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("munmap"), sym("addr"), sym("sz")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mprotect",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")], [sym("prot"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "mprotect", 0n, sym("addr"), sym("sz"), sym("prot")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("mprotect"), sym("addr"), sym("sz"), sym("prot")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_madvise",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")], [sym("advice"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("apple"), [sym("ret"), 0n]],
        [sym("windows"), [sym("ret"), 0n]],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("madvise"), sym("addr"), sym("sz"), sym("advice")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mmap_file_ro",
      [[sym("fd"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0n, 0n, sym("sz"), 1n, 2n, sym("fd"), 0n]]],
            [sym("if"), [sym("=="), sym("m"), -1n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("m")]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("mmap"), 0n, sym("sz"), 1n, 2n, sym("fd"), 0n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_jit_wx",
      [[sym("write_p"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let"),
            [[sym("prot_on"), sym("i64"), [sym("if"), [sym("!="), sym("write_p"), 0n], 0n, 1n]]],
            [sym("call-ext-raw-void"), "pthread_jit_write_protect_np", 0n, sym("prot_on")]
          ]
        ],
        [sym("ios"), [sym("ret")]],
        [sym("ios-sim"), [sym("ret")]],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_jit_alloc",
      [[sym("sz"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0n, 0n, sym("sz"), 7n, 6146n, -1n, 0n]]],
            [sym("if"), [sym("=="), sym("m"), -1n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("m")]
          ]
        ],
        [sym("ios"), [sym("ret"), -38n]],
        [sym("ios-sim"), [sym("ret"), -38n]],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("mmap"), 0n, sym("sz"), 7n, 34n, -1n, 0n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_jit_write_protect",
      [[sym("write_p"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let"),
            [[sym("prot_on"), sym("i64"), [sym("if"), [sym("!="), sym("write_p"), 0n], 0n, 1n]]],
            [sym("call-ext-raw-void"), "pthread_jit_write_protect_np", 0n, sym("prot_on")]
          ]
        ],
        [sym("ios"), [sym("ret")]],
        [sym("ios-sim"), [sym("ret")]],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_jit_icache_invalidate",
      [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("darwin"), [sym("call-ext-raw-void"), "sys_icache_invalidate", 0n, sym("addr"), sym("sz")]],
        [sym("ios"), [sym("ret")]],
        [sym("ios-sim"), [sym("ret")]],
        [sym("portable"), [sym("ret")]]
      ]
    ]
  ];
}

/** Return PAL file, filesystem, time, RNG, and process routines. */
export function xaAirRtPalFsRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_pal_open",
      [[sym("path"), sym("i64")], [sym("pal_flags"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("os_fl"), sym("i64"), [sym("call"), "rt_pal_map_open_flags", sym("pal_flags")]]],
        [
          sym("impl"),
          [
            sym("apple"),
            [
              sym("let"),
              [
                [
                  sym("fd"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "open", 2n, sym("path"), sym("os_fl"), sym("mode")]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("fd"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), sym("fd")]
            ]
          ],
          [
            sym("portable"),
            [sym("ret"), [sym("sys"), sym("openat"), -100n, sym("path"), sym("os_fl"), sym("mode")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_close",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "close", 0n, sym("fd")]]]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("close"), sym("fd")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_read",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "read", 0n, sym("fd"), sym("buf"), sym("n")]]],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), sym("n")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_write",
      [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "write", 0n, sym("fd"), sym("buf"), sym("n")]]],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("write"), sym("fd"), sym("buf"), sym("n")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_stat",
      [[sym("path"), sym("i64")], [sym("nofollow"), sym("i64")], [sym("out_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("sb_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 160n]]],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("nofollow"), 0n],
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "lstat", 0n, sym("path"), sym("sb_i")]]
                  ],
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "stat", 0n, sym("path"), sym("sb_i")]]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let*"),
              [
                [sym("sbp"), sym("ptr"), [sym("i64->ptr"), sym("sb_i")]],
                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]],
                [sym("sdev"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sbp"), 0n]]]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                0n,
                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sbp"), 4n]]
              ],
              [sym("store"), sym("i32"), sym("out"), 4n, [sym("trunc"), sym("i32"), 0n]],
              [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("sbp"), 96n]],
              [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("sbp"), 48n]],
              [sym("store"), sym("i64"), sym("out"), 24n, [sym("load"), sym("i64"), sym("sbp"), 56n]],
              [sym("store"), sym("i64"), sym("out"), 32n, [sym("load"), sym("i64"), sym("sbp"), 8n]],
              [
                sym("store"),
                sym("i64"),
                sym("out"),
                40n,
                [
                  sym("or"),
                  [sym("shl"), [sym("and"), [sym("shr"), sym("sdev"), 24n], 255n], 32n],
                  [sym("and"), sym("sdev"), 16777215n]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("tmp"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_path", sym("path"), sym("nofollow"), sym("tmp")]]
            ],
            [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret"), sym("rc")]],
            [
              sym("let"),
              [[sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                0n,
                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("tmp"), 0n]]
              ],
              [sym("store"), sym("i32"), sym("out"), 4n, [sym("trunc"), sym("i32"), 0n]],
              [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("tmp"), 8n]],
              [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("tmp"), 16n]],
              [sym("store"), sym("i64"), sym("out"), 24n, 0n],
              [sym("store"), sym("i64"), sym("out"), 32n, [sym("load"), sym("i64"), sym("tmp"), 24n]],
              [sym("store"), sym("i64"), sym("out"), 40n, [sym("load"), sym("i64"), sym("tmp"), 32n]],
              [sym("ret"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_fstat",
      [[sym("fd"), sym("i64")], [sym("out_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("sb_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 160n]]],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fstat", 0n, sym("fd"), sym("sb_i")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let*"),
              [
                [sym("sbp"), sym("ptr"), [sym("i64->ptr"), sym("sb_i")]],
                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]],
                [sym("sdev"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sbp"), 0n]]]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                0n,
                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sbp"), 4n]]
              ],
              [sym("store"), sym("i32"), sym("out"), 4n, [sym("trunc"), sym("i32"), 0n]],
              [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("sbp"), 96n]],
              [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("sbp"), 48n]],
              [sym("store"), sym("i64"), sym("out"), 24n, [sym("load"), sym("i64"), sym("sbp"), 56n]],
              [sym("store"), sym("i64"), sym("out"), 32n, [sym("load"), sym("i64"), sym("sbp"), 8n]],
              [
                sym("store"),
                sym("i64"),
                sym("out"),
                40n,
                [
                  sym("or"),
                  [sym("shl"), [sym("and"), [sym("shr"), sym("sdev"), 24n], 255n], 32n],
                  [sym("and"), sym("sdev"), 16777215n]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("tmp"), sym("ptr"), [sym("alloca"), 48n]],
              [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("tmp")]]
            ],
            [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret"), sym("rc")]],
            [
              sym("let"),
              [[sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                0n,
                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("tmp"), 0n]]
              ],
              [sym("store"), sym("i32"), sym("out"), 4n, [sym("trunc"), sym("i32"), 0n]],
              [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("tmp"), 8n]],
              [sym("store"), sym("i64"), sym("out"), 16n, [sym("load"), sym("i64"), sym("tmp"), 16n]],
              [sym("store"), sym("i64"), sym("out"), 24n, 0n],
              [sym("store"), sym("i64"), sym("out"), 32n, [sym("load"), sym("i64"), sym("tmp"), 24n]],
              [sym("store"), sym("i64"), sym("out"), 40n, [sym("load"), sym("i64"), sym("tmp"), 32n]],
              [sym("ret"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_mkdir",
      [[sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "mkdir", 0n, sym("path"), sym("mode")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("mkdirat"), -100n, sym("path"), sym("mode")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_unlink",
      [[sym("path"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "unlink", 0n, sym("path")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("unlinkat"), -100n, sym("path"), 0n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_rename",
      [[sym("src"), sym("i64")], [sym("dst"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "rename", 0n, sym("src"), sym("dst")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("renameat"), -100n, sym("src"), -100n, sym("dst")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_readlink",
      [[sym("path"), sym("i64")], [sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [sym("call-ext-raw"), "readlink", 0n, sym("path"), sym("buf"), sym("buflen")]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("readlinkat"), -100n, sym("path"), sym("buf"), sym("buflen")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getcwd",
      [[sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("p"), sym("i64"), [sym("call-ext-raw"), "getcwd", 0n, sym("buf"), sym("buflen")]]],
            [sym("if"), [sym("=="), sym("p"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let"),
              [[sym("n"), sym("i64"), 0n]],
              [
                sym("while"),
                [
                  sym("and"),
                  [sym("<"), sym("n"), sym("buflen")],
                  [
                    sym("!="),
                    [
                      sym("zext"),
                      sym("i64"),
                      [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("n")]], 0n]
                    ],
                    0n
                  ]
                ],
                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
              ],
              [sym("ret"), [sym("+"), sym("n"), 1n]]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("getcwd"), sym("buf"), sym("buflen")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_chmod",
      [[sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "chmod", 0n, sym("path"), sym("mode")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("fchmodat"), -100n, sym("path"), sym("mode"), 0n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_fcntl_nonblock",
      [[sym("fd"), sym("i64")], [sym("on"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("fl"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2n, sym("fd"), 3n]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("fl"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let*"),
              [
                [
                  sym("nfl"),
                  sym("i64"),
                  [sym("if"), [sym("!="), sym("on"), 0n], [sym("or"), sym("fl"), 4n], [sym("and"), sym("fl"), -5n]]
                ],
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2n, sym("fd"), 4n, sym("nfl")]]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("fl"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 3n, 0n]]],
            [sym("if"), [sym("<"), sym("fl"), 0n], [sym("ret"), sym("fl")]],
            [
              sym("let"),
              [
                [
                  sym("nfl"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("!="), sym("on"), 0n],
                    [sym("or"), sym("fl"), 2048n],
                    [sym("and"), sym("fl"), -2049n]
                  ]
                ]
              ],
              [sym("ret"), [sym("sys"), sym("fcntl"), sym("fd"), 4n, sym("nfl")]]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_fcntl_cloexec",
      [[sym("fd"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2n, sym("fd"), 2n, 1n]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("fcntl"), sym("fd"), 2n, 1n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_clock_ns",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "clock_gettime", 0n, 6n, sym("ts_i")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), 0n]],
            [
              sym("let"),
              [[sym("ts"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
              [
                sym("ret"),
                [
                  sym("+"),
                  [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0n], 1000000000n],
                  [sym("load"), sym("i64"), sym("ts"), 8n]
                ]
              ]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("ts"), sym("ptr"), [sym("alloca"), 16n]],
              [sym("_rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1n, [sym("ptr->i64"), sym("ts")]]]
            ],
            [
              sym("ret"),
              [
                sym("+"),
                [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0n], 1000000000n],
                [sym("load"), sym("i64"), sym("ts"), 8n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_nanosleep",
      [[sym("ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("<="), sym("ns"), 0n], [sym("ret"), 0n]],
      [
        sym("let*"),
        [
          [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
          [sym("ts"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
        ],
        [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("ns"), 1000000000n]],
        [sym("store"), sym("i64"), sym("ts"), 8n, [sym("srem"), sym("ns"), 1000000000n]],
        [
          sym("impl"),
          [
            sym("apple"),
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "nanosleep", 0n, sym("ts_i"), 0n]]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), 0n]
            ]
          ],
          [sym("portable"), [sym("ret"), [sym("sys"), sym("nanosleep"), sym("ts_i"), 0n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getrandom",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [sym("call-ext-raw-void"), "arc4random_buf", 0n, sym("buf"), sym("n")],
          [sym("ret"), sym("n")]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("getrandom"), sym("buf"), sym("n"), 0n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_exit",
      [[sym("code"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("apple"), [sym("call-ext-raw-void"), "_exit", 0n, sym("code")]],
        [sym("portable"), [sym("sys-void"), sym("exit_group"), sym("code")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_pipe",
      [[sym("fds_ptr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pipe", 0n, sym("fds_ptr")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let"),
              [
                [
                  sym("rfd"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds_ptr")], 0n]]
                ],
                [
                  sym("wfd"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds_ptr")], 4n]]
                ]
              ],
              [sym("call-void"), "rt_pal_fcntl_cloexec", sym("rfd")],
              [sym("call-void"), "rt_pal_fcntl_cloexec", sym("wfd")],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("pipe2"), sym("fds_ptr"), 524288n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_self_exe",
      [[sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let"),
            [[sym("sz_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), sym("sz_i")],
              0n,
              [sym("trunc"), sym("i32"), sym("buflen")]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "_NSGetExecutablePath", 0n, sym("buf"), sym("sz_i")]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("!="), sym("rc"), 0n], [sym("ret"), -34n]],
              [
                sym("let"),
                [[sym("n"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [
                    sym("and"),
                    [sym("<"), sym("n"), sym("buflen")],
                    [
                      sym("!="),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("n")]], 0n]
                      ],
                      0n
                    ]
                  ],
                  [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
                ],
                [sym("ret"), sym("n")]
              ]
            ]
          ]
        ],
        [sym("ios"), [sym("ret"), -38n]],
        [sym("ios-sim"), [sym("ret"), -38n]],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_dir_list",
      [[sym("path_cstr"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("dirp"), sym("i64"), [sym("call-ext-raw"), "opendir", 0n, sym("path_cstr")]]],
            [sym("if"), [sym("=="), sym("dirp"), 0n], [sym("ret"), [null]]],
            [
              sym("let"),
              [
                [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0n, 65536n, 3n, 34n, -1n, 0n]],
                [sym("cap"), sym("i64"), 65536n],
                [sym("used"), sym("i64"), 0n],
                [sym("oom"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("or"), [sym("<="), sym("buf"), 0n], [sym("u>"), sym("buf"), -4096n]],
                [
                  sym("progn"),
                  [sym("call-ext-raw-void"), "closedir", 0n, sym("dirp")],
                  [sym("call-void"), "rt_gc_oom"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("while"),
                [sym("=="), 1n, 1n],
                [
                  sym("let"),
                  [[sym("ent"), sym("i64"), [sym("call-ext-raw"), "readdir", 0n, sym("dirp")]]],
                  [sym("if"), [sym("=="), sym("ent"), 0n], [sym("break")]],
                  [
                    sym("let*"),
                    [
                      [
                        sym("namlen"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("ent")], 18n]]
                      ],
                      [sym("name_p"), sym("i64"), [sym("+"), sym("ent"), 21n]],
                      [sym("skip"), sym("i64"), 0n]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("namlen"), 1n],
                      [
                        sym("if"),
                        [
                          sym("=="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0n]],
                          46n
                        ],
                        [sym("set!"), sym("skip"), 1n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("namlen"), 2n],
                      [
                        sym("if"),
                        [
                          sym("and"),
                          [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0n]],
                            46n
                          ],
                          [
                            sym("=="),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 1n]],
                            46n
                          ]
                        ],
                        [sym("set!"), sym("skip"), 1n]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("=="), sym("skip"), 0n],
                      [
                        sym("progn"),
                        [
                          sym("if"),
                          [sym("u>"), [sym("+"), [sym("+"), sym("used"), sym("namlen")], 2n], sym("cap")],
                          [
                            sym("let"),
                            [
                              [
                                sym("nb"),
                                sym("i64"),
                                [sym("sys"), sym("mmap"), 0n, [sym("shl"), sym("cap"), 1n], 3n, 34n, -1n, 0n]
                              ]
                            ],
                            [
                              sym("if"),
                              [sym("or"), [sym("<="), sym("nb"), 0n], [sym("u>"), sym("nb"), -4096n]],
                              [sym("progn"), [sym("set!"), sym("oom"), 1n], [sym("break")]]
                            ],
                            [sym("memcpy"), [sym("i64->ptr"), sym("nb")], [sym("i64->ptr"), sym("buf")], sym("used")],
                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            [sym("set!"), sym("buf"), sym("nb")],
                            [sym("set!"), sym("cap"), [sym("shl"), sym("cap"), 1n]]
                          ]
                        ],
                        [
                          sym("store"),
                          sym("i16"),
                          [sym("i64->ptr"), [sym("+"), sym("buf"), sym("used")]],
                          0n,
                          [sym("trunc"), sym("i16"), sym("namlen")]
                        ],
                        [
                          sym("if"),
                          [sym(">"), sym("namlen"), 0n],
                          [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("buf"), sym("used")], 2n]],
                            [sym("i64->ptr"), sym("name_p")],
                            sym("namlen")
                          ]
                        ],
                        [sym("set!"), sym("used"), [sym("+"), [sym("+"), sym("used"), sym("namlen")], 2n]]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-ext-raw-void"), "closedir", 0n, sym("dirp")],
              [
                sym("if"),
                [sym("!="), sym("oom"), 0n],
                [
                  sym("progn"),
                  [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                  [sym("call-void"), "rt_gc_oom"],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [
                  [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                  [sym("acc"), sym("val"), [null]],
                  [sym("off"), sym("i64"), 0n]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, sym("buf")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, sym("cap")],
                [
                  sym("while"),
                  [sym("<"), sym("off"), sym("used")],
                  [
                    sym("let*"),
                    [
                      [
                        sym("nl"),
                        sym("i64"),
                        [
                          sym("zext"),
                          sym("i64"),
                          [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("off")]], 0n]
                        ]
                      ],
                      [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("nl")]],
                      [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2n], 16n]]
                    ],
                    [
                      sym("if"),
                      [sym(">"), sym("nl"), 0n],
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), sym("dst")],
                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("buf"), sym("off")], 2n]],
                        sym("nl")
                      ]
                    ],
                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]],
                    [sym("set!"), sym("off"), [sym("+"), [sym("+"), sym("off"), sym("nl")], 2n]]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88n]], 0n, 0n],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312n]], 0n, 0n],
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                [sym("ret"), sym("acc")]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), [null]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_posix_spawn",
      [
        [sym("pid_out"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("file_actions"), sym("i64")],
        [sym("attrp"), sym("i64")],
        [sym("argv"), sym("i64")],
        [sym("envp"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("call-ext-raw"),
                      "posix_spawn",
                      0n,
                      sym("pid_out"),
                      sym("path"),
                      sym("file_actions"),
                      sym("attrp"),
                      sym("argv"),
                      sym("envp")
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("rc"), 0n],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc")]]]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [sym("ios"), [sym("ret"), -38n]],
        [sym("ios-sim"), [sym("ret"), -38n]],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_spawn_exec",
      [
        [sym("path"), sym("i64")],
        [sym("argv"), sym("i64")],
        [sym("envp"), sym("i64")],
        [sym("in_fd"), sym("i64")],
        [sym("out_fd"), sym("i64")],
        [sym("err_fd"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let*"),
            [
              [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("fa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("sigset_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("pid_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [
                sym("rc1"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "posix_spawnattr_init", 0n, sym("attr_i")]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("rc1"), 0n],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
            ],
            [sym("call-ext-raw-void"), "posix_spawnattr_setflags", 0n, sym("attr_i"), 16388n],
            [
              sym("store"),
              sym("i32"),
              [sym("i64->ptr"), sym("sigset_i")],
              0n,
              [sym("trunc"), sym("i32"), 16781312n]
            ],
            [sym("call-ext-raw-void"), "posix_spawnattr_setsigdefault", 0n, sym("attr_i"), sym("sigset_i")],
            [
              sym("let"),
              [
                [
                  sym("rc2"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "posix_spawn_file_actions_init", 0n, sym("fa_i")]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc2"), 0n],
                [
                  sym("progn"),
                  [sym("call-ext-raw-void"), "posix_spawnattr_destroy", 0n, sym("attr_i")],
                  [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("in_fd"), 0n], [sym("!="), sym("in_fd"), 0n]],
                [sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0n, sym("fa_i"), sym("in_fd"), 0n],
                [sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0n, sym("fa_i"), 0n]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("out_fd"), 0n], [sym("!="), sym("out_fd"), 1n]],
                [sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0n, sym("fa_i"), sym("out_fd"), 1n],
                [sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0n, sym("fa_i"), 1n]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("err_fd"), 0n], [sym("!="), sym("err_fd"), 2n]],
                [sym("call-ext-raw-void"), "posix_spawn_file_actions_adddup2", 0n, sym("fa_i"), sym("err_fd"), 2n],
                [sym("call-ext-raw-void"), "posix_spawn_file_actions_addinherit_np", 0n, sym("fa_i"), 2n]
              ],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pid_i")], 0n, [sym("trunc"), sym("i32"), 0n]],
              [
                sym("let"),
                [
                  [
                    sym("rc3"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [
                        sym("trunc"),
                        sym("i32"),
                        [
                          sym("call-ext-raw"),
                          "posix_spawn",
                          0n,
                          sym("pid_i"),
                          sym("path"),
                          sym("fa_i"),
                          sym("attr_i"),
                          sym("argv"),
                          [
                            sym("if"),
                            [sym("!="), sym("envp"), 0n],
                            sym("envp"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("call-ext-raw"), "_NSGetEnviron", 0n]], 0n]
                          ]
                        ]
                      ]
                    ]
                  ]
                ],
                [sym("call-ext-raw-void"), "posix_spawn_file_actions_destroy", 0n, sym("fa_i")],
                [sym("call-ext-raw-void"), "posix_spawnattr_destroy", 0n, sym("attr_i")],
                [
                  sym("if"),
                  [sym("!="), sym("rc3"), 0n],
                  [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                ],
                [
                  sym("ret"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("pid_i")], 0n]]
                ]
              ]
            ]
          ]
        ],
        [sym("ios"), [sym("ret"), -38n]],
        [sym("ios-sim"), [sym("ret"), -38n]],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_spawn_exec_search",
      [
        [sym("cmd"), sym("i64")],
        [sym("argv"), sym("i64")],
        [sym("envp"), sym("i64")],
        [sym("in_fd"), sym("i64")],
        [sym("out_fd"), sym("i64")],
        [sym("err_fd"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("darwin"),
          [
            sym("let"),
            [
              [sym("clen"), sym("i64"), 0n],
              [sym("has_slash"), sym("i64"), 0n],
              [sym("pid"), sym("i64"), -2n],
              [sym("k"), sym("i64"), 0n],
              [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512n]]],
              [sym("st_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 160n]]]
            ],
            [
              sym("while"),
              [sym("<"), sym("clen"), 4096n],
              [
                sym("let"),
                [
                  [
                    sym("c"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd")], sym("clen")]]
                  ]
                ],
                [sym("if"), [sym("=="), sym("c"), 0n], [sym("break")]],
                [sym("if"), [sym("=="), sym("c"), 47n], [sym("set!"), sym("has_slash"), 1n]]
              ],
              [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1n]]
            ],
            [sym("if"), [sym("=="), sym("clen"), 0n], [sym("ret"), -2n]],
            [
              sym("if"),
              [sym("!="), sym("has_slash"), 0n],
              [
                sym("tailcall"),
                "rt_pal_spawn_exec",
                sym("cmd"),
                sym("argv"),
                sym("envp"),
                sym("in_fd"),
                sym("out_fd"),
                sym("err_fd")
              ]
            ],
            [sym("if"), [sym(">="), sym("clen"), 480n], [sym("ret"), -36n]],
            [
              sym("while"),
              [sym("<"), sym("k"), 3n],
              [
                sym("let*"),
                [
                  [
                    sym("pv"),
                    sym("val"),
                    [
                      sym("if"),
                      [sym("=="), sym("k"), 0n],
                      [sym("data"), "rt_d_w1s_usrbin"],
                      [
                        sym("if"),
                        [sym("=="), sym("k"), 1n],
                        [sym("data"), "rt_d_w1s_bin"],
                        [sym("data"), "rt_d_w1s_usrlocbin"]
                      ]
                    ]
                  ],
                  [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("pv")], 2n]],
                  [sym("pl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8n]]
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("pbuf")],
                  [sym("i64->ptr"), [sym("+"), sym("po"), 16n]],
                  sym("pl")
                ],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("pbuf"), sym("pl")]],
                  [sym("i64->ptr"), sym("cmd")],
                  [sym("+"), sym("clen"), 1n]
                ],
                [
                  sym("if"),
                  [
                    sym("=="),
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "stat", 0n, sym("pbuf"), sym("st_buf")]]
                    ],
                    0n
                  ],
                  [
                    sym("progn"),
                    [
                      sym("set!"),
                      sym("pid"),
                      [
                        sym("call"),
                        "rt_pal_spawn_exec",
                        sym("pbuf"),
                        sym("argv"),
                        sym("envp"),
                        sym("in_fd"),
                        sym("out_fd"),
                        sym("err_fd")
                      ]
                    ],
                    [sym("break")]
                  ]
                ]
              ],
              [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
            ],
            [sym("ret"), sym("pid")]
          ]
        ],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ]
  ];
}

/** Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines. */
export function xaAirRtPalSyncNetRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_pal_thread_spawn",
      [[sym("fn_ptr"), sym("i64")], [sym("arg"), sym("i64")], [sym("out_tid"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "pthread_create", 0n, sym("out_tid"), 0n, sym("fn_ptr"), sym("arg")]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("rc"), 0n],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc")]]]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [sym("call"), "rt_clone_thread", sym("fn_ptr"), sym("arg"), sym("out_tid"), 0n]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), sym("rc")]],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_spawn_thread",
      [
        [sym("entry"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("sbase"), sym("i64")],
        [sym("ssz"), sym("i64")],
        [sym("tc"), sym("i64")],
        [sym("counted"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("tailcall"),
            "rt_clone_thread",
            sym("entry"),
            sym("arg"),
            [sym("+"), sym("sbase"), [sym("-"), sym("ssz"), 16n]],
            sym("tc")
          ]
        ],
        [
          sym("linux"),
          [
            sym("let*"),
            [
              [sym("desc"), sym("i64"), [sym("+"), sym("sbase"), [sym("-"), sym("ssz"), 64n]]],
              [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("desc")]],
              [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
              [sym("hout_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]
            ],
            [sym("store"), sym("i64"), sym("dp"), 0n, sym("entry")],
            [sym("store"), sym("i64"), sym("dp"), 8n, sym("arg")],
            [sym("store"), sym("i64"), sym("dp"), 16n, sym("tc")],
            [sym("store"), sym("i64"), sym("dp"), 24n, [sym("tc-load"), sym("ffi-host-gs")]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0n, 0n],
            [
              sym("let"),
              [
                [
                  sym("arc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_attr_init", 0n, sym("attr_i")]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("arc"), 0n],
                [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("arc")]]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("src"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [
                        sym("call-ext-raw"),
                        "pthread_attr_setstack",
                        0n,
                        sym("attr_i"),
                        [sym("+"), sym("sbase"), 4096n],
                        [sym("-"), sym("ssz"), 4160n]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("src"), 0n],
                [
                  sym("progn"),
                  [sym("call-ext-raw-void"), "pthread_attr_destroy", 0n, sym("attr_i")],
                  [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("src")]]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("counted"), 0n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, 1n]
            ],
            [
              sym("let"),
              [
                [
                  sym("crc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [
                        sym("call-ext-raw"),
                        "pthread_create",
                        0n,
                        sym("hout_i"),
                        sym("attr_i"),
                        [sym("sym-addr"), "rt_thr_pthread_start"],
                        sym("desc")
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-ext-raw-void"), "pthread_attr_destroy", 0n, sym("attr_i")],
              [
                sym("if"),
                [sym("!="), sym("crc"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("!="), sym("counted"), 0n],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n]
                  ],
                  [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("crc")]]]
                ]
              ],
              [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0n]]
            ]
          ]
        ],
        [
          sym("android"),
          [
            sym("let*"),
            [
              [sym("hout_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
              [
                sym("lib_p"),
                sym("i64"),
                [
                  sym("if"),
                  [
                    sym("and"),
                    [sym("!="), sym("counted"), 0n],
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
                      0n
                    ]
                  ],
                  1n,
                  0n
                ]
              ],
              [sym("rc"), sym("i64"), 0n]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0n, 0n],
            [
              sym("set!"),
              sym("rc"),
              [
                sym("call"),
                "rt_pal_thread_spawn_tc_opts",
                sym("entry"),
                sym("arg"),
                sym("tc"),
                sym("hout_i"),
                sym("lib_p"),
                sym("lib_p")
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("ret"), sym("rc")]],
            [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hout_i")], 0n]]
          ]
        ],
        [
          sym("portable"),
          [
            sym("tailcall"),
            "rt_clone_thread",
            sym("entry"),
            sym("arg"),
            [sym("+"), sym("sbase"), [sym("-"), sym("ssz"), 16n]],
            sym("tc")
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_thread_handle",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), [sym("sys"), sym("gettid")]]],
        [sym("linux"), [sym("ret"), [sym("call-ext-raw"), "pthread_self", 0n]]],
        [
          sym("apple"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              0n
            ],
            [sym("ret"), [sym("or"), [sym("call-ext-raw"), "pthread_self", 0n], [sym("shl"), 1n, 63n]]]
          ],
          [sym("ret"), 0n]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              0n
            ],
            [sym("ret"), [sym("or"), [sym("call-ext-raw"), "pthread_self", 0n], [sym("shl"), 1n, 63n]]]
          ],
          [sym("ret"), 0n]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("gettid")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_thread_tryjoin",
      [[sym("h"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("linux"),
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("sext"),
                sym("i64"),
                [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_tryjoin_np", 0n, sym("h"), 0n]]
              ],
              0n
            ],
            [sym("ret"), 1n]
          ],
          [sym("ret"), 0n]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_thread_join",
      [[sym("h"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [sym("if"), [sym("!="), sym("h"), 0n], [sym("call-ext-raw-void"), "pthread_join", 0n, sym("h"), 0n]],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [sym("<"), sym("h"), 0n],
            [
              sym("progn"),
              [sym("call-ext-raw-void"), "pthread_join", 0n, [sym("and"), sym("h"), 9223372036854775807n], 0n],
              [sym("ret")]
            ]
          ],
          [sym("if"), [sym("!="), sym("h"), 0n], [sym("call-ext-raw-void"), "pthread_join", 0n, sym("h"), 0n]],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("if"),
            [sym("<"), sym("h"), 0n],
            [sym("call-ext-raw-void"), "pthread_join", 0n, [sym("and"), sym("h"), 9223372036854775807n], 0n]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_pthread_trampoline_prep",
      [[sym("pkt"), sym("i64")], [sym("out_buf"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]],
              [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]],
              [sym("entry_fn"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0n]],
              [sym("arg"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]],
              [sym("tc"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]]
            ],
            [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
            [sym("store"), sym("i64"), sym("op"), 0n, sym("entry_fn")],
            [sym("store"), sym("i64"), sym("op"), 8n, sym("arg")],
            [sym("store"), sym("i64"), sym("op"), 16n, sym("tc")],
            [sym("store"), sym("i64"), sym("op"), 24n, 0n],
            [
              sym("let"),
              [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n, sym("slim")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072n]], 0n, 1n],
            [
              sym("if"),
              [
                sym("=="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
                1n
              ],
              [
                sym("let"),
                [
                  [
                    sym("key"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                  ]
                ],
                [sym("call-ext-raw-void"), "pthread_setspecific", 0n, sym("key"), sym("tc")],
                [sym("store"), sym("i64"), sym("op"), 24n, 1n]
              ]
            ],
            [sym("ret")]
          ]
        ],
        [
          sym("android"),
          [
            sym("let*"),
            [
              [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]],
              [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]],
              [sym("entry_fn"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 0n]],
              [sym("arg"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 8n]],
              [sym("tc"), sym("i64"), [sym("load"), sym("i64"), sym("pp"), 16n]]
            ],
            [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
            [sym("store"), sym("i64"), sym("op"), 0n, sym("entry_fn")],
            [sym("store"), sym("i64"), sym("op"), 8n, sym("arg")],
            [sym("store"), sym("i64"), sym("op"), 16n, sym("tc")],
            [sym("store"), sym("i64"), sym("op"), 24n, 0n],
            [
              sym("let"),
              [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n, sym("slim")]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072n]], 0n, 1n],
            [
              sym("if"),
              [
                sym("=="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
                1n
              ],
              [
                sym("let"),
                [
                  [
                    sym("key"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                  ]
                ],
                [sym("call-ext-raw-void"), "pthread_setspecific", 0n, sym("key"), sym("tc")],
                [sym("store"), sym("i64"), sym("op"), 24n, 1n]
              ]
            ],
            [sym("ret")]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_pthread_trampoline_fini",
      [[sym("tls_bound"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("if"),
            [sym("!="), sym("tls_bound"), 0n],
            [
              sym("let"),
              [
                [
                  sym("key"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                ]
              ],
              [sym("call-ext-raw-void"), "pthread_setspecific", 0n, sym("key"), 0n]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [sym("!="), sym("tls_bound"), 0n],
            [
              sym("let"),
              [
                [
                  sym("key"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                ]
              ],
              [sym("call-ext-raw-void"), "pthread_setspecific", 0n, sym("key"), 0n]
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_pthread_trampoline",
      [[sym("pkt"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("apple"), [sym("call-ext-raw-void"), "abort", 0n], [sym("ret"), 0n]],
        [sym("android"), [sym("call-ext-raw-void"), "abort", 0n], [sym("ret"), 0n]],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_thread_spawn_tc_opts",
      [
        [sym("entry_fn"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("tc"), sym("i64")],
        [sym("out_tid"), sym("i64")],
        [sym("joinable"), sym("i64")],
        [sym("counted"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_prep"]],
              [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_fini"]]
            ],
            [sym("ret"), -22n]
          ],
          [
            sym("let"),
            [[sym("pkt"), sym("i64"), [sym("call-ext-raw"), "malloc", 0n, 32n]]],
            [sym("if"), [sym("=="), sym("pkt"), 0n], [sym("ret"), -12n]],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]]],
              [sym("store"), sym("i64"), sym("pp"), 0n, sym("entry_fn")],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("arg")],
              [sym("store"), sym("i64"), sym("pp"), 16n, sym("tc")],
              [sym("store"), sym("i64"), sym("pp"), 24n, 0n]
            ],
            [
              sym("let*"),
              [
                [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64n]]],
                [
                  sym("rc1"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_attr_init", 0n, sym("attr_i")]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc1"), 0n],
                [
                  sym("progn"),
                  [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
                  [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                ]
              ],
              [
                sym("if"),
                [sym("=="), sym("joinable"), 0n],
                [sym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0n, sym("attr_i"), 2n]
              ],
              [
                sym("let"),
                [
                  [
                    sym("rc2"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [
                        sym("trunc"),
                        sym("i32"),
                        [sym("call-ext-raw"), "pthread_attr_setstacksize", 0n, sym("attr_i"), 8388608n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("rc2"), 0n],
                  [
                    sym("progn"),
                    [sym("call-ext-raw-void"), "pthread_attr_destroy", 0n, sym("attr_i")],
                    [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
                    [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("counted"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, 1n]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rc3"),
                      sym("i64"),
                      [
                        sym("sext"),
                        sym("i64"),
                        [
                          sym("trunc"),
                          sym("i32"),
                          [
                            sym("call-ext-raw"),
                            "pthread_create",
                            0n,
                            sym("out_tid"),
                            sym("attr_i"),
                            [sym("sym-addr"), "rt_pal_pthread_trampoline"],
                            sym("pkt")
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("call-ext-raw-void"), "pthread_attr_destroy", 0n, sym("attr_i")],
                  [
                    sym("if"),
                    [sym("!="), sym("rc3"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("!="), sym("counted"), 0n],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n]
                      ],
                      [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
                      [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                    ]
                  ],
                  [sym("ret"), 0n]
                ]
              ]
            ]
          ]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [
              sym("or"),
              [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_prep"]],
              [sym("=="), sym("entry_fn"), [sym("sym-addr"), "rt_pal_pthread_trampoline_fini"]]
            ],
            [sym("ret"), -22n]
          ],
          [
            sym("let"),
            [[sym("pkt"), sym("i64"), [sym("call-ext-raw"), "malloc", 0n, 32n]]],
            [sym("if"), [sym("=="), sym("pkt"), 0n], [sym("ret"), -12n]],
            [
              sym("let"),
              [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pkt")]]],
              [sym("store"), sym("i64"), sym("pp"), 0n, sym("entry_fn")],
              [sym("store"), sym("i64"), sym("pp"), 8n, sym("arg")],
              [sym("store"), sym("i64"), sym("pp"), 16n, sym("tc")],
              [sym("store"), sym("i64"), sym("pp"), 24n, 0n]
            ],
            [
              sym("let*"),
              [
                [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64n]]],
                [
                  sym("rc1"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_attr_init", 0n, sym("attr_i")]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc1"), 0n],
                [
                  sym("progn"),
                  [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
                  [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("=="), sym("joinable"), 0n],
                  [sym("!="), sym("entry_fn"), [sym("sym-addr"), "rt_pool_worker_entry"]]
                ],
                [sym("call-ext-raw-void"), "pthread_attr_setdetachstate", 0n, sym("attr_i"), 1n]
              ],
              [
                sym("let"),
                [
                  [
                    sym("rc2"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [
                        sym("trunc"),
                        sym("i32"),
                        [sym("call-ext-raw"), "pthread_attr_setstacksize", 0n, sym("attr_i"), 8388608n]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("rc2"), 0n],
                  [
                    sym("progn"),
                    [sym("call-ext-raw-void"), "pthread_attr_destroy", 0n, sym("attr_i")],
                    [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
                    [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("counted"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, 1n]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rc3"),
                      sym("i64"),
                      [
                        sym("sext"),
                        sym("i64"),
                        [
                          sym("trunc"),
                          sym("i32"),
                          [
                            sym("call-ext-raw"),
                            "pthread_create",
                            0n,
                            sym("out_tid"),
                            sym("attr_i"),
                            [sym("sym-addr"), "rt_pal_pthread_trampoline"],
                            sym("pkt")
                          ]
                        ]
                      ]
                    ]
                  ],
                  [sym("call-ext-raw-void"), "pthread_attr_destroy", 0n, sym("attr_i")],
                  [
                    sym("if"),
                    [sym("!="), sym("rc3"), 0n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("!="), sym("counted"), 0n],
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n, -1n]
                      ],
                      [sym("call-ext-raw-void"), "free", 0n, sym("pkt")],
                      [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc3")]]]
                    ]
                  ],
                  [sym("ret"), 0n]
                ]
              ]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_thread_spawn_tc",
      [
        [sym("entry_fn"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("tc"), sym("i64")],
        [sym("out_tid"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("tailcall"),
        "rt_pal_thread_spawn_tc_opts",
        sym("entry_fn"),
        sym("arg"),
        sym("tc"),
        sym("out_tid"),
        0n,
        0n
      ]
    ],
    [
      sym("routine"),
      "rt_pal_thread_spawn_tc_lib",
      [
        [sym("entry_fn"), sym("i64")],
        [sym("arg"), sym("i64")],
        [sym("tc"), sym("i64")],
        [sym("out_tid"), sym("i64")],
        [sym("counted"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              0n
            ],
            [
              sym("tailcall"),
              "rt_pal_thread_spawn_tc_opts",
              sym("entry_fn"),
              sym("arg"),
              sym("tc"),
              sym("out_tid"),
              1n,
              sym("counted")
            ]
          ],
          [
            sym("tailcall"),
            "rt_pal_thread_spawn_tc_opts",
            sym("entry_fn"),
            sym("arg"),
            sym("tc"),
            sym("out_tid"),
            0n,
            0n
          ]
        ],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_tid",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("tid_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [
                sym("_rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_threadid_np", 0n, 0n, sym("tid_i")]]
                ]
              ]
            ],
            [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tid_i")], 0n]]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("gettid")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_stack_limit",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("self"), sym("i64"), [sym("call-ext-raw"), "pthread_self", 0n]],
              [sym("top"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stackaddr_np", 0n, sym("self")]],
              [sym("sz"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stacksize_np", 0n, sym("self")]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("u>"), sym("top"), sym("sz")], [sym("u>"), sym("sz"), 131072n]],
              [sym("ret"), [sym("+"), [sym("-"), sym("top"), sym("sz")], 65536n]]
            ],
            [sym("ret"), [sym("-"), [sym("fp-get")], 524288n]]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("lim"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]], 0n]
              ]
            ],
            [sym("if"), [sym("!="), sym("lim"), 0n], [sym("ret"), sym("lim")]],
            [sym("ret"), [sym("-"), [sym("fp-get")], 6291456n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_stack_limit_raw",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("static"),
          [
            sym("let"),
            [
              [
                sym("lim"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]], 0n]
              ]
            ],
            [sym("if"), [sym("!="), sym("lim"), 0n], [sym("ret"), sym("lim")]],
            [sym("ret"), [sym("-"), [sym("fp-get")], 524288n]]
          ]
        ],
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("self"), sym("i64"), [sym("call-ext-raw"), "pthread_self", 0n]],
              [sym("top"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stackaddr_np", 0n, sym("self")]],
              [sym("sz"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stacksize_np", 0n, sym("self")]]
            ],
            [
              sym("if"),
              [sym("and"), [sym("u>"), sym("top"), sym("sz")], [sym("u>"), sym("sz"), 131072n]],
              [sym("ret"), [sym("+"), [sym("-"), sym("top"), sym("sz")], 65536n]]
            ],
            [sym("ret"), [sym("-"), [sym("fp-get")], 524288n]]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let*"),
            [
              [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64n]]],
              [sym("addr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("sz_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]],
              [sym("self"), sym("i64"), [sym("call-ext-raw"), "pthread_self", 0n]],
              [
                sym("rc1"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "pthread_getattr_np", 0n, sym("self"), sym("attr_i")]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("rc1"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("rc2"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [
                        sym("trunc"),
                        sym("i32"),
                        [sym("call-ext-raw"), "pthread_attr_getstack", 0n, sym("attr_i"), sym("addr_i"), sym("sz_i")]
                      ]
                    ]
                  ]
                ],
                [sym("call-ext-raw-void"), "pthread_attr_destroy", 0n, sym("attr_i")],
                [
                  sym("if"),
                  [sym("=="), sym("rc2"), 0n],
                  [
                    sym("let"),
                    [
                      [sym("base"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr_i")], 0n]],
                      [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sz_i")], 0n]]
                    ],
                    [
                      sym("if"),
                      [sym("and"), [sym("!="), sym("base"), 0n], [sym("u>"), sym("sz"), 131072n]],
                      [sym("ret"), [sym("+"), sym("base"), 65536n]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("ret"), [sym("-"), [sym("fp-get")], 524288n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sched_yield",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("apple"), [sym("call-ext-raw-void"), "sched_yield", 0n]],
        [sym("portable"), [sym("sys-void"), sym("sched_yield")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_futex_table_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("base"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 64n],
              [
                sym("let*"),
                [
                  [sym("b"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 7n]]],
                  [
                    sym("rc1"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_mutex_init", 0n, sym("b"), 0n]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("rc1"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("let"),
                      [[sym("j"), sym("i64"), [sym("-"), sym("i"), 1n]]],
                      [
                        sym("while"),
                        [sym(">="), sym("j"), 0n],
                        [
                          sym("let"),
                          [[sym("bj"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("j"), 7n]]]],
                          [sym("call-ext-raw-void"), "pthread_cond_destroy", 0n, [sym("+"), sym("bj"), 64n]],
                          [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0n, sym("bj")],
                          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("bj"), 112n]], 0n, 0n]
                        ],
                        [sym("set!"), sym("j"), [sym("-"), sym("j"), 1n]]
                      ]
                    ],
                    [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                  ]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rc2"),
                      sym("i64"),
                      [
                        sym("sext"),
                        sym("i64"),
                        [
                          sym("trunc"),
                          sym("i32"),
                          [sym("call-ext-raw"), "pthread_cond_init", 0n, [sym("+"), sym("b"), 64n], 0n]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("rc2"), 0n],
                    [
                      sym("progn"),
                      [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0n, sym("b")],
                      [
                        sym("let"),
                        [[sym("j"), sym("i64"), [sym("-"), sym("i"), 1n]]],
                        [
                          sym("while"),
                          [sym(">="), sym("j"), 0n],
                          [
                            sym("let"),
                            [[sym("bj"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("j"), 7n]]]],
                            [sym("call-ext-raw-void"), "pthread_cond_destroy", 0n, [sym("+"), sym("bj"), 64n]],
                            [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0n, sym("bj")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("bj"), 112n]], 0n, 0n]
                          ],
                          [sym("set!"), sym("j"), [sym("-"), sym("j"), 1n]]
                        ]
                      ],
                      [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), 112n]], 0n, 1n]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_futex_table_destroy",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("base"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]], [sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<"), sym("i"), 64n],
              [
                sym("let"),
                [[sym("b"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 7n]]]],
                [
                  sym("if"),
                  [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), 112n]], 0n], 0n],
                  [
                    sym("progn"),
                    [sym("call-ext-raw-void"), "pthread_cond_destroy", 0n, [sym("+"), sym("b"), 64n]],
                    [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0n, sym("b")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), 112n]], 0n, 0n]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_futex_wait",
      [[sym("addr"), sym("i64")], [sym("expected"), sym("i64")], [sym("timeout_ns"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("idx"), sym("i64"), [sym("and"), [sym("shr"), sym("addr"), 3n], 63n]],
              [
                sym("b"),
                sym("i64"),
                [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], [sym("shl"), sym("idx"), 7n]]
              ],
              [
                sym("rc_lk"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_mutex_lock", 0n, sym("b")]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("rc_lk"), 0n],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc_lk")]]]
            ],
            [
              sym("let"),
              [
                [
                  sym("cur"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0n]]
                ],
                [sym("exp32"), sym("i64"), [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), sym("expected")]]]
              ],
              [
                sym("if"),
                [sym("!="), sym("cur"), sym("exp32")],
                [sym("progn"), [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0n, sym("b")], [sym("ret"), -11n]]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("timeout_ns"), -1n],
              [sym("progn"), [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0n, sym("b")], [sym("ret"), -22n]]
            ],
            [
              sym("let"),
              [[sym("rc_w"), sym("i64"), 0n]],
              [
                sym("if"),
                [sym("=="), sym("timeout_ns"), -1n],
                [
                  sym("set!"),
                  sym("rc_w"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "pthread_cond_wait", 0n, [sym("+"), sym("b"), 64n], sym("b")]
                    ]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                    [sym("ts"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                  ],
                  [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("timeout_ns"), 1000000000n]],
                  [sym("store"), sym("i64"), sym("ts"), 8n, [sym("srem"), sym("timeout_ns"), 1000000000n]],
                  [
                    sym("set!"),
                    sym("rc_w"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [
                        sym("trunc"),
                        sym("i32"),
                        [
                          sym("call-ext-raw"),
                          "pthread_cond_timedwait_relative_np",
                          0n,
                          [sym("+"), sym("b"), 64n],
                          sym("b"),
                          sym("ts_i")
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0n, sym("b")],
              [sym("if"), [sym("=="), sym("rc_w"), 0n], [sym("ret"), 0n]],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc_w")]]]
            ]
          ]
        ],
        [
          sym("portable"),
          [sym("if"), [sym("<"), sym("timeout_ns"), -1n], [sym("ret"), -22n]],
          [
            sym("if"),
            [sym("=="), sym("timeout_ns"), -1n],
            [sym("ret"), [sym("sys"), sym("futex"), sym("addr"), 128n, sym("expected"), 0n, 0n, 0n]],
            [
              sym("let*"),
              [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]]],
              [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("timeout_ns"), 1000000000n]],
              [sym("store"), sym("i64"), sym("ts"), 8n, [sym("srem"), sym("timeout_ns"), 1000000000n]],
              [
                sym("ret"),
                [sym("sys"), sym("futex"), sym("addr"), 128n, sym("expected"), [sym("ptr->i64"), sym("ts")], 0n, 0n]
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_futex_wake",
      [[sym("addr"), sym("i64")], [sym("count"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("idx"), sym("i64"), [sym("and"), [sym("shr"), sym("addr"), 3n], 63n]],
              [
                sym("b"),
                sym("i64"),
                [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], [sym("shl"), sym("idx"), 7n]]
              ],
              [
                sym("rc_lk"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_mutex_lock", 0n, sym("b")]]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("rc_lk"), 0n],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc_lk")]]]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc_w"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "pthread_cond_broadcast", 0n, [sym("+"), sym("b"), 64n]]
                    ]
                  ]
                ]
              ],
              [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0n, sym("b")],
              [sym("if"), [sym("=="), sym("rc_w"), 0n], [sym("ret"), 0n]],
              [sym("ret"), [sym("-"), 0n, [sym("call"), "rt_pal_map_os_errno", sym("rc_w")]]]
            ]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("futex"), sym("addr"), 129n, sym("count"), 0n, 0n, 0n]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sockaddr_to_darwin",
      [[sym("src"), sym("i64")], [sym("slen"), sym("i64")], [sym("dst"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("src"), 0n], [sym("<"), sym("slen"), 2n], [sym(">"), sym("slen"), 128n]],
        [sym("ret"), sym("src")]
      ],
      [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("slen")],
      [
        sym("let"),
        [
          [
            sym("b0"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("dst")], 0n]]
          ],
          [
            sym("b1"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("dst")], 1n]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("b1"), 0n],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("b0"), 1n], [sym("=="), sym("b0"), 2n]],
            [
              sym("progn"),
              [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), sym("dst")],
                0n,
                [
                  sym("trunc"),
                  sym("i8"),
                  [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("b0"), 1n], [sym(">"), sym("slen"), 106n]],
                    106n,
                    sym("slen")
                  ]
                ]
              ],
              [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 1n, [sym("trunc"), sym("i8"), sym("b0")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("b0"), 10n],
              [
                sym("progn"),
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 0n, [sym("trunc"), sym("i8"), sym("slen")]],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 1n, [sym("trunc"), sym("i8"), 30n]]
              ]
            ]
          ]
        ]
      ],
      [sym("ret"), sym("dst")]
    ],
    [
      sym("routine"),
      "rt_pal_sun_path_too_long",
      [[sym("sa"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("or"), [sym("=="), sym("sa"), 0n], [sym("<"), sym("slen"), 3n]], [sym("ret"), 0n]],
      [
        sym("if"),
        [
          sym("!="),
          [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("sa")], 0n]],
          1n
        ],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [[sym("n"), sym("i64"), 0n], [sym("lim"), sym("i64"), [sym("-"), sym("slen"), 2n]]],
        [
          sym("while"),
          [sym("<"), sym("n"), sym("lim")],
          [
            sym("if"),
            [
              sym("=="),
              [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("sa"), 2n]], sym("n")]
              ],
              0n
            ],
            [sym("break")]
          ],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
        ],
        [sym("ret"), [sym("if"), [sym(">"), sym("n"), 103n], 1n, 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sockaddr_len_darwin",
      [[sym("sa"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("=="), sym("sa"), 0n], [sym("<"), sym("slen"), 2n]],
        [sym("ret"), sym("slen")]
      ],
      [
        sym("if"),
        [
          sym("and"),
          [
            sym("=="),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sa")], 1n]],
            1n
          ],
          [sym(">"), sym("slen"), 106n]
        ],
        [sym("ret"), 106n]
      ],
      [sym("ret"), sym("slen")]
    ],
    [
      sym("routine"),
      "rt_pal_sockaddr_from_darwin",
      [[sym("addr"), sym("i64")], [sym("addrlen_ptr"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("addr"), 0n], [sym("ret")]],
      [
        sym("if"),
        [
          sym("and"),
          [sym("!="), sym("addrlen_ptr"), 0n],
          [
            sym("<"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("addrlen_ptr")], 0n]],
            2n
          ]
        ],
        [sym("ret")]
      ],
      [
        sym("let"),
        [
          [
            sym("fam"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr")], 1n]]
          ]
        ],
        [sym("if"), [sym("=="), sym("fam"), 30n], [sym("set!"), sym("fam"), 10n]],
        [
          sym("store"),
          sym("i16"),
          [sym("i64->ptr"), sym("addr")],
          0n,
          [sym("trunc"), sym("i16"), sym("fam")]
        ]
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_pal_socket",
      [[sym("domain"), sym("i64")], [sym("stype"), sym("i64")], [sym("proto"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("ddom"), sym("i64"), [sym("if"), [sym("=="), sym("domain"), 10n], 30n, sym("domain")]],
              [sym("base_ty"), sym("i64"), [sym("and"), sym("stype"), 255n]],
              [sym("want_nb"), sym("b1"), [sym("!="), [sym("and"), sym("stype"), 2048n], 0n]],
              [sym("want_ce"), sym("b1"), [sym("!="), [sym("and"), sym("stype"), 524288n], 0n]],
              [
                sym("fd"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "socket", 0n, sym("ddom"), sym("base_ty"), sym("proto")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("fd"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let"),
              [[sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8n]]]],
              [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0n, [sym("trunc"), sym("i32"), 1n]],
              [sym("call-ext-raw-void"), "setsockopt", 0n, sym("fd"), 65535n, 4130n, sym("one_i"), 4n]
            ],
            [sym("if"), sym("want_ce"), [sym("call-void"), "rt_pal_fcntl_cloexec", sym("fd")]],
            [sym("if"), sym("want_nb"), [sym("call-void"), "rt_pal_fcntl_nonblock", sym("fd"), 1n]],
            [sym("ret"), sym("fd")]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("socket"), sym("domain"), sym("stype"), sym("proto")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_bind",
      [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0n],
            [sym("ret"), -36n]
          ],
          [
            sym("let*"),
            [
              [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
              [
                sym("p"),
                sym("i64"),
                [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
              ],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("call-ext-raw"),
                      "bind",
                      0n,
                      sym("fd"),
                      sym("p"),
                      [sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")]
                    ]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("bind"), sym("fd"), sym("addr"), sym("addrlen")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_listen",
      [[sym("fd"), sym("i64")], [sym("backlog"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "listen", 0n, sym("fd"), sym("backlog")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("listen"), sym("fd"), sym("backlog")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_accept",
      [
        [sym("fd"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen_ptr"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("cfd"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "accept", 0n, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("cfd"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
            [sym("call-void"), "rt_pal_fcntl_cloexec", sym("cfd")],
            [
              sym("call-void"),
              "rt_pal_fcntl_nonblock",
              sym("cfd"),
              [sym("if"), [sym("!="), [sym("and"), sym("flags"), 2048n], 0n], 1n, 0n]
            ],
            [sym("ret"), sym("cfd")]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("accept4"), sym("fd"), sym("addr"), sym("addrlen_ptr"), sym("flags")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_connect",
      [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0n],
            [sym("ret"), -36n]
          ],
          [
            sym("let*"),
            [
              [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
              [
                sym("p"),
                sym("i64"),
                [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
              ],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("call-ext-raw"),
                      "connect",
                      0n,
                      sym("fd"),
                      sym("p"),
                      [sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")]
                    ]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("connect"), sym("fd"), sym("addr"), sym("addrlen")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sendto",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("if"),
            [sym("!="), [sym("call"), "rt_pal_sun_path_too_long", sym("addr"), sym("addrlen")], 0n],
            [sym("ret"), -36n]
          ],
          [
            sym("let*"),
            [
              [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128n]]],
              [
                sym("p"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("addr"), 0n],
                  [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")],
                  0n
                ]
              ],
              [sym("dfl0"), sym("i64"), [sym("and"), sym("flags"), -16449n]],
              [
                sym("dfl"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("flags"), 64n], 0n],
                  [sym("or"), sym("dfl0"), 128n],
                  sym("dfl0")
                ]
              ],
              [
                sym("dlen"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), sym("p"), 0n],
                  [sym("call"), "rt_pal_sockaddr_len_darwin", sym("p"), sym("addrlen")],
                  0n
                ]
              ],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("call-ext-raw"),
                  "sendto",
                  0n,
                  sym("fd"),
                  sym("buf"),
                  sym("n"),
                  sym("dfl"),
                  sym("p"),
                  sym("dlen")
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [
              sym("sys"),
              sym("sendto"),
              sym("fd"),
              sym("buf"),
              sym("n"),
              sym("flags"),
              sym("addr"),
              sym("addrlen")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sendmsg",
      [[sym("fd"), sym("i64")], [sym("mh"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("dfl0"), sym("i64"), [sym("and"), sym("flags"), -16449n]],
              [
                sym("dfl"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("flags"), 64n], 0n],
                  [sym("or"), sym("dfl0"), 128n],
                  sym("dfl0")
                ]
              ],
              [sym("rc"), sym("i64"), [sym("call-ext-raw"), "sendmsg", 0n, sym("fd"), sym("mh"), sym("dfl")]]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_recvfrom",
      [
        [sym("fd"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen_ptr"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("dfl0"), sym("i64"), [sym("and"), sym("flags"), -65n]],
              [
                sym("dfl"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("flags"), 64n], 0n],
                  [sym("or"), sym("dfl0"), 128n],
                  sym("dfl0")
                ]
              ],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("call-ext-raw"),
                  "recvfrom",
                  0n,
                  sym("fd"),
                  sym("buf"),
                  sym("n"),
                  sym("dfl"),
                  sym("addr"),
                  sym("addrlen_ptr")
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
            [sym("ret"), sym("rc")]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [
              sym("sys"),
              sym("recvfrom"),
              sym("fd"),
              sym("buf"),
              sym("n"),
              sym("flags"),
              sym("addr"),
              sym("addrlen_ptr")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_darwin_so_opt",
      [[sym("optname"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("optname"), 1n], [sym("ret"), 1n]],
      [sym("if"), [sym("=="), sym("optname"), 2n], [sym("ret"), 4n]],
      [sym("if"), [sym("=="), sym("optname"), 3n], [sym("ret"), 4104n]],
      [sym("if"), [sym("=="), sym("optname"), 4n], [sym("ret"), 4103n]],
      [sym("if"), [sym("=="), sym("optname"), 5n], [sym("ret"), 16n]],
      [sym("if"), [sym("=="), sym("optname"), 6n], [sym("ret"), 32n]],
      [sym("if"), [sym("=="), sym("optname"), 7n], [sym("ret"), 4097n]],
      [sym("if"), [sym("=="), sym("optname"), 8n], [sym("ret"), 4098n]],
      [sym("if"), [sym("=="), sym("optname"), 9n], [sym("ret"), 8n]],
      [sym("if"), [sym("=="), sym("optname"), 10n], [sym("ret"), 256n]],
      [sym("if"), [sym("=="), sym("optname"), 13n], [sym("ret"), 4224n]],
      [sym("if"), [sym("=="), sym("optname"), 15n], [sym("ret"), 512n]],
      [sym("if"), [sym("=="), sym("optname"), 18n], [sym("ret"), 4100n]],
      [sym("if"), [sym("=="), sym("optname"), 19n], [sym("ret"), 4099n]],
      [sym("if"), [sym("=="), sym("optname"), 20n], [sym("ret"), 4102n]],
      [sym("if"), [sym("=="), sym("optname"), 21n], [sym("ret"), 4101n]],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_pal_setsockopt",
      [
        [sym("fd"), sym("i64")],
        [sym("level"), sym("i64")],
        [sym("optname"), sym("i64")],
        [sym("optval"), sym("i64")],
        [sym("optlen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("dlvl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1n], 65535n, sym("level")]],
              [
                sym("dopt"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("level"), 1n],
                  [sym("call"), "rt_pal_darwin_so_opt", sym("optname")],
                  sym("optname")
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("dopt"), 0n], [sym("ret"), -92n]],
            [
              sym("if"),
              [sym("and"), [sym("=="), sym("level"), 41n], [sym("=="), sym("optname"), 26n]],
              [sym("set!"), sym("dopt"), 27n]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [
                        sym("call-ext-raw"),
                        "setsockopt",
                        0n,
                        sym("fd"),
                        sym("dlvl"),
                        sym("dopt"),
                        sym("optval"),
                        sym("optlen")
                      ]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [
              sym("sys"),
              sym("setsockopt"),
              sym("fd"),
              sym("level"),
              sym("optname"),
              sym("optval"),
              sym("optlen")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getsockopt",
      [
        [sym("fd"), sym("i64")],
        [sym("level"), sym("i64")],
        [sym("optname"), sym("i64")],
        [sym("optval"), sym("i64")],
        [sym("optlen_ptr"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("dlvl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1n], 65535n, sym("level")]],
              [
                sym("dopt"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("level"), 1n],
                  [sym("call"), "rt_pal_darwin_so_opt", sym("optname")],
                  sym("optname")
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("dopt"), 0n], [sym("ret"), -92n]],
            [
              sym("if"),
              [sym("and"), [sym("=="), sym("level"), 41n], [sym("=="), sym("optname"), 26n]],
              [sym("set!"), sym("dopt"), 27n]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [
                        sym("call-ext-raw"),
                        "getsockopt",
                        0n,
                        sym("fd"),
                        sym("dlvl"),
                        sym("dopt"),
                        sym("optval"),
                        sym("optlen_ptr")
                      ]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [
              sym("sys"),
              sym("getsockopt"),
              sym("fd"),
              sym("level"),
              sym("optname"),
              sym("optval"),
              sym("optlen_ptr")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_getsockname",
      [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen_ptr"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), -38n]],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "getsockname", 0n, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("call-void"), "rt_pal_sockaddr_from_darwin", sym("addr"), sym("addrlen_ptr")],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "getsockname", 0n, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_shutdown",
      [[sym("fd"), sym("i64")], [sym("how"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "shutdown", 0n, sym("fd"), sym("how")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("shutdown"), sym("fd"), sym("how")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_poll",
      [[sym("fds"), sym("i64")], [sym("nfds"), sym("i64")], [sym("timeout_ms"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "poll", 0n, sym("fds"), sym("nfds"), sym("timeout_ms")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [
          sym("portable"),
          [
            sym("if"),
            [sym("<"), sym("timeout_ms"), 0n],
            [sym("ret"), [sym("sys"), sym("ppoll"), sym("fds"), sym("nfds"), 0n, 0n, 8n]],
            [
              sym("let"),
              [[sym("ts"), sym("ptr"), [sym("alloca"), 16n]]],
              [sym("store"), sym("i64"), sym("ts"), 0n, [sym("sdiv"), sym("timeout_ms"), 1000n]],
              [
                sym("store"),
                sym("i64"),
                sym("ts"),
                8n,
                [sym("*"), [sym("srem"), sym("timeout_ms"), 1000n], 1000000n]
              ],
              [
                sym("ret"),
                [sym("sys"), sym("ppoll"), sym("fds"), sym("nfds"), [sym("ptr->i64"), sym("ts")], 0n, 8n]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

/** Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS. */
export function xaAirRtPalCompatRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_pal_sys_mmap",
      [
        [sym("addr"), sym("i64")],
        [sym("sz"), sym("i64")],
        [sym("prot"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("fd"), sym("i64")],
        [sym("off"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("dfl"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 1n], 0n], 1n, 2n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("flags"), 16n], 0n],
              [sym("set!"), sym("dfl"), [sym("or"), sym("dfl"), 16n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("flags"), 32n], 0n],
              [sym("set!"), sym("dfl"), [sym("or"), sym("dfl"), 4096n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("m"),
                  sym("i64"),
                  [
                    sym("call-ext-raw"),
                    "mmap",
                    0n,
                    sym("addr"),
                    sym("sz"),
                    sym("prot"),
                    sym("dfl"),
                    sym("fd"),
                    sym("off")
                  ]
                ]
              ],
              [sym("if"), [sym("=="), sym("m"), -1n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), sym("m")]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [sym("sys"), sym("mmap"), sym("addr"), sym("sz"), sym("prot"), sym("flags"), sym("fd"), sym("off")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_openat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("lfl"), sym("i64")],
        [sym("mode"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("pfl"), sym("i64"), [sym("and"), sym("lfl"), 3n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 64n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 4n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 128n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 512n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 512n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 8n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 1024n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 16n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 2048n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 32n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 524288n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 64n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 32768n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 128n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("lfl"), 16384n], 0n],
              [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 256n]]
            ],
            [
              sym("let*"),
              [
                [sym("dfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100n], -2n, sym("dirfd")]],
                [sym("os_fl"), sym("i64"), [sym("call"), "rt_pal_map_open_flags", sym("pfl")]],
                [
                  sym("fd"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "openat", 3n, sym("dfd"), sym("path"), sym("os_fl"), sym("mode")]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("fd"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), sym("fd")]
            ]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("openat"), sym("dirfd"), sym("path"), sym("lfl"), sym("mode")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_getrandom",
      [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_getrandom", sym("buf"), sym("n")]
    ],
    [
      sym("routine"),
      "rt_pal_sys_clock_gettime",
      [[sym("clk"), sym("i64")], [sym("ts_i"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("dclk"), sym("i64"), [sym("if"), [sym("=="), sym("clk"), 1n], 6n, sym("clk")]],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "clock_gettime", 0n, sym("dclk"), sym("ts_i")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("clock_gettime"), sym("clk"), sym("ts_i")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_nanosleep",
      [[sym("req"), sym("i64")], [sym("rem"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "nanosleep", 0n, sym("req"), sym("rem")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("nanosleep"), sym("req"), sym("rem")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_futex",
      [
        [sym("addr"), sym("i64")],
        [sym("op"), sym("i64")],
        [sym("val"), sym("i64")],
        [sym("ts_i"), sym("i64")],
        [sym("u2"), sym("i64")],
        [sym("v3"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("cmd"), sym("i64"), [sym("and"), sym("op"), 127n]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("cmd"), 0n], [sym("=="), sym("cmd"), 9n]],
          [
            sym("if"),
            [sym("=="), sym("ts_i"), 0n],
            [sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), -1n],
            [
              sym("let*"),
              [
                [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]],
                [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("tp"), 0n]],
                [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("tp"), 8n]]
              ],
              [
                sym("if"),
                [
                  sym("or"),
                  [sym("<"), sym("sec"), 0n],
                  [sym("<"), sym("nsec"), 0n],
                  [sym(">="), sym("nsec"), 1000000000n]
                ],
                [sym("ret"), -22n]
              ],
              [
                sym("let"),
                [
                  [
                    sym("ns"),
                    sym("i64"),
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym(">"), sym("sec"), 9223372036n],
                        [sym("and"), [sym("=="), sym("sec"), 9223372036n], [sym(">"), sym("nsec"), 854775807n]]
                      ],
                      9223372036854775807n,
                      [sym("+"), [sym("*"), sym("sec"), 1000000000n], sym("nsec")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("cmd"), 9n],
                  [
                    sym("let*"),
                    [
                      [sym("now_ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]],
                      [
                        sym("crc"),
                        sym("i64"),
                        [
                          sym("call"),
                          "rt_pal_sys_clock_gettime",
                          [sym("if"), [sym("!="), [sym("and"), sym("op"), 256n], 0n], 0n, 1n],
                          sym("now_ts")
                        ]
                      ]
                    ],
                    [sym("if"), [sym("<"), sym("crc"), 0n], [sym("ret"), sym("crc")]],
                    [
                      sym("let"),
                      [
                        [
                          sym("now"),
                          sym("i64"),
                          [
                            sym("+"),
                            [sym("*"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("now_ts")], 0n], 1000000000n],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("now_ts")], 8n]
                          ]
                        ]
                      ],
                      [
                        sym("set!"),
                        sym("ns"),
                        [sym("if"), [sym(">"), sym("ns"), sym("now")], [sym("-"), sym("ns"), sym("now")], 0n]
                      ]
                    ]
                  ]
                ],
                [sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("ns")]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("cmd"), 1n], [sym("=="), sym("cmd"), 10n]],
          [sym("tailcall"), "rt_pal_futex_wake", sym("addr"), sym("val")]
        ],
        [sym("ret"), -38n]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fcntl",
      [[sym("fd"), sym("i64")], [sym("cmd"), sym("i64")], [sym("arg"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("dcmd"),
                sym("i64"),
                [
                  sym("if"),
                  [sym("=="), sym("cmd"), 1030n],
                  67n,
                  [sym("if"), [sym("or"), [sym("=="), sym("cmd"), 0n], [sym("=="), sym("cmd"), 1n]], sym("cmd"), -1n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("dcmd"), 0n],
              [
                sym("let"),
                [
                  [
                    sym("rc"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2n, sym("fd"), sym("dcmd"), sym("arg")]]
                    ]
                  ]
                ],
                [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
                [sym("ret"), sym("rc")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("=="), sym("cmd"), 2n],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "fcntl", 2n, sym("fd"), 2n, [sym("and"), sym("arg"), 1n]]
                    ]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("cmd"), 3n], [sym("=="), sym("cmd"), 4n]],
            [
              sym("let"),
              [
                [
                  sym("fl"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2n, sym("fd"), 3n]]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("fl"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [
                sym("if"),
                [sym("=="), sym("cmd"), 3n],
                [
                  sym("ret"),
                  [
                    sym("or"),
                    [sym("and"), sym("fl"), 3n],
                    [
                      sym("or"),
                      [sym("if"), [sym("!="), [sym("and"), sym("fl"), 4n], 0n], 2048n, 0n],
                      [sym("if"), [sym("!="), [sym("and"), sym("fl"), 8n], 0n], 1024n, 0n]
                    ]
                  ]
                ]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("nfl"),
                    sym("i64"),
                    [
                      sym("or"),
                      [sym("and"), sym("fl"), -13n],
                      [
                        sym("or"),
                        [sym("if"), [sym("!="), [sym("and"), sym("arg"), 2048n], 0n], 4n, 0n],
                        [sym("if"), [sym("!="), [sym("and"), sym("arg"), 1024n], 0n], 8n, 0n]
                      ]
                    ]
                  ],
                  [
                    sym("rc"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fcntl", 2n, sym("fd"), 4n, sym("nfl")]]
                    ]
                  ]
                ],
                [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
                [sym("ret"), 0n]
              ]
            ]
          ],
          [sym("ret"), -22n]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("fcntl"), sym("fd"), sym("cmd"), sym("arg")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_accept4",
      [
        [sym("fd"), sym("i64")],
        [sym("addr"), sym("i64")],
        [sym("addrlen"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_accept", sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]
    ],
    [
      sym("routine"),
      "rt_pal_sys_ppoll",
      [
        [sym("fds"), sym("i64")],
        [sym("nfds"), sym("i64")],
        [sym("ts_i"), sym("i64")],
        [sym("sm"), sym("i64")],
        [sym("ssz"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("ts_i"), 0n],
        [sym("tailcall"), "rt_pal_poll", sym("fds"), sym("nfds"), -1n],
        [
          sym("let*"),
          [
            [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]],
            [
              sym("ms"),
              sym("i64"),
              [
                sym("+"),
                [sym("*"), [sym("load"), sym("i64"), sym("tp"), 0n], 1000n],
                [sym("sdiv"), [sym("load"), sym("i64"), sym("tp"), 8n], 1000000n]
              ]
            ]
          ],
          [sym("tailcall"), "rt_pal_poll", sym("fds"), sym("nfds"), sym("ms")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_pipe2",
      [[sym("fds"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pipe", 0n, sym("fds")]]]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let"),
              [
                [
                  sym("rfd"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds")], 0n]]
                ],
                [
                  sym("wfd"),
                  sym("i64"),
                  [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds")], 4n]]
                ],
                [sym("err"), sym("i64"), 0n]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("flags"), 524288n], 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_cloexec", sym("rfd")]],
                  [
                    sym("if"),
                    [sym("=="), sym("err"), 0n],
                    [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_cloexec", sym("wfd")]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("and"), [sym("=="), sym("err"), 0n], [sym("!="), [sym("and"), sym("flags"), 2048n], 0n]],
                [
                  sym("progn"),
                  [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_nonblock", sym("rfd"), 1n]],
                  [
                    sym("if"),
                    [sym("=="), sym("err"), 0n],
                    [sym("set!"), sym("err"), [sym("call"), "rt_pal_fcntl_nonblock", sym("wfd"), 1n]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("err"), 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_pal_close", sym("rfd")],
                  [sym("call-void"), "rt_pal_close", sym("wfd")],
                  [sym("ret"), sym("err")]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("pipe2"), sym("fds"), sym("flags")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_mkdirat",
      [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_mkdir", sym("path"), sym("mode")]
    ],
    [
      sym("routine"),
      "rt_pal_sys_unlinkat",
      [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("dfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100n], -2n, sym("dirfd")]],
              [sym("dfl"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 512n], 0n], 128n, 0n]],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "unlinkat", 0n, sym("dfd"), sym("path"), sym("dfl")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("unlinkat"), sym("dirfd"), sym("path"), sym("flags")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_renameat",
      [
        [sym("d1"), sym("i64")],
        [sym("src"), sym("i64")],
        [sym("d2"), sym("i64")],
        [sym("dst"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_rename", sym("src"), sym("dst")]
    ],
    [
      sym("routine"),
      "rt_pal_sys_readlinkat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("buf"), sym("i64")],
        [sym("buflen"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_readlink", sym("path"), sym("buf"), sym("buflen")]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fchmod",
      [[sym("fd"), sym("i64")], [sym("mode"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fchmod", 0n, sym("fd"), sym("mode")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("fchmod"), sym("fd"), sym("mode")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fchmodat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("mode"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_pal_chmod", sym("path"), sym("mode")]
    ],
    [
      sym("routine"),
      "rt_pal_sys_wait4",
      [
        [sym("pid"), sym("i64")],
        [sym("st_ptr"), sym("i64")],
        [sym("opts"), sym("i64")],
        [sym("ru"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [sym("call-ext-raw"), "waitpid", 0n, sym("pid"), sym("st_ptr"), sym("opts")]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("if"),
              [sym("and"), [sym(">"), sym("rc"), 0n], [sym("!="), sym("st_ptr"), 0n]],
              [
                sym("let*"),
                [
                  [
                    sym("ws"),
                    sym("i64"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("st_ptr")], 0n]]
                  ],
                  [sym("lo"), sym("i64"), [sym("and"), sym("ws"), 127n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("lo"), 127n],
                  [
                    sym("let"),
                    [
                      [
                        sym("ls"),
                        sym("i64"),
                        [sym("call"), "rt_pal_unmap_sig", [sym("and"), [sym("shr"), sym("ws"), 8n], 255n]]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym(">"), sym("ls"), 0n],
                      [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), sym("st_ptr")],
                        0n,
                        [
                          sym("trunc"),
                          sym("i32"),
                          [sym("or"), [sym("and"), sym("ws"), -65281n], [sym("shl"), sym("ls"), 8n]]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("lo"), 0n],
                    [
                      sym("let"),
                      [[sym("ls"), sym("i64"), [sym("call"), "rt_pal_unmap_sig", sym("lo")]]],
                      [
                        sym("if"),
                        [sym(">"), sym("ls"), 0n],
                        [
                          sym("store"),
                          sym("i32"),
                          [sym("i64->ptr"), sym("st_ptr")],
                          0n,
                          [sym("trunc"), sym("i32"), [sym("or"), [sym("and"), sym("ws"), -128n], sym("ls")]]
                        ]
                      ]
                    ]
                  ]
                ]
              ]
            ],
            [sym("ret"), sym("rc")]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("wait4"), sym("pid"), sym("st_ptr"), sym("opts"), sym("ru")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_waitid_exited_nowait",
      [[sym("pid"), sym("i64")], [sym("si"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "waitid", 0n, 1n, sym("pid"), sym("si"), 36n]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_waitid_exited_nowait_nohang",
      [[sym("pid"), sym("i64")], [sym("si"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "waitid", 0n, 1n, sym("pid"), sym("si"), 37n]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("portable"), [sym("ret"), -38n]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_kill",
      [[sym("pid"), sym("i64")], [sym("sig"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("dsig"),
                sym("i64"),
                [sym("if"), [sym("=="), sym("sig"), 0n], 0n, [sym("call"), "rt_pal_map_sig", sym("sig")]]
              ]
            ],
            [sym("if"), [sym("<"), sym("dsig"), 0n], [sym("ret"), -22n]],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "kill", 0n, sym("pid"), sym("dsig")]]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("kill"), sym("pid"), sym("sig")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_dup3",
      [[sym("oldfd"), sym("i64")], [sym("newfd"), sym("i64")], [sym("flags"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "dup2", 0n, sym("oldfd"), sym("newfd")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("dup3"), sym("oldfd"), sym("newfd"), sym("flags")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_ioctl",
      [[sym("fd"), sym("i64")], [sym("req"), sym("i64")], [sym("arg"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "ioctl", 2n, sym("fd"), sym("req"), sym("arg")]]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [sym("ret"), sym("rc")]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("ioctl"), sym("fd"), sym("req"), sym("arg")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_enosys0",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_enosys1",
      [[sym("a0"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_enosys2",
      [[sym("a0"), sym("i64")], [sym("a1"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_enosys3",
      [[sym("a0"), sym("i64")], [sym("a1"), sym("i64")], [sym("a2"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_enosys4",
      [[sym("a0"), sym("i64")], [sym("a1"), sym("i64")], [sym("a2"), sym("i64")], [sym("a3"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_sys_enosys5",
      [
        [sym("a0"), sym("i64")],
        [sym("a1"), sym("i64")],
        [sym("a2"), sym("i64")],
        [sym("a3"), sym("i64")],
        [sym("a4"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), -38n]
    ],
    [
      sym("routine"),
      "rt_pal_map_rlimit_res",
      [[sym("res"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("res"), 0n], [sym("ret"), 0n]],
      [sym("if"), [sym("=="), sym("res"), 1n], [sym("ret"), 1n]],
      [sym("if"), [sym("=="), sym("res"), 2n], [sym("ret"), 2n]],
      [sym("if"), [sym("=="), sym("res"), 3n], [sym("ret"), 3n]],
      [sym("if"), [sym("=="), sym("res"), 4n], [sym("ret"), 4n]],
      [sym("if"), [sym("=="), sym("res"), 5n], [sym("ret"), 5n]],
      [sym("if"), [sym("=="), sym("res"), 6n], [sym("ret"), 7n]],
      [sym("if"), [sym("=="), sym("res"), 7n], [sym("ret"), 8n]],
      [sym("if"), [sym("=="), sym("res"), 8n], [sym("ret"), 6n]],
      [sym("if"), [sym("=="), sym("res"), 9n], [sym("ret"), 5n]],
      [sym("ret"), -1n]
    ],
    [
      sym("routine"),
      "rt_pal_map_sig",
      [[sym("sig"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("or"), [sym("<"), sym("sig"), 1n], [sym(">"), sym("sig"), 31n]], [sym("ret"), -1n]],
      [sym("if"), [sym("=="), sym("sig"), 7n], [sym("ret"), 10n]],
      [sym("if"), [sym("=="), sym("sig"), 10n], [sym("ret"), 30n]],
      [sym("if"), [sym("=="), sym("sig"), 12n], [sym("ret"), 31n]],
      [sym("if"), [sym("=="), sym("sig"), 16n], [sym("ret"), -1n]],
      [sym("if"), [sym("=="), sym("sig"), 17n], [sym("ret"), 20n]],
      [sym("if"), [sym("=="), sym("sig"), 18n], [sym("ret"), 19n]],
      [sym("if"), [sym("=="), sym("sig"), 19n], [sym("ret"), 17n]],
      [sym("if"), [sym("=="), sym("sig"), 20n], [sym("ret"), 18n]],
      [sym("if"), [sym("=="), sym("sig"), 23n], [sym("ret"), 16n]],
      [sym("if"), [sym("=="), sym("sig"), 29n], [sym("ret"), 23n]],
      [sym("if"), [sym("=="), sym("sig"), 30n], [sym("ret"), -1n]],
      [sym("if"), [sym("=="), sym("sig"), 31n], [sym("ret"), 12n]],
      [sym("ret"), sym("sig")]
    ],
    [
      sym("routine"),
      "rt_pal_unmap_sig",
      [[sym("dsig"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("or"), [sym("<"), sym("dsig"), 1n], [sym(">"), sym("dsig"), 31n]],
        [sym("ret"), -1n]
      ],
      [sym("if"), [sym("=="), sym("dsig"), 7n], [sym("ret"), -1n]],
      [sym("if"), [sym("=="), sym("dsig"), 10n], [sym("ret"), 7n]],
      [sym("if"), [sym("=="), sym("dsig"), 12n], [sym("ret"), 31n]],
      [sym("if"), [sym("=="), sym("dsig"), 16n], [sym("ret"), 23n]],
      [sym("if"), [sym("=="), sym("dsig"), 17n], [sym("ret"), 19n]],
      [sym("if"), [sym("=="), sym("dsig"), 18n], [sym("ret"), 20n]],
      [sym("if"), [sym("=="), sym("dsig"), 19n], [sym("ret"), 18n]],
      [sym("if"), [sym("=="), sym("dsig"), 20n], [sym("ret"), 17n]],
      [sym("if"), [sym("=="), sym("dsig"), 23n], [sym("ret"), 29n]],
      [sym("if"), [sym("=="), sym("dsig"), 29n], [sym("ret"), -1n]],
      [sym("if"), [sym("=="), sym("dsig"), 30n], [sym("ret"), 10n]],
      [sym("if"), [sym("=="), sym("dsig"), 31n], [sym("ret"), 12n]],
      [sym("ret"), sym("dsig")]
    ],
    [
      sym("routine"),
      "rt_pal_xlate_sigmask",
      [[sym("m"), sym("i64")], [sym("dir"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("out"), sym("i64"), 0n], [sym("n"), sym("i64"), 1n]],
        [
          sym("while"),
          [sym("<="), sym("n"), 31n],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("m"), [sym("shl"), 1n, [sym("-"), sym("n"), 1n]]], 0n],
            [
              sym("let"),
              [
                [
                  sym("t2"),
                  sym("i64"),
                  [
                    sym("if"),
                    [sym("=="), sym("dir"), 0n],
                    [sym("call"), "rt_pal_map_sig", sym("n")],
                    [sym("call"), "rt_pal_unmap_sig", sym("n")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym(">"), sym("t2"), 0n],
                [sym("set!"), sym("out"), [sym("or"), sym("out"), [sym("shl"), 1n, [sym("-"), sym("t2"), 1n]]]]
              ]
            ]
          ],
          [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_sigaction",
      [
        [sym("sig"), sym("i64")],
        [sym("act"), sym("i64")],
        [sym("oldact"), sym("i64")],
        [sym("sigsetsize"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("dsig"), sym("i64"), [sym("call"), "rt_pal_map_sig", sym("sig")]]],
            [sym("if"), [sym("<"), sym("dsig"), 0n], [sym("ret"), -22n]],
            [
              sym("let"),
              [
                [sym("dact_i"), sym("i64"), 0n],
                [sym("dold_i"), sym("i64"), 0n],
                [sym("dact_buf"), sym("ptr"), [sym("alloca"), 16n]],
                [sym("dold_buf"), sym("ptr"), [sym("alloca"), 16n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("act"), 0n],
                [
                  sym("let*"),
                  [
                    [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 0n]],
                    [sym("lf"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 8n]],
                    [sym("lm"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 24n]],
                    [sym("df"), sym("i64"), 0n]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lf"), 1n], 0n],
                    [sym("set!"), sym("df"), [sym("or"), sym("df"), 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lf"), 2n], 0n],
                    [sym("set!"), sym("df"), [sym("or"), sym("df"), 32n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lf"), 4n], 0n],
                    [sym("set!"), sym("df"), [sym("or"), sym("df"), 64n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lf"), 134217728n], 0n],
                    [sym("set!"), sym("df"), [sym("or"), sym("df"), 1n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lf"), 268435456n], 0n],
                    [sym("set!"), sym("df"), [sym("or"), sym("df"), 2n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lf"), 2147483648n], 0n],
                    [sym("set!"), sym("df"), [sym("or"), sym("df"), 4n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lf"), 1073741824n], 0n],
                    [sym("set!"), sym("df"), [sym("or"), sym("df"), 16n]]
                  ],
                  [sym("store"), sym("i64"), sym("dact_buf"), 0n, sym("h")],
                  [
                    sym("store"),
                    sym("i32"),
                    sym("dact_buf"),
                    8n,
                    [sym("trunc"), sym("i32"), [sym("call"), "rt_pal_xlate_sigmask", sym("lm"), 0n]]
                  ],
                  [sym("store"), sym("i32"), sym("dact_buf"), 12n, [sym("trunc"), sym("i32"), sym("df")]],
                  [sym("set!"), sym("dact_i"), [sym("ptr->i64"), sym("dact_buf")]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("oldact"), 0n],
                [
                  sym("progn"),
                  [sym("memset"), sym("dold_buf"), [sym("trunc"), sym("i8"), 0n], 16n],
                  [sym("set!"), sym("dold_i"), [sym("ptr->i64"), sym("dold_buf")]]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("rc"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [
                        sym("trunc"),
                        sym("i32"),
                        [sym("call-ext-raw"), "sigaction", 0n, sym("dsig"), sym("dact_i"), sym("dold_i")]
                      ]
                    ]
                  ]
                ],
                [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
                [
                  sym("if"),
                  [sym("!="), sym("oldact"), 0n],
                  [
                    sym("let*"),
                    [
                      [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("oldact")]],
                      [sym("df"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("dold_buf"), 12n]]],
                      [sym("lf"), sym("i64"), 0n]
                    ],
                    [sym("memset"), sym("op"), [sym("trunc"), sym("i8"), 0n], 32n],
                    [sym("store"), sym("i64"), sym("op"), 0n, [sym("load"), sym("i64"), sym("dold_buf"), 0n]],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("df"), 8n], 0n],
                      [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 1n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("df"), 32n], 0n],
                      [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 2n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("df"), 64n], 0n],
                      [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 4n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("df"), 1n], 0n],
                      [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 134217728n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("df"), 2n], 0n],
                      [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 268435456n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("df"), 4n], 0n],
                      [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 2147483648n]]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("and"), sym("df"), 16n], 0n],
                      [sym("set!"), sym("lf"), [sym("or"), sym("lf"), 1073741824n]]
                    ],
                    [sym("store"), sym("i64"), sym("op"), 8n, sym("lf")],
                    [
                      sym("store"),
                      sym("i64"),
                      sym("op"),
                      24n,
                      [
                        sym("call"),
                        "rt_pal_xlate_sigmask",
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("dold_buf"), 8n]],
                        1n
                      ]
                    ]
                  ]
                ],
                [sym("ret"), 0n]
              ]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [sym("sys"), sym("rt_sigaction"), sym("sig"), sym("act"), sym("oldact"), sym("sigsetsize")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_getrlimit",
      [[sym("res"), sym("i64")], [sym("rlim"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let"),
            [[sym("dres"), sym("i64"), [sym("call"), "rt_pal_map_rlimit_res", sym("res")]]],
            [sym("if"), [sym("<"), sym("dres"), 0n], [sym("ret"), -22n]],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "getrlimit", 0n, sym("dres"), sym("rlim")]]
                  ]
                ]
              ],
              [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
              [
                sym("let*"),
                [
                  [sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rlim")]],
                  [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("rp"), 0n]],
                  [sym("mx"), sym("i64"), [sym("load"), sym("i64"), sym("rp"), 8n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("cur"), 9223372036854775807n],
                  [sym("store"), sym("i64"), sym("rp"), 0n, -1n]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("mx"), 9223372036854775807n],
                  [sym("store"), sym("i64"), sym("rp"), 8n, -1n]
                ]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("sys"), sym("getrlimit"), sym("res"), sym("rlim")]]]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_prlimit64",
      [
        [sym("pid"), sym("i64")],
        [sym("res"), sym("i64")],
        [sym("newlim"), sym("i64")],
        [sym("oldlim"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [sym("if"), [sym("!="), sym("pid"), 0n], [sym("ret"), -38n]],
          [
            sym("let"),
            [[sym("dres"), sym("i64"), [sym("call"), "rt_pal_map_rlimit_res", sym("res")]]],
            [sym("if"), [sym("<"), sym("dres"), 0n], [sym("ret"), -22n]],
            [
              sym("if"),
              [sym("!="), sym("oldlim"), 0n],
              [
                sym("let"),
                [[sym("rc1"), sym("i64"), [sym("call"), "rt_pal_sys_getrlimit", sym("res"), sym("oldlim")]]],
                [sym("if"), [sym("<"), sym("rc1"), 0n], [sym("ret"), sym("rc1")]]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("newlim"), 0n],
              [
                sym("let*"),
                [
                  [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("newlim")]],
                  [sym("dnew"), sym("ptr"), [sym("alloca"), 16n]],
                  [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 0n]],
                  [sym("mx"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 8n]]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("dnew"),
                  0n,
                  [sym("if"), [sym("=="), sym("cur"), -1n], 9223372036854775807n, sym("cur")]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  sym("dnew"),
                  8n,
                  [sym("if"), [sym("=="), sym("mx"), -1n], 9223372036854775807n, sym("mx")]
                ],
                [
                  sym("let"),
                  [
                    [
                      sym("rc2"),
                      sym("i64"),
                      [
                        sym("sext"),
                        sym("i64"),
                        [
                          sym("trunc"),
                          sym("i32"),
                          [sym("call-ext-raw"), "setrlimit", 0n, sym("dres"), [sym("ptr->i64"), sym("dnew")]]
                        ]
                      ]
                    ]
                  ],
                  [sym("if"), [sym("<"), sym("rc2"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]]
                ]
              ]
            ],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("portable"),
          [sym("ret"), [sym("sys"), sym("prlimit64"), sym("pid"), sym("res"), sym("newlim"), sym("oldlim")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_fstatat",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("out_buf"), sym("i64")],
        [sym("flags"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("ddirfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100n], -2n, sym("dirfd")]],
              [sym("dflags"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 256n], 0n], 32n, 0n]],
              [sym("sb"), sym("ptr"), [sym("alloca"), 160n]],
              [sym("sb_i"), sym("i64"), [sym("ptr->i64"), sym("sb")]],
              [
                sym("use_fstat"),
                sym("b1"),
                [
                  sym("and"),
                  [sym("!="), [sym("and"), sym("flags"), 4096n], 0n],
                  [
                    sym("or"),
                    [sym("=="), sym("path"), 0n],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("path")], 0n]],
                      0n
                    ]
                  ]
                ]
              ],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("if"),
                  sym("use_fstat"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fstat", 0n, sym("ddirfd"), sym("sb_i")]]
                  ],
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "fstatat", 0n, sym("ddirfd"), sym("path"), sym("sb_i"), sym("dflags")]
                    ]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let"),
              [[sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]]],
              [sym("memset"), sym("out"), [sym("trunc"), sym("i8"), 0n], 128n],
              [
                sym("store"),
                sym("i64"),
                sym("out"),
                0n,
                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sb"), 0n]]
              ],
              [sym("store"), sym("i64"), sym("out"), 8n, [sym("load"), sym("i64"), sym("sb"), 8n]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                16n,
                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sb"), 4n]]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                20n,
                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sb"), 6n]]
              ],
              [sym("store"), sym("i32"), sym("out"), 24n, [sym("load"), sym("i32"), sym("sb"), 16n]],
              [sym("store"), sym("i32"), sym("out"), 28n, [sym("load"), sym("i32"), sym("sb"), 20n]],
              [sym("store"), sym("i64"), sym("out"), 48n, [sym("load"), sym("i64"), sym("sb"), 96n]],
              [sym("store"), sym("i64"), sym("out"), 72n, [sym("load"), sym("i64"), sym("sb"), 32n]],
              [sym("store"), sym("i64"), sym("out"), 80n, [sym("load"), sym("i64"), sym("sb"), 40n]],
              [sym("store"), sym("i64"), sym("out"), 88n, [sym("load"), sym("i64"), sym("sb"), 48n]],
              [sym("store"), sym("i64"), sym("out"), 96n, [sym("load"), sym("i64"), sym("sb"), 56n]],
              [sym("store"), sym("i64"), sym("out"), 104n, [sym("load"), sym("i64"), sym("sb"), 64n]],
              [sym("store"), sym("i64"), sym("out"), 112n, [sym("load"), sym("i64"), sym("sb"), 72n]],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [sym("sys"), sym("newfstatat"), sym("dirfd"), sym("path"), sym("out_buf"), sym("flags")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sys_statx",
      [
        [sym("dirfd"), sym("i64")],
        [sym("path"), sym("i64")],
        [sym("flags"), sym("i64")],
        [sym("mask"), sym("i64")],
        [sym("out_buf"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("apple"),
          [
            sym("let*"),
            [
              [sym("ddirfd"), sym("i64"), [sym("if"), [sym("=="), sym("dirfd"), -100n], -2n, sym("dirfd")]],
              [sym("dflags"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("flags"), 256n], 0n], 32n, 0n]],
              [sym("sb"), sym("ptr"), [sym("alloca"), 160n]],
              [sym("sb_i"), sym("i64"), [sym("ptr->i64"), sym("sb")]],
              [
                sym("use_fstat"),
                sym("b1"),
                [
                  sym("and"),
                  [sym("!="), [sym("and"), sym("flags"), 4096n], 0n],
                  [
                    sym("or"),
                    [sym("=="), sym("path"), 0n],
                    [
                      sym("=="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("path")], 0n]],
                      0n
                    ]
                  ]
                ]
              ],
              [
                sym("rc"),
                sym("i64"),
                [
                  sym("if"),
                  sym("use_fstat"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "fstat", 0n, sym("ddirfd"), sym("sb_i")]]
                  ],
                  [
                    sym("sext"),
                    sym("i64"),
                    [
                      sym("trunc"),
                      sym("i32"),
                      [sym("call-ext-raw"), "fstatat", 0n, sym("ddirfd"), sym("path"), sym("sb_i"), sym("dflags")]
                    ]
                  ]
                ]
              ]
            ],
            [sym("if"), [sym("<"), sym("rc"), 0n], [sym("tailcall"), "rt_pal_neg_errno"]],
            [
              sym("let*"),
              [
                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_buf")]],
                [sym("sdev"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("sb"), 0n]]]
              ],
              [sym("memset"), sym("out"), [sym("trunc"), sym("i8"), 0n], 256n],
              [sym("store"), sym("i32"), sym("out"), 0n, [sym("trunc"), sym("i32"), 2047n]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                16n,
                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sb"), 6n]]
              ],
              [sym("store"), sym("i32"), sym("out"), 20n, [sym("load"), sym("i32"), sym("sb"), 16n]],
              [sym("store"), sym("i32"), sym("out"), 24n, [sym("load"), sym("i32"), sym("sb"), 20n]],
              [sym("store"), sym("i16"), sym("out"), 28n, [sym("load"), sym("i16"), sym("sb"), 4n]],
              [sym("store"), sym("i64"), sym("out"), 32n, [sym("load"), sym("i64"), sym("sb"), 8n]],
              [sym("store"), sym("i64"), sym("out"), 40n, [sym("load"), sym("i64"), sym("sb"), 96n]],
              [sym("store"), sym("i64"), sym("out"), 64n, [sym("load"), sym("i64"), sym("sb"), 32n]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                72n,
                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 40n]]
              ],
              [sym("store"), sym("i64"), sym("out"), 80n, [sym("load"), sym("i64"), sym("sb"), 80n]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                88n,
                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 88n]]
              ],
              [sym("store"), sym("i64"), sym("out"), 96n, [sym("load"), sym("i64"), sym("sb"), 64n]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                104n,
                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 72n]]
              ],
              [sym("store"), sym("i64"), sym("out"), 112n, [sym("load"), sym("i64"), sym("sb"), 48n]],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                120n,
                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("sb"), 56n]]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                136n,
                [sym("trunc"), sym("i32"), [sym("and"), [sym("shr"), sym("sdev"), 24n], 255n]]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("out"),
                140n,
                [sym("trunc"), sym("i32"), [sym("and"), sym("sdev"), 16777215n]]
              ],
              [sym("ret"), 0n]
            ]
          ]
        ],
        [
          sym("portable"),
          [
            sym("ret"),
            [sym("sys"), sym("statx"), sym("dirfd"), sym("path"), sym("flags"), sym("mask"), sym("out_buf")]
          ]
        ]
      ]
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
 */
export function xaAirRtPalFfiRoutines(): unknown {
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_i64_to_val", sym("x")]
    ],
    [
      sym("routine"),
      "rt_ffi_u64_to_val",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_u64_to_val", sym("x")]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_i64",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_val_to_raw_i64", sym("v")]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_u64",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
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
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6n]],
            [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
            [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]]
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
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]],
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
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("v")]]],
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
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_f64_unbox", sym("v")]
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_f32",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("f32")],
      [sym("attrs"), sym("noguard")],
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
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), [sym("val->i64"), sym("v")], 7n], [sym("ret"), 0n], [sym("ret"), 1n]]
    ],
    [
      sym("routine"),
      "rt_ffi_box_f64",
      [[sym("x"), sym("f64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_f64_box", sym("x")]
    ],
    [
      sym("routine"),
      "rt_ffi_bool_to_val",
      [[sym("b"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("b"), 0n],
        [sym("ret"), [null]],
        [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_cstr_to_val",
      [[sym("p"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("if"),
        [sym("=="), sym("p"), 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
          [sym("ret"), [null]]
        ]
      ],
      [
        sym("let"),
        [[sym("n"), sym("i64"), 0n], [sym("found"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("n"), 16777216n],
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
        ],
        [
          sym("if"),
          [sym("=="), sym("found"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_term"]],
            [sym("ret"), [null]]
          ]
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
    ],
    [
      sym("routine"),
      "rt_ffi_val_to_cstr_buf",
      [[sym("v"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_i64"]
      ],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("w"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2n]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
            [sym("src"), sym("i64"), [sym("+"), sym("obj"), 16n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [sym("u>"), sym("slen"), 268435456n],
            [
              sym("progn"),
              [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("while"),
            [sym("u<="), [sym("+"), sym("i"), 8n], sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("x"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("src"), sym("i")]], 0n]
                ]
              ],
              [
                sym("if"),
                [
                  sym("!="),
                  [
                    sym("and"),
                    [sym("and"), [sym("-"), sym("x"), 72340172838076673n], [sym("xor"), sym("x"), -1n]],
                    -9187201950435737472n
                  ],
                  0n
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
              sym("if"),
              [
                sym("=="),
                [
                  sym("zext"),
                  sym("i64"),
                  [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("src"), sym("i")]], 0n]
                ],
                0n
              ],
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
              sym("let*"),
              [
                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                [
                  sym("top"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70080n]], 0n]
                ],
                [sym("need"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 32n], -16n]]
              ],
              [
                sym("if"),
                [sym("and"), [sym(">="), sym("top"), 0n], [sym("u<="), [sym("+"), sym("top"), sym("need")], 2048n]],
                [
                  sym("let"),
                  [[sym("node"), sym("i64"), [sym("+"), [sym("+"), sym("tc"), 70144n], sym("top")]]],
                  [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("node")],
                    0n,
                    [sym("tc-load"), sym("ffi-cleanup-top")]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("node")], 8n, 0n],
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
                  [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("node"), 16n], sym("slen")]],
                    0n,
                    [sym("trunc"), sym("i8"), 0n]
                  ],
                  [sym("ret"), [sym("+"), sym("node"), 16n]]
                ]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("tot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("slen"), 17n], 4095n], -4096n]],
              [sym("m"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", sym("tot")]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<="), sym("m"), 0n], [sym("u>"), sym("m"), -4096n]],
              [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0n]]
            ],
            [
              sym("let"),
              [[sym("prev"), sym("i64"), [sym("tc-load"), sym("ffi-cleanup-top")]]],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 0n, sym("prev")],
              [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8n, sym("tot")],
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
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 16n], sym("slen")]],
              0n,
              [sym("trunc"), sym("i8"), 0n]
            ],
            [sym("ret"), [sym("+"), sym("m"), 16n]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_cleanup_free_node",
      [[sym("node"), sym("i64")], [sym("sz"), sym("i64")]],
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
        sym("let"),
        [[sym("cur"), sym("i64"), [sym("tc-load"), sym("ffi-cleanup-top")]]],
        [
          sym("if"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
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
        sym("let"),
        [[sym("cur"), sym("i64"), [sym("tc-load"), sym("ffi-cleanup-top")]]],
        [
          sym("while"),
          [sym("and"), [sym("!="), sym("cur"), 0n], [sym("!="), sym("cur"), sym("target_top")]],
          [
            sym("let"),
            [
              [sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
            ],
            [sym("tc-store"), sym("ffi-cleanup-top"), sym("prev")],
            [sym("call-void"), "rt_ffi_cleanup_free_node", sym("cur"), sym("sz")],
            [sym("set!"), sym("cur"), sym("prev")]
          ]
        ],
        [sym("tc-store"), sym("ffi-cleanup-top"), sym("target_top")]
      ]
    ],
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
      [[sym("msg_ptr"), sym("i64")], [sym("msg_len"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
          [sym("dst"), sym("i64"), [sym("+"), sym("tc"), 65536n]],
          [
            sym("n"),
            sym("i64"),
            [
              sym("if"),
              [sym("<"), sym("msg_len"), 0n],
              0n,
              [sym("if"), [sym(">"), sym("msg_len"), 1023n], 1023n, sym("msg_len")]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("msg_ptr"), 0n], [sym(">"), sym("n"), 0n]],
          [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("msg_ptr")], sym("n")]
        ],
        [
          sym("store"),
          sym("i8"),
          [sym("i64->ptr"), [sym("+"), sym("dst"), sym("n")]],
          0n,
          [sym("trunc"), sym("i8"), 0n]
        ],
        [
          sym("if"),
          [sym("=="), [sym("tc-load"), sym("ffi-last-err")], 0n],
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
        sym("if"),
        [sym("!="), [sym("tc-load"), sym("ffi-last-err")], 0n],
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
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 2n],
          [
            sym("let*"),
            [
              [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2n]],
              [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]
            ],
            [sym("call-void"), "rt_ffi_set_last_err", [sym("+"), sym("obj"), 16n], sym("slen")],
            [sym("ret")]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("fb"), sym("i64"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_ffi_generic_err"]], 2n]],
            [sym("fblen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fb")], 8n]]
          ],
          [sym("call-void"), "rt_ffi_set_last_err", [sym("+"), sym("fb"), 16n], sym("fblen")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_ptr_add_raw",
      [[sym("p"), sym("i64")], [sym("off"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), sym("p"), 0n],
        [
          sym("progn"),
          [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
          [sym("ret"), 0n]
        ]
      ],
      [
        sym("let"),
        [[sym("res"), sym("i64"), [sym("+"), sym("p"), sym("off")]]],
        [
          sym("if"),
          [sym("and"), [sym(">="), sym("off"), 0n], [sym("u<"), sym("res"), sym("p")]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
            [sym("ret"), 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("<"), sym("off"), 0n], [sym("u>"), sym("res"), sym("p")]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
            [sym("ret"), 0n]
          ]
        ],
        [sym("ret"), sym("res")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_ptr_add",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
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
                [sym(">="), sym("sum"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("wo"), 0n],
                  [sym(">="), sym("sum"), sym("wp")],
                  [sym("<="), sym("sum"), sym("wp")]
                ]
              ],
              [sym("ret"), [sym("i64->val"), sym("sum")]]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
          [sym("res"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
        ],
        [sym("tailcall"), "rt_ffi_u64_to_val", sym("res")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_bytes",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("if"), [sym(">"), sym("n"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")]],
        [
          sym("let*"),
          [
            [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16n, sym("n")], 7n], -8n]],
            [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 248n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("progn"),
              [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8n], 0n],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("raw"), 16n]],
                [sym("i64->ptr"), sym("p")],
                sym("n")
              ]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_bytes",
      [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("cap"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("w"), sym("i64"), [sym("val->i64"), sym("b")]],
            [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("tg"), 5n],
            [
              sym("let*"),
              [
                [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5n]],
                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]
              ],
              [
                sym("if"),
                [sym("!="), [sym("and"), sym("hdr"), 248n], 248n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_not_u8v_or_str"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("cap"), 0n], [sym("u>"), sym("n"), sym("cap")]],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                    [sym("ret"), [null]]
                  ]
                ],
                [
                  sym("if"),
                  [sym(">"), sym("n"), 0n],
                  [
                    sym("progn"),
                    [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                    [
                      sym("memcpy"),
                      [sym("i64->ptr"), sym("p")],
                      [sym("i64->ptr"), [sym("+"), sym("obj"), 16n]],
                      sym("n")
                    ]
                  ]
                ],
                [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
              ]
            ]
          ],
          [
            sym("if"),
            [sym("!="), sym("tg"), 2n],
            [
              sym("progn"),
              [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_not_u8v_or_str"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2n]],
              [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("cap"), 0n], [sym("u>"), sym("n"), sym("cap")]],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [
                sym("progn"),
                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), sym("p")],
                  [sym("i64->ptr"), [sym("+"), sym("obj"), 16n]],
                  sym("n")
                ]
              ]
            ],
            [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_str",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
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
            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")]
          ],
          [sym("ret"), sym("s")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_cstr",
      [[sym("pv"), sym("val")], [sym("maxv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("max_n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("maxv")]]
        ],
        [sym("if"), [sym("=="), sym("p"), 0n], [sym("ret"), [null]]],
        [
          sym("if"),
          [sym("<"), sym("max_n"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [sym("lim"), sym("i64"), [sym("if"), [sym(">"), sym("max_n"), 16777216n], 16777216n, sym("max_n")]],
            [sym("n"), sym("i64"), 0n],
            [sym("found"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("n"), sym("lim")],
            [
              sym("let"),
              [[sym("addr"), sym("i64"), [sym("+"), sym("p"), sym("n")]]],
              [
                sym("if"),
                [sym("and"), [sym(">"), sym("n"), 0n], [sym("u<"), sym("addr"), sym("p")]],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("addr")], 0n]],
                  0n
                ],
                [sym("progn"), [sym("set!"), sym("found"), 1n], [sym("break")]]
              ]
            ],
            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1n]]
          ],
          [
            sym("if"),
            [sym("=="), sym("found"), 0n],
            [
              sym("progn"),
              [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_term"]],
              [sym("ret"), [null]]
            ]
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
    ],
    [
      sym("routine"),
      "rt_ffi_read_i64",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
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
        [
          sym("if"),
          [sym("=="), sym("addr"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("x"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n]]],
          [sym("tailcall"), "rt_ffi_i64_to_val", sym("x")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_i64",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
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
        [
          sym("if"),
          [sym("=="), sym("addr"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0n, sym("x")],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_f64",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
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
              [
                sym("tailcall"),
                "rt_f64_box",
                [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]], 0n]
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
        [
          sym("if"),
          [sym("=="), sym("addr"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("x"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0n]]],
          [sym("tailcall"), "rt_f64_box", sym("x")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_f64",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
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
        [
          sym("if"),
          [sym("=="), sym("addr"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]],
          [sym("store"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0n, sym("x")],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_u8",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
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
            [sym("ret"), [null]]
          ]
        ],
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
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let"),
        [
          [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("bv")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("wo")], sym("wb")], 7n], 0n],
            [sym(">"), sym("wp"), 0n]
          ],
          [
            sym("let"),
            [
              [sym("sum"), sym("i64"), [sym("+"), sym("wp"), sym("wo")]],
              [sym("bi"), sym("i64"), [sym("sar"), sym("wb"), 3n]]
            ],
            [
              sym("if"),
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
              [
                sym("progn"),
                [
                  sym("store"),
                  sym("i8"),
                  [sym("i64->ptr"), [sym("sar"), sym("sum"), 3n]],
                  0n,
                  [sym("trunc"), sym("i8"), sym("bi")]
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
          [sym("bi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("bv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("addr"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("bi"), 0n], [sym(">"), sym("bi"), 255n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("store"), sym("i8"), [sym("i64->ptr"), sym("addr")], 0n, [sym("trunc"), sym("i8"), sym("bi")]],
        [sym("ret"), [null]]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_memcpy",
      [[sym("dstv"), sym("val")], [sym("srcv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let"),
        [
          [sym("wd"), sym("i64"), [sym("val->i64"), sym("dstv")]],
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("srcv")]],
          [sym("wn"), sym("i64"), [sym("val->i64"), sym("nv")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wd"), sym("ws")], sym("wn")], 7n], 0n],
            [
              sym("and"),
              [sym(">"), sym("wd"), 0n],
              [sym("and"), [sym(">"), sym("ws"), 0n], [sym(">="), sym("wn"), 0n]]
            ]
          ],
          [
            sym("let"),
            [
              [sym("d"), sym("i64"), [sym("sar"), sym("wd"), 3n]],
              [sym("s"), sym("i64"), [sym("sar"), sym("ws"), 3n]],
              [sym("n"), sym("i64"), [sym("sar"), sym("wn"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("u<="), sym("n"), 268435456n],
                [
                  sym("and"),
                  [sym("u>="), [sym("+"), sym("d"), sym("n")], sym("d")],
                  [sym("u>="), [sym("+"), sym("s"), sym("n")], sym("s")]
                ]
              ],
              [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("d"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("dstv")]],
          [sym("s"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("srcv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("d"), 0n], [sym("=="), sym("s"), 0n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym(">"), sym("n"), 0n],
          [
            sym("progn"),
            [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
            [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
          ]
        ],
        [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_memset",
      [[sym("dstv"), sym("val")], [sym("bv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("d"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("dstv")]],
          [sym("bi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("bv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("d"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("bi"), 0n], [sym(">"), sym("bi"), 255n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym(">"), sym("n"), 0n],
          [
            sym("progn"),
            [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
            [
              sym("let"),
              [
                [sym("i"), sym("i64"), 0n],
                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                [sym("bb"), sym("i8"), [sym("trunc"), sym("i8"), sym("bi")]]
              ],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [sym("store"), sym("i8"), sym("dp"), sym("i"), sym("bb")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ]
            ]
          ]
        ],
        [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_f64_vec",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 33554432n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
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
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("raw"), 16n]],
              [sym("i64->ptr"), sym("p")],
              [sym("shl"), sym("n"), 3n]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_f64_vec_into",
      [[sym("dstv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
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
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                [sym("ret"), [null]]
              ]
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
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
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
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                [sym("ret"), [null]]
              ]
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
            [
              sym("if"),
              [sym("=="), sym("p"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("n"), 0n], [sym("!="), sym("n"), sym("dlen")]],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [
                sym("progn"),
                [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3n]],
                [
                  sym("memcpy"),
                  [sym("i64->ptr"), [sym("+"), sym("ov"), 16n]],
                  [sym("i64->ptr"), sym("p")],
                  [sym("shl"), sym("n"), 3n]
                ]
              ]
            ],
            [sym("ret"), sym("dstv")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_f64_vec",
      [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("cap"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
          ],
          [
            sym("let*"),
            [
              [sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 248n], 56n],
              [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("w")]
            ],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("cap"), 0n], [sym("u>"), sym("n"), sym("cap")]],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [
                  sym("progn"),
                  [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3n]],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), sym("p")],
                    [sym("i64->ptr"), [sym("+"), sym("ov"), 16n]],
                    [sym("shl"), sym("n"), 3n]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_read_i64_vec",
      [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 33554432n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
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
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 136n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("n")],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("memcpy"),
              [sym("i64->ptr"), [sym("+"), sym("raw"), 16n]],
              [sym("i64->ptr"), sym("p")],
              [sym("shl"), sym("n"), 3n]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_write_i64_vec",
      [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("v"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("cap"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
          [
            sym("if"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
          ],
          [
            sym("let*"),
            [
              [sym("ov"), sym("i64"), [sym("-"), sym("w"), 5n]],
              [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 0n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 248n], 136n],
              [sym("tailcall"), "rt_w1d_err_not_i64v_val", sym("w")]
            ],
            [
              sym("let"),
              [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ov")], 8n]]],
              [
                sym("if"),
                [sym("or"), [sym("<"), sym("cap"), 0n], [sym("u>"), sym("n"), sym("cap")]],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                  [sym("ret"), [null]]
                ]
              ],
              [
                sym("if"),
                [sym(">"), sym("n"), 0n],
                [
                  sym("progn"),
                  [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), [sym("shl"), sym("n"), 3n]],
                  [
                    sym("memcpy"),
                    [sym("i64->ptr"), sym("p")],
                    [sym("i64->ptr"), [sym("+"), sym("ov"), 16n]],
                    [sym("shl"), sym("n"), 3n]
                  ]
                ]
              ],
              [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
            ]
          ]
        ]
      ]
    ],
    [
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
        [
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
      ]
    ],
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
        [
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
      ]
    ],
    [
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
        [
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
      ]
    ],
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
        [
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
    ],
    [
      sym("routine"),
      "rt_ffi_f64_dot_ptr",
      [[sym("ap"), sym("val")], [sym("bp"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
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
                [sym("ret"), [null]]
              ]
            ],
            [sym("if"), [sym("=="), sym("n"), 0n], [sym("tailcall"), "rt_f64_box", [sym("f"), 0.0]]],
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
                  [sym("ret"), [null]]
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
                [
                  sym("tailcall"),
                  "rt_f64_box",
                  [
                    sym("call"),
                    "rt_pal_f64_dot_avx",
                    [sym("i64->ptr"), sym("a")],
                    [sym("i64->ptr"), sym("b")],
                    sym("n")
                  ]
                ],
                [
                  sym("tailcall"),
                  "rt_f64_box",
                  [
                    sym("call"),
                    "rt_pal_f64_dot_sse",
                    [sym("i64->ptr"), sym("a")],
                    [sym("i64->ptr"), sym("b")],
                    sym("n")
                  ]
                ]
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
            [sym("ret"), [null]]
          ]
        ],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("tailcall"), "rt_f64_box", [sym("f"), 0.0]]],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("a"), 0n], [sym("=="), sym("b"), 0n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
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
          [
            sym("tailcall"),
            "rt_f64_box",
            [
              sym("call"),
              "rt_pal_f64_dot_avx",
              [sym("i64->ptr"), sym("a")],
              [sym("i64->ptr"), sym("b")],
              sym("n")
            ]
          ],
          [
            sym("tailcall"),
            "rt_f64_box",
            [
              sym("call"),
              "rt_pal_f64_dot_sse",
              [sym("i64->ptr"), sym("a")],
              [sym("i64->ptr"), sym("b")],
              sym("n")
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_f64_dot_norm_ptr",
      [[sym("ap"), sym("val")], [sym("bp"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val"), sym("val")],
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
                [sym("ret"), [null], [null]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 0n],
              [sym("tailcall"), "rt_pal_f64_box2", [sym("f"), 0.0], [sym("f"), 0.0]]
            ],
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
                  [sym("ret"), [null], [null]]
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
            [sym("ret"), [null], [null]]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("n"), 0n],
          [sym("tailcall"), "rt_pal_f64_box2", [sym("f"), 0.0], [sym("f"), 0.0]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("a"), 0n], [sym("=="), sym("b"), 0n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null], [null]]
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
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_alloc_buf",
      [[sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let"),
        [[sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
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
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [[sym("sz"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 4095n], -4096n]]],
          [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("sz")],
          [sym("call"), "rt_pal_munmap", sym("p"), sym("sz")],
          [sym("ret"), [null]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_fd_read_ptr",
      [[sym("fdv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("fd"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">"), sym("fd"), 2147483647n]],
          [sym("tailcall"), "rt_ffi_i64_to_val", -9n]
        ],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("tailcall"), "rt_ffi_i64_to_val", 0n]],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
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
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_fd_read_exact_ptr",
      [[sym("fdv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("fd"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">"), sym("fd"), 2147483647n]],
          [sym("tailcall"), "rt_ffi_i64_to_val", -9n]
        ],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("tailcall"), "rt_ffi_i64_to_val", 0n]],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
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
      ]
    ],
    [
      sym("routine"),
      "rt_b_sys_fd_write_ptr",
      [[sym("fdv"), sym("val")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let*"),
        [
          [sym("fd"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("fdv")]],
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("fd"), 0n], [sym(">"), sym("fd"), 2147483647n]],
          [sym("tailcall"), "rt_ffi_i64_to_val", -9n]
        ],
        [sym("if"), [sym("=="), sym("n"), 0n], [sym("tailcall"), "rt_ffi_i64_to_val", 0n]],
        [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("n")],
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
    ]
  ];
}

/** Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error). */
export function xaAirRtPalLibRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_lib_abi_version",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("ret"), 1n]
    ],
    [
      sym("routine"),
      "rt_lib_lock_acquire",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]]]],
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
      "rt_lib_lock_release",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("store-rel"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]],
            0n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_set_init_err",
      [[sym("src_i"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("dst"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]], [sym("i"), sym("i64"), 0n]],
            [
              sym("if"),
              [sym("!="), sym("src_i"), 0n],
              [
                sym("while"),
                [sym("<"), sym("i"), 255n],
                [
                  sym("let"),
                  [
                    [
                      sym("b"),
                      sym("i8"),
                      [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("src_i"), sym("i")]], 0n]
                    ]
                  ],
                  [sym("if"), [sym("=="), [sym("zext"), sym("i64"), sym("b")], 0n], [sym("break")]],
                  [sym("store"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]], 0n, sym("b")],
                  [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
                ]
              ]
            ],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]],
              0n,
              [sym("trunc"), sym("i8"), 0n]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_perm_slabs",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0n]
              ]
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]], 0n, 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_scratch",
      [[sym("sc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("sc"), 0n], [sym("ret")]],
      [
        sym("let"),
        [
          [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0n]],
          [sym("nsz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 16n]],
          [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24n]],
          [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32n]],
          [sym("rb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48n]],
          [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56n]],
          [
            sym("nc"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("ns"), 0n], [sym(">"), sym("nsz"), 0n]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), sym("nsz")]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("rb"), 0n], [sym(">"), sym("rcap"), 0n]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3n]]
        ],
        [sym("if"), [sym("u>"), sym("nc"), 64n], [sym("set!"), sym("nc"), 64n]],
        [
          sym("let"),
          [[sym("ci"), sym("i64"), 0n]],
          [
            sym("while"),
            [sym("<"), sym("ci"), sym("nc")],
            [
              sym("let*"),
              [
                [sym("slot"), sym("i64"), [sym("+"), [sym("+"), sym("sc"), 2160n], [sym("shl"), sym("ci"), 3n]]],
                [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("ch"), 0n],
                [
                  sym("progn"),
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0n, 0n],
                  [sym("call-void"), "rt_pal_munmap_raw", sym("ch"), 16384n]
                ]
              ]
            ],
            [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1n]]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 8n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2144n]], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152n]], 0n, 0n]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_release_msgs",
      [[sym("head"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [sym("cur"), sym("i64"), sym("head")],
              [sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]
            ],
            [
              sym("while"),
              [sym("and"), [sym("!="), sym("cur"), 0n], [sym("!="), sym("cur"), 1n]],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                  [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("fl"), 3746994889972252672n], 0n],
                  [
                    sym("let"),
                    [[sym("done"), sym("i64"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), sym("done"), 0n],
                      [
                        sym("let"),
                        [[sym("old"), sym("i64"), [sym("load-acq"), sym("i64"), sym("oh"), 0n]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n, sym("old")],
                        [
                          sym("let-mv"),
                          [[sym("o2"), sym("i64")], [sym("ok"), sym("b1")]],
                          [sym("cas"), sym("i64"), sym("oh"), 0n, sym("old"), sym("cur")],
                          [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1n]]
                        ]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym(">"), sym("ab"), 0n],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                  ]
                ],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_drain_orphans",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]],
            [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), sym("oh"), 0n], 0n], [sym("ret")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("xchg"), sym("i64"), sym("oh"), 0n, 0n]]],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                  [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_orphans_raw",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]], 0n, 0n]
              ],
              [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]]
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [
                  [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                  [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("ab"), sym("nsz")],
                  [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                ],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_actor_detach",
      [[sym("act"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [sym("if"), [sym("=="), sym("act"), 0n], [sym("ret")]],
          [
            sym("let*"),
            [
              [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
              [sym("lid"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("ap"), 0n], 4294967295n]],
              [sym("alp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_lock"]]],
              [
                sym("slot"),
                sym("ptr"),
                [
                  sym("i64->ptr"),
                  [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), [sym("and"), sym("lid"), 1023n], 3n]]
                ]
              ],
              [sym("mlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("act"), 48n]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("alp"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [
                [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("slot"), 0n]],
                [sym("prev"), sym("i64"), 0n]
              ],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]],
                  [
                    sym("if"),
                    [sym("=="), sym("cur"), sym("act")],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), sym("prev"), 0n],
                        [sym("store-rel"), sym("i64"), sym("slot"), 0n, sym("nxt")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8n, sym("nxt")]
                      ],
                      [sym("break")]
                    ]
                  ],
                  [sym("set!"), sym("prev"), sym("cur")],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ],
            [sym("store-rel"), sym("i64"), sym("alp"), 0n, 0n],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("mlp"), 0n, 1n], 0n], [sym("spin-hint")]],
            [sym("store-rel"), sym("i64"), sym("ap"), 40n, 0n],
            [sym("store-rel"), sym("i64"), sym("mlp"), 0n, 0n],
            [
              sym("let"),
              [[sym("stash"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 24n]]],
              [sym("store"), sym("i64"), sym("ap"), 24n, 0n],
              [sym("call-void"), "rt_lib_release_msgs", sym("stash")]
            ],
            [sym("call-void"), "rt_lib_release_msgs", [sym("xchg"), sym("i64"), sym("ap"), 16n, 1n]]
          ],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_tc_free",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("if"), [sym("=="), sym("tc"), 0n], [sym("ret")]],
      [
        sym("if"),
        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048n]], 0n], 0n],
        [
          sym("progn"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048n]], 0n, 0n],
          [sym("call-void"), "rt_lib_err_active_add", -1n]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("act"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n]
          ]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("act"), 0n],
            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 40n], 0n]
          ],
          [sym("call-void"), "rt_lib_actor_detach", sym("act")]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264n]], 0n, 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("cur"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064n]], 0n]
          ]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064n]], 0n, 0n],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [
              [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
              [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
            ],
            [
              sym("if"),
              [sym("!="), sym("sz"), 0n],
              [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")]
            ],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ]
      ],
      [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1n],
      [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 1n],
      [
        sym("call-void"),
        "rt_lib_free_scratch",
        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640n]], 0n]
      ],
      [
        sym("let"),
        [
          [
            sym("rb"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 120n]], 0n]
          ],
          [
            sym("rcap"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 136n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("rb"), 0n], [sym(">"), sym("rcap"), 0n]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3n]]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("os"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 40n]], 0n]
          ],
          [
            sym("oe"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 48n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("os"), 0n], [sym("u>"), sym("oe"), sym("os")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("as"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 64n]], 0n]
          ],
          [
            sym("ae"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("as"), 0n], [sym("u>"), sym("ae"), sym("as")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("as"), [sym("-"), sym("ae"), sym("as")]]
        ]
      ],
      [
        sym("let"),
        [
          [
            sym("ns"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16n]], 0n]
          ],
          [
            sym("ne"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 24n]], 0n]
          ]
        ],
        [
          sym("if"),
          [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
          [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), [sym("-"), sym("ne"), sym("ns")]]
        ]
      ],
      [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072n]
    ],
    [
      sym("routine"),
      "rt_lib_tc_destroy",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [sym("if"), [sym("=="), sym("tc"), 0n], [sym("ret")]],
          [sym("call-void"), "rt_lib_tc_free", sym("tc")],
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("let*"),
            [
              [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
              [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]]
            ],
            [
              sym("if"),
              [sym(">"), sym("c"), 0n],
              [sym("store"), sym("i64"), sym("cp"), 0n, [sym("-"), sym("c"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_lock_release"]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_alloc_tc_raw",
      [[sym("non_main"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("tc"), 0n], [sym("u>"), sym("tc"), -4096n]],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 4194304n]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("nur"), 0n], [sym("u>"), sym("nur"), -4096n]],
            [sym("progn"), [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072n], [sym("ret"), 0n]]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0n, sym("tc")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16n]], 0n, sym("nur")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 24n]],
            0n,
            [sym("+"), sym("nur"), 4194304n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 32n]], 0n, 4194304n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 80n]], 0n, 4194304n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 272n]], 0n, sym("non_main")],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n, 3n],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70016n]], 0n, sym("nur")],
          [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("+"), sym("tc"), 70024n]],
            0n,
            [sym("+"), sym("nur"), 4194304n]
          ],
          [
            sym("let"),
            [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504n]], 0n, sym("slim")]
          ],
          [sym("ret"), sym("tc")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_init_main_tc",
      [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("nur"), 0n], [sym("u>"), sym("nur"), -4096n]],
          [sym("call-void"), "rt_pal_exit", 1n]
        ],
        [
          sym("store-rel"),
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
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0n, sym("argc")],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0n, sym("argv")],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
          0n,
          -7046029254386353131n
        ],
        [
          sym("let"),
          [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072n]]],
          [
            sym("if"),
            [sym("or"), [sym("<="), sym("tab"), 0n], [sym("u>"), sym("tab"), -4096n]],
            [sym("call-void"), "rt_pal_exit", 1n]
          ],
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, sym("tab")]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
          0n,
          [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2n]
        ],
        [
          sym("let"),
          [
            [
              sym("tv"),
              sym("val"),
              [
                sym("call"),
                "rt_intern_buf",
                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2n], 16n],
                1n
              ]
            ]
          ],
          [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n, sym("tv")]
        ],
        [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
        [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
        [sym("tc-store"), sym("ffi-tramp-prev"), 1n]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_init_globals_on_tc",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
        0n,
        -7046029254386353131n
      ],
      [
        sym("let"),
        [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072n]]],
        [
          sym("if"),
          [sym("or"), [sym("<="), sym("tab"), 0n], [sym("u>"), sym("tab"), -4096n]],
          [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
        ],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, sym("tab")]
      ],
      [
        sym("store"),
        sym("i64"),
        [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
        0n,
        [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2n]
      ],
      [
        sym("let"),
        [
          [
            sym("tv"),
            sym("val"),
            [
              sym("call"),
              "rt_intern_buf",
              [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2n], 16n],
              1n
            ]
          ]
        ],
        [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0n, sym("tv")]
      ],
      [sym("call-void"), "xa_init_program"],
      [sym("call-void"), "rt_freeze_const_globals"]
    ],
    [
      sym("routine"),
      "rt_lib_release_globals",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("portable"),
          [
            sym("let"),
            [
              [
                sym("sb"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("sb"), 0n],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0n, 0n],
                [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072n]
              ]
            ]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 0n],
          [sym("call-void"), "rt_lib_free_orphans_raw"],
          [sym("call-void"), "rt_lib_free_perm_slabs"],
          [sym("call-void"), "rt_pal_futex_table_destroy"],
          [sym("ret")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_init_rollback",
      [[sym("itc"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), -1n]],
        [sym("acr-lib"), [sym("tailcall"), "rt_acr_lib_init_rollback", sym("itc")]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
            [sym("if"), [sym("!="), sym("itc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("itc")]],
            [sym("if"), [sym("!="), sym("src"), 0n], [sym("ret"), -3n]],
            [sym("call-void"), "rt_lib_release_globals"],
            [sym("ret"), -1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_do_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), -1n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_pal_init_fsgsbase"],
          [
            sym("let"),
            [[sym("frc"), sym("i64"), [sym("call"), "rt_pal_futex_table_init"]]],
            [
              sym("if"),
              [sym("!="), sym("frc"), 0n],
              [
                sym("progn"),
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                ],
                [sym("ret"), -1n]
              ]
            ]
          ],
          [
            sym("let"),
            [[sym("itc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1n]]],
            [
              sym("if"),
              [sym("=="), sym("itc"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_pal_futex_table_destroy"],
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                ],
                [sym("ret"), -1n]
              ]
            ],
            [
              sym("let"),
              [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
              [
                sym("if"),
                [sym("!="), sym("irc"), 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("itc"), 65536n]], 0n]
                      ],
                      0n
                    ],
                    [sym("call-void"), "rt_lib_set_init_err", [sym("+"), sym("itc"), 65536n]],
                    [
                      sym("call-void"),
                      "rt_lib_set_init_err",
                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                    ]
                  ],
                  [sym("ret"), [sym("call"), "rt_lib_init_rollback", sym("itc")]]
                ]
              ]
            ],
            [sym("call-void"), "rt_lib_tc_free", sym("itc")]
          ],
          [
            sym("let"),
            [
              [
                sym("krc"),
                sym("i64"),
                [
                  sym("sext"),
                  sym("i64"),
                  [
                    sym("trunc"),
                    sym("i32"),
                    [
                      sym("call-ext-raw"),
                      "pthread_key_create",
                      0n,
                      [sym("sym-addr"), "rt_lib_tc_key"],
                      [sym("sym-addr"), "rt_lib_tc_destroy"]
                    ]
                  ]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("krc"), 0n],
              [
                sym("progn"),
                [
                  sym("call-void"),
                  "rt_lib_set_init_err",
                  [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2n], 16n]
                ],
                [sym("ret"), [sym("call"), "rt_lib_init_rollback", 0n]]
              ]
            ]
          ],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_ensure_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), -1n]],
        [
          sym("portable"),
          [
            sym("let"),
            [[sym("spins"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("=="), 1n, 1n],
              [sym("call-void"), "rt_lib_lock_acquire"],
              [
                sym("let"),
                [
                  [
                    sym("st"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("st"), 1n],
                  [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("st"), 0n],
                  [
                    sym("progn"),
                    [
                      sym("store"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]],
                      0n,
                      [sym("call-ext-raw"), "pthread_self", 0n]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 2n],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [
                      sym("let"),
                      [[sym("rc"), sym("i64"), [sym("call"), "rt_lib_do_init"]]],
                      [sym("call-void"), "rt_lib_lock_acquire"],
                      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0n, 0n],
                      [
                        sym("if"),
                        [sym("=="), sym("rc"), 0n],
                        [
                          sym("progn"),
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0n, 1n],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0n, 1n],
                          [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_errbuf"]],
                            0n,
                            [sym("trunc"), sym("i8"), 0n]
                          ],
                          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 1n]
                        ],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]],
                          0n,
                          sym("rc")
                        ]
                      ],
                      [sym("call-void"), "rt_lib_lock_release"],
                      [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0n], 0n, -1n]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), sym("st"), 2n],
                  [
                    sym("progn"),
                    [
                      sym("if"),
                      [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0n],
                        [sym("call-ext-raw"), "pthread_self", 0n]
                      ],
                      [
                        sym("progn"),
                        [
                          sym("call-void"),
                          "rt_lib_set_init_err",
                          [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_reent"]], 2n], 16n]
                        ],
                        [sym("call-void"), "rt_lib_lock_release"],
                        [sym("ret"), -1n]
                      ]
                    ],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [
                      sym("if"),
                      [sym("<"), sym("spins"), 64n],
                      [sym("spin-hint")],
                      [sym("call-void"), "rt_pal_sched_yield_raw"]
                    ],
                    [sym("set!"), sym("spins"), [sym("+"), sym("spins"), 1n]],
                    [sym("continue")]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("=="), sym("st"), -2n], [sym("=="), sym("st"), 3n]],
                  [
                    sym("call-void"),
                    "rt_lib_set_init_err",
                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_shutdown_msg"]], 2n], 16n]
                  ]
                ],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), -1n]
              ]
            ],
            [sym("ret"), -1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_init",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [sym("tailcall"), "rt_lib_ensure_init"]
    ],
    [
      sym("routine"),
      "rt_lib_attach_tc",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [
              sym("let*"),
              [
                [
                  sym("key"),
                  sym("i64"),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                ],
                [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
              ],
              [sym("if"), [sym("!="), sym("tc"), 0n], [sym("ret"), sym("tc")]]
            ]
          ],
          [sym("if"), [sym("!="), [sym("call"), "rt_lib_ensure_init"], 0n], [sym("ret"), 0n]],
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [
              sym("progn"),
              [
                sym("call-void"),
                "rt_lib_set_init_err",
                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_stopping_msg"]], 2n], 16n]
              ],
              [sym("call-void"), "rt_lib_lock_release"],
              [sym("ret"), 0n]
            ]
          ],
          [
            sym("let*"),
            [
              [
                sym("key"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
              ],
              [sym("tc0"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
            ],
            [
              sym("if"),
              [sym("!="), sym("tc0"), 0n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), sym("tc0")]]
            ],
            [
              sym("let"),
              [[sym("tc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1n]]],
              [
                sym("if"),
                [sym("=="), sym("tc"), 0n],
                [
                  sym("progn"),
                  [
                    sym("call-void"),
                    "rt_lib_set_init_err",
                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2n], 16n]
                  ],
                  [sym("call-void"), "rt_lib_lock_release"],
                  [sym("ret"), 0n]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("src"),
                    sym("i64"),
                    [
                      sym("sext"),
                      sym("i64"),
                      [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0n, sym("key"), sym("tc")]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("src"), 0n],
                  [
                    sym("progn"),
                    [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                    [
                      sym("call-void"),
                      "rt_lib_set_init_err",
                      [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2n], 16n]
                    ],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [sym("ret"), 0n]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]]],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("+"), [sym("load"), sym("i64"), sym("cp"), 0n], 1n]]
              ],
              [sym("call-void"), "rt_lib_lock_release"],
              [sym("ret"), sym("tc")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_thread_detach",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
          ],
          [
            sym("let*"),
            [
              [
                sym("key"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
              ],
              [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("tc"), 0n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040n]], 0n], 0n],
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072n]], 0n], 0n]
              ],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
            ],
            [
              sym("let"),
              [
                [
                  sym("rc"),
                  sym("i64"),
                  [
                    sym("sext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0n, sym("key"), 0n]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("rc"), 0n],
                [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
              ]
            ],
            [sym("call-void"), "rt_lib_lock_release"],
            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
              sym("let*"),
              [
                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
                [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0n]]
              ],
              [
                sym("if"),
                [sym(">"), sym("c"), 0n],
                [sym("store"), sym("i64"), sym("cp"), 0n, [sym("-"), sym("c"), 1n]]
              ]
            ],
            [sym("call-void"), "rt_lib_lock_release"],
            [sym("ret"), 0n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_pal_sched_yield_raw",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("apple"), [sym("call-ext-raw-void"), "sched_yield", 0n]],
        [sym("portable"), [sym("sys-void"), sym("sched_yield")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_thr_key_set",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072n]], 0n, 1n],
          [
            sym("if"),
            [
              sym("=="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n],
              1n
            ],
            [
              sym("call-ext-raw-void"),
              "pthread_setspecific",
              0n,
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n],
              sym("tc")
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_thr_key_clear",
      [[sym("tc"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [
                sym("st"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("=="), sym("st"), 1n], [sym("=="), sym("st"), 3n]],
              [
                sym("let"),
                [
                  [
                    sym("key"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("=="), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")], sym("tc")],
                  [sym("call-ext-raw-void"), "pthread_setspecific", 0n, sym("key"), 0n]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_stop_check",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
          ],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n],
              0n
            ],
            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_wake_actors",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
              [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
              [sym("b"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 1n], 0n],
              [sym("spin-hint")]
            ],
            [
              sym("while"),
              [sym("<"), sym("b"), 1024n],
              [
                sym("let"),
                [
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("load-acq"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3n]]],
                      0n
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, 2n],
                  [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32n], 129n, 2147483647n, 0n, 0n, 0n],
                  [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [
              [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
              [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
              [sym("b"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 1n], 0n],
              [sym("spin-hint")]
            ],
            [
              sym("while"),
              [sym("<"), sym("b"), 1024n],
              [
                sym("let"),
                [
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("load-acq"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3n]]],
                      0n
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, 2n],
                  [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32n], 129n, 2147483647n, 0n, 0n, 0n],
                  [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 0n]
          ],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
              [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
              [sym("b"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 1n], 0n],
              [sym("spin-hint")]
            ],
            [
              sym("while"),
              [sym("<"), sym("b"), 1024n],
              [
                sym("let"),
                [
                  [
                    sym("cur"),
                    sym("i64"),
                    [
                      sym("load-acq"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3n]]],
                      0n
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("!="), sym("cur"), 0n],
                  [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n, 2n],
                  [sym("call-void"), "rt_pal_futex_wake", [sym("+"), sym("cur"), 32n], 2147483647n],
                  [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]]
                ]
              ],
              [sym("set!"), sym("b"), [sym("+"), sym("b"), 1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0n, 0n]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_evict_handshakes",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
              [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [
                      sym("cas"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("sp")],
                      0n,
                      sym("cur"),
                      [sym("or"), sym("cur"), sym("e_bit")]
                    ],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("sp")],
                          0n,
                          [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [
              [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
              [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [
                      sym("cas"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("sp")],
                      0n,
                      sym("cur"),
                      [sym("or"), sym("cur"), sym("e_bit")]
                    ],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("sp")],
                          0n,
                          [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
              [sym("e_bit"), sym("i64"), [sym("shl"), 1n, 40n]],
              [sym("i"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), 32n],
              [
                sym("let*"),
                [
                  [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3n]]],
                  [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
                ],
                [
                  sym("if"),
                  [sym("and"), [sym("!="), sym("cur"), 0n], [sym("u<"), sym("cur"), sym("e_bit")]],
                  [
                    sym("let-mv"),
                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                    [
                      sym("cas"),
                      sym("i64"),
                      [sym("i64->ptr"), sym("sp")],
                      0n,
                      sym("cur"),
                      [sym("or"), sym("cur"), sym("e_bit")]
                    ],
                    [
                      sym("if"),
                      sym("ok"),
                      [
                        sym("progn"),
                        [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1n], 2n],
                        [
                          sym("store-rel"),
                          sym("i64"),
                          [sym("i64->ptr"), sym("sp")],
                          0n,
                          [sym("or"), sym("cur"), [sym("shl"), 1n, 41n]]
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_reap_all",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("let"),
            [
              [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
              [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0n]]],
              [sym("store"), sym("i64"), sym("hd"), 0n, 0n],
              [sym("store-rel"), sym("i64"), sym("lk"), 0n, 0n],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                  ],
                  [sym("call-void"), "rt_pal_thread_join", sym("h")],
                  [sym("if"), [sym("!="), sym("tc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("let"),
            [
              [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
              [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0n]]],
              [sym("store"), sym("i64"), sym("hd"), 0n, 0n],
              [sym("store-rel"), sym("i64"), sym("lk"), 0n, 0n],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                  ],
                  [sym("call-void"), "rt_pal_thread_join", sym("h")],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("h"), 0n], [sym("!="), sym("tc"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192n]], 0n], 0n],
                      [sym("call-void"), "rt_pal_sched_yield_raw"]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("tc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("let"),
            [
              [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
              [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
            ],
            [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0n, 1n], 0n], [sym("spin-hint")]],
            [
              sym("let"),
              [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0n]]],
              [sym("store"), sym("i64"), sym("hd"), 0n, 0n],
              [sym("store-rel"), sym("i64"), sym("lk"), 0n, 0n],
              [
                sym("while"),
                [sym("!="), sym("cur"), 0n],
                [
                  sym("let"),
                  [
                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32n]],
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16n]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24n]]
                  ],
                  [sym("call-void"), "rt_pal_thread_join", sym("h")],
                  [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("h"), 0n], [sym("!="), sym("tc"), 0n]],
                    [
                      sym("while"),
                      [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192n]], 0n], 0n],
                      [sym("call-void"), "rt_pal_sched_yield_raw"]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("tc"), 0n], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                  [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("sb"), 0n], [sym(">"), sym("ssz"), 0n]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                  ],
                  [sym("set!"), sym("cur"), sym("nxt")]
                ]
              ]
            ]
          ],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_msg_slabs",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [
          [sym("hd"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_head"]],
          [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1n], 16384n, 4096n]],
          [sym("cur"), sym("i64"), 0n]
        ],
        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]],
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, 0n],
        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]], 0n, 0n],
        [
          sym("while"),
          [sym("!="), sym("cur"), 0n],
          [
            sym("let"),
            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
            [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("nsz")],
            [sym("set!"), sym("cur"), sym("nxt")]
          ]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_free_xf_blks",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("let"),
        [[sym("cls"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("cls"), 5n],
          [
            sym("let*"),
            [
              [
                sym("hd"),
                sym("i64"),
                [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], [sym("shl"), sym("cls"), 3n]]
              ],
              [sym("bytes"), sym("i64"), [sym("shl"), 65536n, [sym("shl"), sym("cls"), 1n]]],
              [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n]]
            ],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0n, 0n],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], [sym("shl"), sym("cls"), 3n]]],
              0n,
              0n
            ],
            [
              sym("while"),
              [sym("!="), sym("cur"), 0n],
              [
                sym("let"),
                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0n]]],
                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("bytes")],
                [sym("set!"), sym("cur"), sym("nxt")]
              ]
            ]
          ],
          [sym("set!"), sym("cls"), [sym("+"), sym("cls"), 1n]]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_stop_pool",
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret")]],
        [
          sym("linux"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
              0n
            ],
            [
              sym("let"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                ],
                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 1n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
              [
                sym("sys-void"),
                sym("futex"),
                [sym("sym-addr"), "rt_pool_wake_seq"],
                129n,
                2147483647n,
                0n,
                0n,
                0n
              ],
              [sym("if"), [sym(">"), sym("nw"), 8n], [sym("set!"), sym("nw"), 8n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nw")],
                [
                  sym("let*"),
                  [
                    [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4n]]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("h"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_pal_thread_join", sym("h")],
                      [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                      [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152n], 2097152n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 0n]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("sc"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n, 0n]
          ],
          [sym("call-void"), "rt_lib_free_msg_slabs"],
          [sym("call-void"), "rt_lib_free_xf_blks"],
          [sym("ret")]
        ],
        [
          sym("apple"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
              0n
            ],
            [
              sym("let"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                ],
                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 1n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
              [sym("call-void"), "rt_pal_futex_wake", [sym("sym-addr"), "rt_pool_wake_seq"], 2147483647n],
              [sym("if"), [sym(">"), sym("nw"), 8n], [sym("set!"), sym("nw"), 8n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nw")],
                [
                  sym("let*"),
                  [
                    [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4n]]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("h"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_pal_thread_join", sym("h")],
                      [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                      [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152n], 2097152n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 0n]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("sc"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n, 0n]
          ],
          [sym("call-void"), "rt_lib_free_msg_slabs"],
          [sym("call-void"), "rt_lib_free_xf_blks"],
          [sym("ret")]
        ],
        [
          sym("android"),
          [
            sym("if"),
            [
              sym("!="),
              [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
              0n
            ],
            [
              sym("let"),
              [
                [
                  sym("nw"),
                  sym("i64"),
                  [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n]
                ],
                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                [sym("i"), sym("i64"), 0n]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 1n],
              [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0n, 1n],
              [
                sym("sys-void"),
                sym("futex"),
                [sym("sym-addr"), "rt_pool_wake_seq"],
                129n,
                2147483647n,
                0n,
                0n,
                0n
              ],
              [sym("if"), [sym(">"), sym("nw"), 8n], [sym("set!"), sym("nw"), 8n]],
              [
                sym("while"),
                [sym("<"), sym("i"), sym("nw")],
                [
                  sym("let*"),
                  [
                    [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4n]]],
                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n]],
                    [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n]]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("h"), 0n],
                    [
                      sym("progn"),
                      [sym("call-void"), "rt_pal_thread_join", sym("h")],
                      [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                      [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152n], 2097152n]
                    ]
                  ],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0n, 0n],
                  [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8n, 0n]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
              ],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n, 0n],
              [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0n, 0n]
            ]
          ],
          [
            sym("let"),
            [
              [
                sym("sc"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n]
              ]
            ],
            [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0n, 0n]
          ],
          [sym("call-void"), "rt_lib_free_msg_slabs"],
          [sym("call-void"), "rt_lib_free_xf_blks"],
          [sym("ret")]
        ],
        [sym("portable"), [sym("ret")]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_stop_threads",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("linux"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 1n],
          [sym("call-void"), "rt_lib_wake_actors"],
          [
            sym("let"),
            [
              [
                sym("lfd"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [sym("if"), [sym(">="), sym("lfd"), 0n], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2n]]
          ],
          [sym("call-void"), "rt_lib_evict_handshakes"],
          [
            sym("let"),
            [[sym("waited"), sym("i64"), 0n], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
            [
              sym("while"),
              [
                sym("!="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                0n
              ],
              [
                sym("if"),
                [sym(">="), sym("waited"), 5000n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("waited"), 63n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_lib_wake_actors"],
                  [sym("call-void"), "rt_lib_evict_handshakes"]
                ]
              ],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n],
              [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_reap_all"],
          [
            sym("let"),
            [
              [
                sym("lfd2"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("lfd2"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                [sym("sys-void"), sym("close"), sym("lfd2")]
              ]
            ]
          ],
          [sym("call-void"), "rt_lib_stop_pool"],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
          [sym("ret"), 0n]
        ],
        [
          sym("apple"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 1n],
          [sym("call-void"), "rt_lib_wake_actors"],
          [
            sym("let"),
            [
              [
                sym("lfd"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [sym("if"), [sym(">="), sym("lfd"), 0n], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2n]]
          ],
          [sym("call-void"), "rt_lib_evict_handshakes"],
          [
            sym("let"),
            [[sym("waited"), sym("i64"), 0n], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
            [
              sym("while"),
              [
                sym("!="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                0n
              ],
              [
                sym("if"),
                [sym(">="), sym("waited"), 5000n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("waited"), 63n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_lib_wake_actors"],
                  [sym("call-void"), "rt_lib_evict_handshakes"]
                ]
              ],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n],
              [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_reap_all"],
          [
            sym("let"),
            [
              [
                sym("lfd2"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("lfd2"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                [sym("sys-void"), sym("close"), sym("lfd2")]
              ]
            ]
          ],
          [sym("call-void"), "rt_lib_stop_pool"],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
          [sym("ret"), 0n]
        ],
        [
          sym("android"),
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 1n],
          [sym("call-void"), "rt_lib_wake_actors"],
          [
            sym("let"),
            [
              [
                sym("lfd"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [sym("if"), [sym(">="), sym("lfd"), 0n], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2n]]
          ],
          [sym("call-void"), "rt_lib_evict_handshakes"],
          [
            sym("let"),
            [[sym("waited"), sym("i64"), 0n], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16n]]]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0n, 0n],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8n, 1000000n],
            [
              sym("while"),
              [
                sym("!="),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                0n
              ],
              [
                sym("if"),
                [sym(">="), sym("waited"), 5000n],
                [
                  sym("progn"),
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
                  [sym("ret"), -1n]
                ]
              ],
              [
                sym("if"),
                [sym("=="), [sym("and"), sym("waited"), 63n], 0n],
                [
                  sym("progn"),
                  [sym("call-void"), "rt_lib_wake_actors"],
                  [sym("call-void"), "rt_lib_evict_handshakes"]
                ]
              ],
              [sym("sys-void"), sym("nanosleep"), sym("ts"), 0n],
              [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1n]]
            ]
          ],
          [sym("call-void"), "rt_lib_reap_all"],
          [
            sym("let"),
            [
              [
                sym("lfd2"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("lfd2"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0n, -1n],
                [sym("sys-void"), sym("close"), sym("lfd2")]
              ]
            ]
          ],
          [sym("call-void"), "rt_lib_stop_pool"],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0n, 0n],
          [sym("ret"), 0n]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_shutdown",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("let"),
            [
              [
                sym("st"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), -2n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0n]]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), 0n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), -1n],
              [
                sym("progn"),
                [
                  sym("if"),
                  [
                    sym("or"),
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0n],
                      0n
                    ],
                    [
                      sym("!="),
                      [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0n],
                      0n
                    ]
                  ],
                  [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), 0n]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), -3n],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 4n],
                [sym("call-void"), "rt_lib_lock_release"],
                [
                  sym("let"),
                  [[sym("frc"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                  [sym("call-void"), "rt_lib_lock_acquire"],
                  [
                    sym("if"),
                    [sym("!="), sym("frc"), 0n],
                    [
                      sym("progn"),
                      [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -3n],
                      [sym("call-void"), "rt_lib_lock_release"],
                      [sym("ret"), -1n]
                    ]
                  ],
                  [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
                  [sym("call-void"), "rt_lib_release_globals"],
                  [sym("call-void"), "rt_lib_lock_release"],
                  [sym("ret"), 0n]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("st"), 1n],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
            ],
            [
              sym("if"),
              [
                sym("!="),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0n],
                0n
              ],
              [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1n]]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 3n],
            [sym("call-void"), "rt_lib_lock_release"]
          ],
          [
            sym("let"),
            [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), sym("src"), 0n],
                [
                  sym("!="),
                  [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0n],
                  0n
                ]
              ],
              [
                sym("progn"),
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, 1n],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), -1n]
              ]
            ]
          ],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n, -2n],
          [
            sym("let"),
            [
              [
                sym("key"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
              ]
            ],
            [sym("call-ext-raw-void"), "pthread_key_delete", 0n, sym("key")]
          ],
          [sym("call-void"), "rt_lib_release_globals"],
          [sym("call-void"), "rt_lib_lock_release"],
          [sym("ret"), 0n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_lib_last_error",
      null,
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard"), sym("no-tc")],
      [
        sym("impl"),
        [sym("static"), [sym("ret"), 0n]],
        [
          sym("portable"),
          [sym("call-void"), "rt_lib_lock_acquire"],
          [
            sym("let"),
            [
              [
                sym("st"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0n]
              ],
              [sym("res"), sym("i64"), 0n]
            ],
            [
              sym("if"),
              [sym("=="), sym("st"), 0n],
              [sym("set!"), sym("res"), 0n],
              [
                sym("if"),
                [sym("!="), sym("st"), 1n],
                [
                  sym("let"),
                  [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0n]],
                      0n
                    ],
                    [sym("set!"), sym("res"), sym("eb")]
                  ]
                ],
                [
                  sym("let*"),
                  [
                    [
                      sym("key"),
                      sym("i64"),
                      [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0n]
                    ],
                    [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0n, sym("key")]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("tc"), 0n],
                    [
                      sym("let"),
                      [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                      [
                        sym("if"),
                        [
                          sym("!="),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0n]],
                          0n
                        ],
                        [sym("set!"), sym("res"), sym("eb")]
                      ]
                    ],
                    [
                      sym("if"),
                      [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048n]], 0n], 0n],
                      [sym("set!"), sym("res"), [sym("+"), sym("tc"), 65536n]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("call-void"), "rt_lib_lock_release"],
            [sym("ret"), sym("res")]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Return the Apple AArch64 machine-level pthread start routine rt_pal_pthread_trampoline (C ABI, x0 = start
 * packet) as AArch64 ASM IR: saves x19..x30, unpacks the packet through rt_pal_pthread_trampoline_prep, sets
 * x28 = tc, x27 = [tc+16] (hp), x26 = [tc+24] (hl), x19..x22 = nil and a hard-terminated counted frame
 * ([x29] = 0, [x29-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
 * (store-release, last: a reaper or shutdown that sees it may free the TC and delete rt_lib_tc_key) and returns NULL.
 * Appended to Apple and Android objects only (never writes TPIDR_EL0, so Bionic's thread pointer stays intact).
 */
export function xaAirRtPalA64PthreadTrampIr(): unknown {
  return [
    [sym("lbl"), "rt_pal_pthread_trampoline"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("stp-pre"), 19n, 20n, 31n, -2n],
    [sym("stp-pre"), 21n, 22n, 31n, -2n],
    [sym("stp-pre"), 23n, 24n, 31n, -2n],
    [sym("stp-pre"), 25n, 26n, 31n, -2n],
    [sym("stp-pre"), 27n, 28n, 31n, -2n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("add-i"), 1n, 31n, 0n],
    [sym("bl"), "rt_pal_pthread_trampoline_prep"],
    [sym("ldr-x"), 9n, 31n, 0n],
    [sym("ldr-x"), 0n, 31n, 8n],
    [sym("ldr-x"), 28n, 31n, 16n],
    [sym("str-x"), 28n, 28n, 0n],
    [sym("ldr-x"), 27n, 28n, 16n],
    [sym("ldr-x"), 26n, 28n, 24n],
    [sym("movz"), 19n, 7n, 0n],
    [sym("movz"), 20n, 7n, 0n],
    [sym("movz"), 21n, 7n, 0n],
    [sym("movz"), 22n, 7n, 0n],
    [sym("add-i"), 29n, 31n, 40n],
    [sym("str-x"), 31n, 29n, 0n],
    [sym("stur-x"), 31n, 29n, -8n],
    [sym("blr"), 9n],
    [sym("ldr-x"), 0n, 31n, 24n],
    [sym("bl"), "rt_pal_pthread_trampoline_fini"],
    [sym("ldr-x"), 16n, 31n, 16n],
    [sym("add-i"), 16n, 16n, 192n],
    [sym("movz"), 17n, 1n, 0n],
    [sym("stlr-x"), 17n, 16n],
    [sym("add-i"), 31n, 31n, 48n],
    [sym("ldp-post"), 27n, 28n, 31n, 2n],
    [sym("ldp-post"), 25n, 26n, 31n, 2n],
    [sym("ldp-post"), 23n, 24n, 31n, 2n],
    [sym("ldp-post"), 21n, 22n, 31n, 2n],
    [sym("ldp-post"), 19n, 20n, 31n, 2n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("movz"), 0n, 0n, 0n],
    [sym("ret")]
  ];
}

/**
 * Return the x86-64 Android (tc-r15) machine-level pthread start routine rt_pal_pthread_trampoline (SysV C ABI, rdi =
 * start packet) as x86-64 IR: saves rbx/rbp/r12..r15, unpacks the packet through rt_pal_pthread_trampoline_prep,
 * sets r15 = tc ([tc] = tc), r12 = [tc+16] (hp), r13 = [tc+24] (hl), rbx/r14 = nil and a terminated counted frame
 * ([rbp] = 0, [rbp-8] = 0 slots), calls entry(arg), clears the --lib TLS binding, then publishes [tc+192] = 1
 * (a plain x86-64 store is a release store; last, since a reaper or shutdown that sees it may free the TC and delete
 * rt_lib_tc_key), restores the callee-saved registers and returns NULL. Never touches %gs, FSGSBASE or arch_prctl (Bionic owns the thread's TLS).
 */
export function xaAirRtPalX64PthreadTrampIr(): unknown {
  return [
    [0n, "rt_pal_pthread_trampoline"],
    [18n, 3n],
    [18n, 5n],
    [18n, 12n],
    [18n, 13n],
    [18n, 14n],
    [18n, 15n],
    [12n, 4n, 40n],
    [1n, 6n, 4n],
    [9n, "rt_pal_pthread_trampoline_prep"],
    [2n, 15n, 4n, 16n],
    [3n, 15n, 0n, 15n],
    [2n, 12n, 15n, 16n],
    [2n, 13n, 15n, 24n],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [2n, 0n, 4n, 0n],
    [2n, 7n, 4n, 8n],
    [20n, 0n],
    [1n, 5n, 4n],
    [20n, 0n],
    [59n, 0n],
    [11n, 4n, 16n],
    [2n, 7n, 4n, 24n],
    [9n, "rt_pal_pthread_trampoline_fini"],
    [2n, 10n, 4n, 16n],
    [4n, 11n, 1n],
    [3n, 10n, 192n, 11n],
    [11n, 4n, 40n],
    [19n, 15n],
    [19n, 14n],
    [19n, 13n],
    [19n, 12n],
    [19n, 5n],
    [19n, 3n],
    [163n, 0n, 0n],
    [21n]
  ];
}

/**
 * Drop the fail-closed AIR rt_pal_pthread_trampoline from a lowered runtime function list, for object writers
 * that append the machine-level trampoline (xa-air-rt-pal-a64-pthread-tramp-ir, xa-air-rt-pal-x64-pthread-tramp-ir)
 * under the same label.
 */
export function xaAirRtPalDropFallbackTramp(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else if (al_equal(xaAirFnName(head(fns)), "rt_pal_pthread_trampoline")) {
    return xaAirRtPalDropFallbackTramp(tail(fns), acc);
  } else {
    return xaAirRtPalDropFallbackTramp(tail(fns), cons(head(fns), acc));
  }
}

/** Zero-copy FFI scan, span-eq & short-span memcpy routines (tier-1 sandbox=2 gated, bounds/wrap checked). */
export function xaAirRtPalFfiScanRoutines(): unknown {
  return [
    [
      sym("routine"),
      "rt_ffi_memcpy_raw",
      [[sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("u>"), sym("n"), 32n],
        [
          sym("progn"),
          [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ],
      [sym("if"), [sym("<="), sym("n"), 0n], [sym("ret"), [sym("fix-word"), 0n]]],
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
            sym("progn"),
            [
              sym("if"),
              [sym("=="), sym("n"), 1n],
              [
                sym("progn"),
                [sym("store"), sym("i8"), sym("dp"), 0n, [sym("load"), sym("i8"), sym("sp"), 0n]],
                [sym("ret"), [sym("fix-word"), 8n]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 2n],
              [
                sym("progn"),
                [sym("store"), sym("i16"), sym("dp"), 0n, [sym("load"), sym("i16"), sym("sp"), 0n]],
                [sym("ret"), [sym("fix-word"), 16n]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 3n],
              [
                sym("let"),
                [
                  [sym("h"), sym("i16"), [sym("load"), sym("i16"), sym("sp"), 0n]],
                  [sym("b"), sym("i8"), [sym("load"), sym("i8"), sym("sp"), 2n]]
                ],
                [sym("store"), sym("i16"), sym("dp"), 0n, sym("h")],
                [sym("store"), sym("i8"), sym("dp"), 2n, sym("b")],
                [sym("ret"), [sym("fix-word"), 24n]]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 4n],
              [
                sym("progn"),
                [sym("store"), sym("i32"), sym("dp"), 0n, [sym("load"), sym("i32"), sym("sp"), 0n]],
                [sym("ret"), [sym("fix-word"), 32n]]
              ]
            ],
            [
              sym("let"),
              [
                [sym("a0"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), 0n]],
                [sym("a1"), sym("i32"), [sym("load"), sym("i32"), sym("sp"), [sym("-"), sym("n"), 4n]]]
              ],
              [sym("store"), sym("i32"), sym("dp"), 0n, sym("a0")],
              [sym("store"), sym("i32"), sym("dp"), [sym("-"), sym("n"), 4n], sym("a1")],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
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
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_find_json_special",
      [[sym("pv"), sym("val")], [sym("sv"), sym("val")], [sym("ev"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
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
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("ws")], sym("we")], 7n], 0n],
            [sym(">"), sym("wp"), 0n],
            [sym(">="), sym("ws"), 0n],
            [sym(">="), sym("we"), sym("ws")]
          ],
          [
            sym("let"),
            [
              [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3n]],
              [sym("lo"), sym("i64"), [sym("shr"), sym("ws"), 3n]],
              [sym("hi"), sym("i64"), [sym("shr"), sym("we"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("u<="), sym("hi"), 268435456n],
                [sym("u>="), [sym("+"), sym("p"), sym("hi")], sym("p")]
              ],
              [sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("lo"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("sv")]],
          [sym("hi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ev")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("or"), [sym("<"), sym("lo"), 0n], [sym("<"), sym("hi"), sym("lo")]],
            [sym("u>"), sym("hi"), 268435456n]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("if"), [sym(">"), sym("hi"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("hi")]],
        [sym("tailcall"), "rt_w1d_json_special", sym("p"), sym("lo"), sym("hi")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_skip_json_ws",
      [[sym("pv"), sym("val")], [sym("sv"), sym("val")], [sym("ev"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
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
            sym("and"),
            [sym("=="), [sym("and"), [sym("or"), [sym("or"), sym("wp"), sym("ws")], sym("we")], 7n], 0n],
            [sym(">"), sym("wp"), 0n],
            [sym(">="), sym("ws"), 0n],
            [sym(">="), sym("we"), sym("ws")]
          ],
          [
            sym("let"),
            [
              [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3n]],
              [sym("lo"), sym("i64"), [sym("shr"), sym("ws"), 3n]],
              [sym("hi"), sym("i64"), [sym("shr"), sym("we"), 3n]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("u<="), sym("hi"), 268435456n],
                [sym("u>="), [sym("+"), sym("p"), sym("hi")], sym("p")]
              ],
              [sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
          [sym("lo"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("sv")]],
          [sym("hi"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("ev")]]
        ],
        [
          sym("if"),
          [sym("=="), sym("p"), 0n],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("or"), [sym("<"), sym("lo"), 0n], [sym("<"), sym("hi"), sym("lo")]],
            [sym("u>"), sym("hi"), 268435456n]
          ],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [sym("if"), [sym(">"), sym("hi"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("hi")]],
        [sym("tailcall"), "rt_w1d_skip_ws_rest", sym("p"), sym("lo"), sym("hi")]
      ]
    ],
    [
      sym("routine"),
      "rt_ffi_span_eq",
      [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("litv"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
      [
        sym("let"),
        [[sym("wl"), sym("i64"), [sym("val->i64"), sym("litv")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wl"), 7n], 2n],
          [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [null]]]
        ],
        [
          sym("let*"),
          [
            [sym("wp"), sym("i64"), [sym("val->i64"), sym("pv")]],
            [sym("wo"), sym("i64"), [sym("val->i64"), sym("offv")]],
            [sym("lobj"), sym("i64"), [sym("-"), sym("wl"), 2n]],
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lobj")], 8n]]
          ],
          [
            sym("if"),
            [
              sym("and"),
              [sym("=="), [sym("and"), [sym("or"), sym("wp"), sym("wo")], 7n], 0n],
              [sym(">"), sym("wp"), 0n],
              [sym(">="), sym("wo"), 0n],
              [sym("u<="), sym("n"), 268435456n]
            ],
            [
              sym("let*"),
              [
                [sym("p"), sym("i64"), [sym("shr"), sym("wp"), 3n]],
                [sym("off"), sym("i64"), [sym("shr"), sym("wo"), 3n]],
                [sym("addr"), sym("i64"), [sym("+"), sym("p"), sym("off")]]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("u>="), sym("addr"), sym("p")],
                  [sym("u>="), [sym("+"), sym("addr"), sym("n")], sym("addr")]
                ],
                [
                  sym("tailcall"),
                  "rt_w1d_eq_bytes_val",
                  sym("addr"),
                  sym("n"),
                  [sym("+"), sym("lobj"), 16n],
                  sym("n")
                ]
              ]
            ]
          ],
          [
            sym("let*"),
            [
              [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
              [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]]
            ],
            [
              sym("if"),
              [sym("=="), sym("p"), 0n],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("if"),
              [sym("or"), [sym("<"), sym("off"), 0n], [sym("u>"), sym("n"), 268435456n]],
              [
                sym("progn"),
                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                [sym("ret"), [null]]
              ]
            ],
            [
              sym("let"),
              [[sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]],
              [sym("if"), [sym(">"), sym("n"), 0n], [sym("call"), "rt_ffi_ptr_add_raw", sym("addr"), sym("n")]],
              [
                sym("tailcall"),
                "rt_w1d_eq_bytes_val",
                sym("addr"),
                sym("n"),
                [sym("+"), sym("lobj"), 16n],
                sym("n")
              ]
            ]
          ]
        ]
      ]
    ],
    [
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
      [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
        [sym("tailcall"), "rt_ffi_sb_cap_val"]
      ],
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
            sym("and"),
            [
              sym("=="),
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
            [sym(">"), sym("wdp"), 0n],
            [sym(">"), sym("wsp"), 0n],
            [sym(">="), sym("wn"), 0n]
          ],
          [
            sym("let*"),
            [
              [sym("dp"), sym("i64"), [sym("shr"), sym("wdp"), 3n]],
              [sym("doff"), sym("i64"), [sym("sar"), sym("wdo"), 3n]],
              [sym("sp"), sym("i64"), [sym("shr"), sym("wsp"), 3n]],
              [sym("soff"), sym("i64"), [sym("sar"), sym("wso"), 3n]],
              [sym("n"), sym("i64"), [sym("shr"), sym("wn"), 3n]],
              [sym("d"), sym("i64"), [sym("+"), sym("dp"), sym("doff")]],
              [sym("s"), sym("i64"), [sym("+"), sym("sp"), sym("soff")]]
            ],
            [
              sym("if"),
              [
                sym("and"),
                [sym("u<="), sym("n"), 268435456n],
                [sym(">"), sym("d"), 0n],
                [sym(">"), sym("s"), 0n],
                [
                  sym("if"),
                  [sym(">="), sym("doff"), 0n],
                  [sym("u>="), sym("d"), sym("dp")],
                  [sym("u<"), sym("d"), sym("dp")]
                ],
                [
                  sym("if"),
                  [sym(">="), sym("soff"), 0n],
                  [sym("u>="), sym("s"), sym("sp")],
                  [sym("u<"), sym("s"), sym("sp")]
                ],
                [sym("u>="), [sym("+"), sym("d"), sym("n")], sym("d")],
                [sym("u>="), [sym("+"), sym("s"), sym("n")], sym("s")]
              ],
              [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("dp"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("dpv")]],
          [sym("doff"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("dov")]],
          [sym("sp"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("spv")]],
          [sym("soff"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("sov")]],
          [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
        ],
        [
          sym("if"),
          [sym("or"), [sym("=="), sym("dp"), 0n], [sym("=="), sym("sp"), 0n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("n"), 0n], [sym("u>"), sym("n"), 268435456n]],
          [
            sym("progn"),
            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
            [sym("ret"), [null]]
          ]
        ],
        [
          sym("let"),
          [
            [sym("d"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("dp"), sym("doff")]],
            [sym("s"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("sp"), sym("soff")]]
          ],
          [
            sym("if"),
            [sym("or"), [sym("=="), sym("d"), 0n], [sym("=="), sym("s"), 0n]],
            [
              sym("progn"),
              [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
              [sym("ret"), [null]]
            ]
          ],
          [
            sym("if"),
            [sym(">"), sym("n"), 0n],
            [
              sym("progn"),
              [sym("call"), "rt_ffi_ptr_add_raw", sym("d"), sym("n")],
              [sym("call"), "rt_ffi_ptr_add_raw", sym("s"), sym("n")]
            ]
          ],
          [sym("tailcall"), "rt_ffi_memcpy_raw", sym("d"), sym("s"), sym("n")]
        ]
      ]
    ]
  ];
}

/** Return the complete list of Alien-S v2 PAL, FFI, and --lib lifecycle runtime routines. */
export function xaAirRtPalRoutines(): unknown {
  return xaAirRtPalConcat([
    xaAirRtPalCoreRoutines(),
    xaAirRtPalFsRoutines(),
    xaAirRtPalSyncNetRoutines(),
    xaAirRtPalCompatRoutines(),
    xaAirRtPalFfiRoutines(),
    xaAirRtPalFfiScanRoutines(),
    xaAirRtPalLibRoutines()
  ]);
}

